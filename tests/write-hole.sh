#!/bin/bash
# RAID56 write hole: a power loss while a full stripe is updated, then one missing
# device (RAID6: two).  Needs only btrfs-progs, xfs_io, loop devices and 1.5G in $DIR.
#
# usage: writehole.sh [raid5|raid6]
#
# "old" files are committed before the crash, "new" ones are only written.  The
# crash is a mix of the device images from before and after that write: each
# device may or may not have got its part, nothing orders them.
profile=${1:-raid5}
DIR=${DIR:-/tmp}; MNT=${MNT:-/mnt}
n=3; lose=(1 2 3)
[ $profile = raid6 ] && n=4 && lose=("1 2" "1 3" "1 4" "2 3" "2 4" "3 4")

attach() { # attach <image>...
	local img
	devs=()
	btrfs device scan --forget
	for img; do devs+=("$(losetup -f --show $img)"); done
}
detach() { umount $MNT 2> /dev/null; losetup -d "${devs[@]}"; }

set -e
cd $DIR
for i in $(seq $n); do rm -f img$i; truncate -s 512M img$i; done
attach $(seq -f img%g $n)
mkfs.btrfs -q -f -m raid1c3 -d $profile "${devs[@]}"
btrfs device scan "${devs[@]}" > /dev/null
mount -o commit=300 ${devs[0]} $MNT

# An odd number of 64K files, so the next one shares a full stripe with old21
for i in $(seq 21); do
	xfs_io -f -c "pwrite -q -S $i 0 64k" $MNT/old$i
	sync
done
(cd $MNT; md5sum old*) > sums
for i in $(seq $n); do cp --sparse=always img$i before$i; done

# Data only, no commit
xfs_io -f -c "pwrite -q -S 0xee 0 64k" -c "sync_range -w 0 64k" \
	-c "sync_range -a 0 64k" $MNT/new
for i in $(seq $n); do cp --sparse=always img$i after$i; done
detach
set +e

lost=0; cases=0
for mix in $(seq 0 $(((1 << n) - 1))); do
	for missing in "${lose[@]}"; do
		imgs=()
		for i in $(seq $n); do
			[[ " $missing " = *" $i "* ]] && continue
			src=before$i; (((mix >> (i - 1)) & 1)) && src=after$i
			cp --sparse=always $src crash$i; imgs+=(crash$i)
		done
		attach "${imgs[@]}"
		btrfs device scan "${devs[@]}" > /dev/null
		if mount -o ro,degraded ${devs[0]} $MNT 2> /dev/null; then
			bad=$(cd $MNT; md5sum -c "$DIR/sums" 2> /dev/null | grep -vc ': OK$')
		else
			bad=mount
		fi
		detach
		cases=$((cases + 1))
		[ "$bad" = 0 ] && continue
		lost=$((lost + 1))
		echo "new data on devices: $(for i in $(seq $n); do (((mix >> (i - 1)) & 1)) && [[ " $missing " != *" $i "* ]] && echo -n "$i "; done) missing: $missing  committed files lost: $bad"
	done
done
rm -f img? before? after? crash? sums
echo "$profile: committed data lost in $lost of $cases cases"
