#!/bin/bash
# btrfs raid5/6: "btrfs replace" copies only sectors that belong to extents,
# but the parity on the other devices still covers the free ones.
# Usage: replace-stale.sh [raid5|raid6] [nocsum] [missing]
#   nocsum:  mount with nodatasum    missing: source device is gone at replace time
# Needs root. Only touches loop devices it creates, but run it in a VM.
[ $UID = 0 ] || { echo "must be root"; exit 1; }
L=raid5; OPT=defaults; MISS=
for a in "$@"; do case $a in raid5|raid6) L=$a;; nocsum) OPT=nodatasum;; missing) MISS=1;; *) echo "unknown: $a"; exit 1;; esac; done
[ $L = raid5 ] && { N=3; MD=raid1; } || { N=4; MD=raid1c3; }
die() { echo "ERROR: $*"; exit 1; }
D=$(mktemp -d) && [ -n "$D" ] || die mktemp; M=$D/mnt; mkdir "$M" || die mkdir
loops=()
attach() { last=$(losetup "$@" --show -f) || die losetup; loops+=("$last"); }
detach() {
	local l
	if grep -q " $M " /proc/mounts; then umount "$M" || die umount; fi
	type udevadm >/dev/null 2>&1 && udevadm settle
	for l in "${loops[@]}"; do btrfs device scan --forget "$l" >/dev/null 2>&1; losetup -d "$l" || die "detach $l"; done
	loops=()
}
trap 'detach; rm -rf --one-file-system "$D"' EXIT
fill() { head -c 65536 /dev/zero | tr '\0' "$2" > "$1"; }
image() { [ "$1" = "$2" ] && echo "$D/d$((N + 1))" || echo "$D/d$1"; }	# $2 = replaced devid

# $1 = file to delete, $2 = file to keep, $3 = devid to replace or 0, $4 = scrub or empty
run() {
	local x y i bad clean= out id
	detach; rm -f "$D"/d[0-9]
	for i in $(seq $((N + 1))); do truncate -s 1G "$D/d$i"; attach "$D/d$i"; done
	mkfs.btrfs -q -f -d $L -m $MD "${loops[@]:0:$N}" >/dev/null 2>&1 || die mkfs
	btrfs device scan "${loops[@]:0:$N}" >/dev/null; mount -o $OPT "${loops[0]}" "$M" || die mount
	# Two 64K files, the two data columns of one full stripe. Then free one.
	fill "$M/a" A; fill "$M/b" B; sync; rm "$M/$1"; sync
	if [ $3 != 0 ] && [ $MISS ]; then
		detach
		for i in $(seq $((N + 1))); do [ $i = $3 ] || { attach "$D/d$i"; [ $i -le $N ] && btrfs device scan "$last" >/dev/null; }; done
		mount -o degraded,$OPT "${loops[0]}" "$M" || die "degraded rw mount"
	fi
	[ $3 = 0 ] || btrfs replace start -B -f $3 "${loops[-1]}" "$M" >/dev/null 2>&1 || die replace
	if [ "$4" = scrub ]; then
		out=$(btrfs scrub start -B "$M" 2>&1) || die scrub
		clean=" (scrub: $(echo "$out" | sed -n 's/^Error summary: *//p'))"
	fi
	id=$(btrfs filesystem show "$M" | sed -n 's/.*uuid: //p'); rm -f "/var/lib/btrfs/scrub.status.$id"
	fill "$D/ref" ${2^^}; bad=()
	for x in $(seq $N); do for y in $(seq $x $N); do
		[ $y != $x ] && [ $L = raid5 ] && continue
		detach
		for i in $(seq $N); do
			[ $i = $x ] || [ $i = $y ] && continue
			attach -r "$(image $i $3)"; btrfs device scan "$last" >/dev/null
		done
		mount -o degraded,ro "$last" "$M" || die "degraded mount"
		btrfs filesystem show "$M" 2>&1 | grep -qi missing || die "not degraded"
		[ -f "$M/$2" ] || die "file missing"
		[ $x = $y ] && i=$x || i=$x+$y
		if ! cat "$M/$2" > "$D/got" 2>/dev/null; then bad+=("$i:EIO"); elif ! cmp -s "$D/got" "$D/ref"; then bad+=("$i:WRONG_DATA"); fi
	done; done
	[ ${#bad[@]} = 0 ] && echo "ok$clean" || echo "$2 unreadable without devid ${bad[*]}$clean"
}

echo "$L $OPT ${MISS:+source missing}"
for p in "a b" "b a"; do for r in $(seq 0 $N); do
	printf 'delete %s, replace devid %d:         ' ${p% *} $r; run $p $r
	[ $r = 0 ] && continue
	printf 'delete %s, replace devid %d, scrub:  ' ${p% *} $r; run $p $r scrub
done; done
