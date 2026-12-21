#!/bin/bash
# btrfs raid5 data, raid1c3 metadata: small writes while a replace is running
# and two disks have read errors. Then remove each disk in turn and look for
# damaged blocks that were never written to.
# Needs root, dm-flakey with error_reads. Only touches loop and dm devices it
# creates, but run it in a VM: with CONFIG_BTRFS_ASSERT the unfixed kernel
# crashes, without it nodatacow files are corrupted. Needs about 4 GB in
# $TMPDIR and drops the page cache of the whole system.
[ $UID = 0 ] || { echo "must be root"; exit 1; }
die() { echo "ERROR: $*"; exit 1; }
D=$(mktemp -d) && [ -n "$D" ] || die mktemp; M=$D/mnt; mkdir "$M" || die mkdir; P=rre$$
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
	case $2 in flakey) echo "0 $size flakey ${loops[$1 - 1]} 0 0 1 1 error_reads";; *) echo "0 $size linear ${loops[$1 - 1]} 0";; esac
}
reads() { local i; for i in 1 3; do dmsetup suspend --nolockfs $P-$i && dmsetup load $P-$i --table "$(table $i $1)" && dmsetup resume $P-$i || die "dm $1"; done; }
speed() { local f; for f in /sys/fs/btrfs/$uuid/devinfo/2/scrub_speed_max; do echo $1 > "$f"; done; }
devs=()
for i in 1 2 3 4; do truncate -s 2G "$D/d$i"; attach "$D/d$i"; size=$(blockdev --getsz "$last"); dmsetup create $P-$i --table "$(table $i linear)" || die dmsetup; maps+=($P-$i); [ $i = 4 ] || devs+=(/dev/mapper/$P-$i); done
mkfs.btrfs -q -f -d raid5 -m raid1c3 "${devs[@]}" >/dev/null 2>&1 || die mkfs
btrfs device scan "${devs[@]}" >/dev/null; mount -o nodatacow "${devs[0]}" "$M" || die mount
uuid=$(btrfs filesystem show "$M" | sed -n 's/.*uuid: //p')
head -c 16M /dev/urandom > "$M/victim"; sync; cp "$M/victim" "$D/before"
for i in $(seq 17); do head -c 60M /dev/zero > "$M/fill$i"; done; sync
speed 40M; btrfs replace start -f 2 /dev/mapper/$P-4 "$M" || die replace
# Wait until the first data chunk, which holds the victim file, is copied.
# While a chunk is copied, writes in place to it are not possible.
done_pct=0
for i in $(seq 300); do s=$(btrfs replace status -1 "$M"); done_pct=$(sed -n 's/^\([0-9]*\)\..*% done.*/\1/p' <<< "$s"); [ "${done_pct:-100}" -ge 20 ] && break; sleep 0.1; done
echo "replace: $s"; [ -n "$done_pct" ] && [ "$done_pct" -ge 20 ] || die "replace not at the right point, invalid run"
speed 1M; sleep 1; echo 3 > /proc/sys/vm/drop_caches
reads flakey; ok=0; failed=0
for k in $(seq 0 32 4095); do
	dd if=/dev/urandom of="$M/victim" bs=4K seek=$k count=1 conv=notrunc oflag=direct 2>/dev/null && ok=$((ok + 1)) || failed=$((failed + 1)); echo $k
done > "$D/written"
reads linear; btrfs replace cancel "$M" >/dev/null 2>&1; sleep 1
echo x > "$M/commit"; sync # writes the canceled state to disk
detach; echo "small writes: $ok reported as successful, $failed failed"
total=0
for d in 0 1 2 3; do
	for i in 1 2 3; do [ $i = $d ] || { cp --sparse=always "$D/d$i" "$D/c$i"; attach "$D/c$i"; btrfs device scan "$last" >/dev/null; }; done
	mount -o degraded,ro "$last" "$M" || die "mount without disk $d"
	cat "$M/victim" > "$D/after" || die "victim not readable without disk $d"
	n=$(cmp -l "$D/before" "$D/after" | awk 'NR == FNR { w[$1] = 1; next } { k = int(($1 - 1) / 4096); if (!(k in w)) s[k] = 1 } END { n = 0; for (k in s) n++; print n }' "$D/written" -)
	echo "   missing disk $d (0 = none): $n damaged blocks that were never written to"; total=$((total + n)); detach
done
[ $total = 0 ] && echo "PASS" || { echo "FAIL"; exit 1; }
