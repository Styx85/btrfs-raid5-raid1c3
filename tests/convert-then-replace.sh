#!/bin/bash
# btrfs: after a conversion from raid1 to raid5, "btrfs replace" can leave the
# new device out of sync with the parity. Data is lost if another device fails.
#
# Usage: convert-then-replace.sh [--remount]
#   --remount: unmount and mount again between the conversion and the replace
# Exit code: 0 = ok, 1 = data lost, 2 = the test did not work
# Needs root and about 200M in $TMPDIR. Better use a VM.
case $1 in ''|--remount) ;; *) echo "unknown option: $1"; exit 2;; esac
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
mkfs.btrfs -q -f -d raid1 -m raid1 "${loops[@]:0:3}" >/dev/null || die mkfs
btrfs device scan "${loops[@]:0:3}" >/dev/null
mount "${loops[0]}" "$mnt" || die mount

# Every file fills one 64K data stripe after the conversion.
for i in $(seq 300); do head -c 64K /dev/urandom > "$mnt/file$i"; done; sync
btrfs balance start -dconvert=raid5 "$mnt" >/dev/null || die conversion
if [ "$1" = --remount ]; then
	umount "$mnt" && mount "${loops[0]}" "$mnt" || die remount
fi

# Free one of the two data stripes of each full stripe. The parity still
# covers its old content.
for i in $(seq 1 2 300); do rm "$mnt/file$i"; done; sync; sync

# Replace device 2, without any other writes.
btrfs replace start -B -f 2 "$target" "$mnt" >/dev/null || die replace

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
