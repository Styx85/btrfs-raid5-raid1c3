#!/bin/bash
# btrfs raid5 data, raid1c3 metadata: small writes while a replace is running
# and writes to two disks fail. Then look for writes that were reported as
# successful, but whose data is on no disk any more.
# Usage: replace-write-errors.sh [disk] [disk]
#   default: disks 1 and 3 fail. Disk 2 is being replaced, disk 4 is the new one
# Needs root, dm-flakey with error_writes and about 4 GB in $TMPDIR. Only
# touches loop and dm devices it creates, but run it in a VM. Drops the page
# cache of the whole system.
[ $UID = 0 ] || { echo "must be root"; exit 1; }
die() { echo "ERROR: $*"; exit 1; }
D=$(mktemp -d) && [ -n "$D" ] || die mktemp; M=$D/mnt; mkdir "$M" || die mkdir; P=rwe$$; F1=${1:-1}; F2=${2:-3}
case $F1$F2 in [1-4][1-4]) ;; *) die "disks 1 to 4";; esac
loops=(); maps=()
attach() { last=$(losetup "$@" --show -f) || die losetup; loops+=("$last"); }
detach() {
	local l
	if grep -q " $M " /proc/mounts; then umount "$M" || die umount; fi
	for l in "${maps[@]}"; do btrfs device scan --forget "/dev/mapper/$l" >/dev/null 2>&1; dmsetup remove "$l" || die "remove $l"; done
	for l in "${loops[@]}"; do btrfs device scan --forget "$l" >/dev/null 2>&1; losetup -d "$l" || die "detach $l"; done
	loops=(); maps=(); sleep 1
}
trap 'detach; rm -rf --one-file-system "$D"' EXIT
table() { # table <disk> <flakey|linear>
	case $2 in flakey) echo "0 $size flakey ${loops[$1 - 1]} 0 0 1 1 error_writes";; *) echo "0 $size linear ${loops[$1 - 1]} 0";; esac
}
writes() { local i; for i in $F1 $F2; do dmsetup suspend --nolockfs $P-$i && dmsetup load $P-$i --table "$(table $i $1)" && dmsetup resume $P-$i || die "dm $1"; done; }
speed() { local f; for f in /sys/fs/btrfs/$uuid/devinfo/2/scrub_speed_max; do echo $1 > "$f" || die "scrub_speed_max"; done; }
devs=()
for i in 1 2 3 4; do truncate -s 2G "$D/d$i"; attach "$D/d$i"; size=$(blockdev --getsz "$last"); dmsetup create $P-$i --table "$(table $i linear)" || die dmsetup; maps+=($P-$i); [ $i = 4 ] || devs+=(/dev/mapper/$P-$i); done
mkfs.btrfs -q -f -d raid5 -m raid1c3 "${devs[@]}" >/dev/null 2>&1 || die mkfs
btrfs device scan "${devs[@]}" >/dev/null; mount -o nodatacow,commit=300 "${devs[0]}" "$M" || die mount
uuid=$(btrfs filesystem show "$M" | sed -n 's/.*uuid: //p')
head -c 16M /dev/urandom > "$M/victim"; sync; cp "$M/victim" "$D/want"
for i in $(seq 17); do head -c 60M /dev/zero > "$M/fill$i"; done; sync
speed 40M; btrfs replace start -f 2 /dev/mapper/$P-4 "$M" || die replace
# Wait until the first data chunk, which holds the victim file, is copied.
# While a chunk is copied, writes in place to it are not possible.
done_pct=0
for i in $(seq 300); do s=$(btrfs replace status -1 "$M"); done_pct=$(sed -n 's/^\([0-9]*\)\..*% done.*/\1/p' <<< "$s"); [ "${done_pct:-100}" -ge 20 ] && break; sleep 0.1; done
echo "replace: $s"; [ -n "$done_pct" ] && [ "$done_pct" -ge 20 ] || die "replace not at the right point, invalid run"
speed 1M; sleep 1; echo 3 > /proc/sys/vm/drop_caches
writes flakey; ok=0; failed=0
for k in $(seq 0 32 4095); do
	head -c 4096 /dev/urandom > "$D/new"
	if dd if="$D/new" of="$M/victim" bs=4K seek=$k count=1 conv=notrunc oflag=direct 2>/dev/null; then
		ok=$((ok + 1)); echo $k; dd if="$D/new" of="$D/want" bs=4K seek=$k count=1 conv=notrunc 2>/dev/null
	else failed=$((failed + 1)); fi
done > "$D/written"
writes linear; btrfs replace status -1 "$M" | grep -q '% done' || die "replace finished during the writes, invalid run"
[ $ok -gt 0 ] || die "no write succeeded, invalid run"
btrfs replace cancel "$M" >/dev/null 2>&1; sleep 1
echo x > "$M/commit"; sync # writes the canceled state to disk
detach; echo "small writes: $ok reported as successful, $failed failed"
: > "$D/found"
for d in 0 1 2 3; do
	for i in 1 2 3; do [ $i = $d ] || { cp --sparse=always "$D/d$i" "$D/c$i"; attach "$D/c$i"; btrfs device scan "$last" >/dev/null; }; done
	mount -o degraded,ro "$last" "$M" || die "mount without disk $d"
	cat "$M/victim" > "$D/after" || die "victim not readable without disk $d"
	cmp -l "$D/want" "$D/after" | awk 'NR == FNR { w[$1] = 1; next } { s[int(($1 - 1) / 4096)] = 1 } END { for (k in w) if (!(k in s)) print k }' "$D/written" - >> "$D/found"
	detach
done
lost=$((ok - $(sort -u "$D/found" | wc -l)))
echo "successful writes whose data is on no disk: $lost"
[ $lost = 0 ] && echo "PASS" || { echo "FAIL"; exit 1; }
