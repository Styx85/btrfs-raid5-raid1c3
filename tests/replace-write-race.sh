#!/bin/bash
# btrfs raid5: files written during "btrfs replace" can be lost if another
# device fails later. No earlier fault is needed.
#
# Usage: replace-write-race.sh [-r]     (-r is passed to "btrfs replace start")
# Exit code: 0 = ok, 1 = data lost, 2 = the test did not work
# Needs root, about 3G in $TMPDIR and Linux 5.14 or newer. Better use a VM.
case $1 in ''|-r) ;; *) echo "unknown option: $1"; exit 2;; esac
[ $UID = 0 ] || { echo "must be root"; exit 2; }
die() { echo "ERROR: $*"; exit 2; }
dir=$(mktemp -d) && [ -d "$dir" ] || die mktemp
mnt=$dir/mnt; mkdir "$mnt"; loops=()
attach() { loop=$(losetup -f --show "$@") || die losetup; loops+=("$loop"); }
detach() {
	if grep -q " $mnt " /proc/mounts; then umount "$mnt" || die umount; fi
	for l in "${loops[@]}"; do
		btrfs device scan --forget "$l" >/dev/null 2>&1; losetup -d "$l"
	done
	loops=()
}
trap 'detach; rm -rf --one-file-system "$dir"' EXIT

for i in 1 2 3 4; do truncate -s 2G "$dir/img$i"; attach "$dir/img$i"; done
target=$loop
mkfs.btrfs -q -f -d raid5 -m raid1 "${loops[@]:0:3}" >/dev/null || die mkfs
btrfs device scan "${loops[@]:0:3}" >/dev/null
mount "${loops[0]}" "$mnt" || die mount

# Fill 1G and free the first part, so that there is free space with old
# content in front of the copy position.
for i in $(seq 17); do head -c 60M /dev/urandom > "$mnt/big$i"; sync; done
for i in $(seq 7); do rm "$mnt/big$i"; done; sync; sync

# Replace device 2 slowly and write small files behind the copy position.
uuid=$(btrfs filesystem show "$mnt" | sed -n 's/.*uuid: //p')
echo 40M > "/sys/fs/btrfs/$uuid/devinfo/2/scrub_speed_max" || die "no speed limit"
btrfs replace start -B -f $1 2 "$target" "$mnt" >/dev/null & pid=$!
sleep 1.5; n=0
while kill -0 $pid 2>/dev/null && [ $n -lt 400 ]; do
	n=$((n + 1)); head -c 132K /dev/urandom > "$mnt/new$n"
	[ $((n % 5)) = 0 ] && { sync; sleep 0.1; }
done
wait $pid || die replace; sync
echo "$n files written during the replace"; [ $n -ge 10 ] || die "replace too fast"

# Check all files, first with all devices, then with each one missing.
(cd "$mnt" && md5sum -- * > "$dir/sums") || die "read error before the check"
detach; mv "$dir/img4" "$dir/img2"	# the new device has devid 2 now
lost=0
for missing in 0 1 2 3; do
	for i in 1 2 3; do
		[ $i = $missing ] && continue
		attach -r "$dir/img$i"; btrfs device scan "$loop" >/dev/null
	done
	mount -o ro,degraded "$loop" "$mnt" || die "mount without device $missing"
	bad=$(cd "$mnt" && md5sum -c "$dir/sums" 2>/dev/null | grep -c FAILED)
	echo "missing device: ${missing/#0/none}, unreadable or wrong files: $bad"
	[ "$bad" = 0 ] || lost=1
	detach
done
[ $lost = 0 ] && echo "RESULT: ok" || echo "RESULT: data lost"
exit $lost
