#!/bin/bash
# btrfs raid6 data, raid1c3 metadata, two devices missing: replace them one
# after the other, then verify.
# Usage: replace-two-missing.sh [devid] [devid] [mount option]
#   default: devids 2 and 3 are missing, replaced in that order, nodatasum
# Needs root. Only touches loop devices it creates, but run it in a VM:
# with CONFIG_BTRFS_ASSERT the unfixed kernel crashes, without it files are
# corrupted if both devices have the data chunk at the same physical offset.
[ $UID = 0 ] || { echo "must be root"; exit 1; }
die() { echo "ERROR: $*"; exit 1; }
A=${1:-2}; B=${2:-3}; OPT=${3:-nodatasum}; case $A$B in [1-4][1-4]) ;; *) echo "devids 1 to 4"; exit 1;; esac; [ $A != $B ] || { echo "need two devids"; exit 1; }; N=4; D=$(mktemp -d) && [ -n "$D" ] || die mktemp; M=$D/mnt; mkdir "$M" || die mkdir
loops=()
attach() { last=$(losetup "$@" --show -f) || die losetup; loops+=("$last"); }
detach() {
	local l
	if grep -q " $M " /proc/mounts; then umount "$M" || die umount; fi
	for l in "${loops[@]}"; do btrfs device scan --forget "$l" >/dev/null 2>&1; losetup -d "$l" || die "detach $l"; done
	loops=()
}
trap 'detach; rm -rf --one-file-system "$D"' EXIT
check() { sync; echo 3 > /proc/sys/vm/drop_caches; local bad=0 f; for f in $(seq 200); do [ "$(md5sum < "$M/f$f" 2>/dev/null)" = "$(sed -n ${f}p "$D/sums")" ] || bad=$((bad + 1)); done; echo "   $1: $bad of 200 files bad"; total=$bad; }
for i in $(seq $N); do truncate -s 2G "$D/d$i"; attach "$D/d$i"; done
mkfs.btrfs -q -f -d raid6 -m raid1c3 "${loops[@]}" >/dev/null 2>&1 || die mkfs
btrfs device scan "${loops[@]}" >/dev/null; mount -o $OPT "${loops[0]}" "$M" || die mount
for f in $(seq 200); do head -c 262144 /dev/urandom > "$M/f$f"; done; sync
for f in $(seq 200); do md5sum < "$M/f$f"; done > "$D/sums"
detach
for i in $(seq $N); do [ $i = $A ] || [ $i = $B ] || { attach "$D/d$i"; btrfs device scan "$last" >/dev/null; }; done
truncate -s 2G "$D/n1" "$D/n2"; mount -o degraded,$OPT "$last" "$M" || die "degraded mount"
attach "$D/n1"; n1=$last; attach "$D/n2"; n2=$last
echo "missing $A and $B"; check "before replace"
rep() { # $1 = devid, $2 = new device
	local out; out=$(btrfs replace start -B -f $1 $2 "$M" 2>&1) || die "replace of $1 failed: $out"
	btrfs replace status -1 "$M"; check "after replacing $1"
}
rep $A $n1; rep $B $n2
btrfs device stats "$M" | grep -v ' 0$'
btrfs scrub start -B "$M" 2>&1 | grep -E 'Error summary|Corrected|Uncorr'; check "after scrub"
[ $total = 0 ] && echo "RESULT: ok" || { echo "RESULT: $total of 200 files corrupted"; exit 1; }
