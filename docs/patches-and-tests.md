# Patches and tests

[Overview](../README.md) · [All errors](errors.md)

"Row" means the number in [the error list](errors.md).

## Patches

The patches apply in order on top of `fbedd949320`:

```sh
git checkout fbedd949320
git am /path/to/patches/*.patch
```

0003 is the main RAID5/6 change, 0010 is for RAID5/6 only too. The others fix
separate bugs in normal btrfs, some of them for all profiles. 0007 needs the draining added by 0003.
0004 and 0005 only need 0003 for the context lines. 0009 needs 0007, which counts
the write errors of the new disk. 0010 relies on 0008: the skipped writes are only
copied because the replace starts over. 0011 is a draft and needs 0007.
0012 needs 0004 for the context lines.

**Known problem in 0003 and in the add-on for the patch by Torstein Eide:** if the old disk has
silent corruption in a file without checksums, and `replace -r` is used, a write to the same stripe
during the replace can overwrite the good copy on the new disk. The same can happen without `-r`
after a write error of the old disk. Both shown in 3 of 3 VM runs (raid5) with version 2 of the
series by Torstein Eide, which contains the same change. 0003 itself was not tested for this. We tried
to find the good copy by comparing both disks with P/Q. That fixes this case, but loses data in
another one, because without a checksum nobody can tell if the disk or the parity is wrong. So this
stays a known limit.

**Memory error in the old version of 0003:** until 24 December 2026 it cleared the RAID5/6 stripe cache after each copied chunk while
writes could still be running, a use after free. If you downloaded 0003 before, replace 0003 and 0004. Corrected version, in the VM:

| Test | Old version | Corrected version |
|---|---|---|
| Direct writes during many replaces, raid5, memory checker (KASAN) | use after free in 4 of 4 runs | none in 3 runs, 86 replaces |
| Writes behind the copy point and at the end of a full stripe, raid5 | see [the comparison](torstein-series.md) | no loss in 6 of 6 runs, base 6 of 6 with loss |
| Stale parity, raid5 and raid6 | see [the comparison](torstein-series.md) | no loss in 16 of 16 runs |

All other results for 0003 or for the whole series are from the old version. Very rare limit, only seen in the code: if a read returns
wrong data once without an error, it can stay in the cache and be written later.

**Wrong parity is copied by `replace -r`, also on the base:** with `-r` btrfs also calculates the content of the healthy disks from the
parity. If the parity was wrong before, the new parity can be wrong too. In the VM (raid5, 3 disks, parity made wrong on purpose, then
this disk replaced) one file was lost after another disk was removed, in 2 of 2 cases with `-r` and none without, same with 0003.
A scrub after the replace fixed it in 2 of 2 cases. So run a scrub after `replace -r`. [Our patch](../patches/on-for-next/0001-btrfs-scrub-do-not-rebuild-healthy-data-stripes-for-.patch) for this is row 20.

**Newer patches, on a newer base:** the eight patches in `patches/on-for-next/` (rows 4, 20 to 23, 25 and 26) apply in order on for-next
`754436863abe`, not on top of the series above. All eight were sent to the mailing list. 0009 (row 28, sent) and 0010 (row 29) apply there too, 0011 (row 27)
and 0012 (row 31) are for `9d98a7d1e527`. The eight were tested alone or per series,
not all eight together.

Our patch against scrub overwriting good blocks without a checksum was first [not wanted by Qu Wenruo](https://lore.kernel.org/linux-btrfs/1d74cd2c-6b0e-4bed-a067-5e902f7660db@suse.com/),
as it looked like a problem of `nodatacow` only. It also hits files with checksums, so it was sent again on 27 December (row 26).
Still use checksums, not `nodatacow`, on such a pool.

**Data loss after an incomplete conversion (row 24):** the four patches in [`patches/conversion/`](../patches/conversion) apply in order on
`754436863abe` and on `9d98a7d1e527`, without the other patches. The [next version of the write hole patches](../experimental/write-hole-next/README.md)
solves the same problem in its patches 2 and 3, so do not use both.

Patches that only make btrfs faster are in `patches/speed-ups/`, see [Speed-ups](speed-ups.md).

## Tests

- `tests/write-hole.sh`: power cut during a small write, then a missing disk (row 1)
- `tests/replace-stale.sh`: stale parity after replace (row 2)
- `tests/replace-write-race.sh`: files written during a replace are lost if another disk fails later (row 2)
- `tests/convert-then-replace.sh`: replace right after a conversion from raid1 to raid5, without a remount (row 2)
- `tests/replace-two-missing.sh`: two missing disks (rows 3 and 4)
- `tests/replace-read-errors.sh`: read errors on two disks during a replace (row 14)
- `tests/replace-write-errors.sh`: write errors on two disks during a replace (row 15, raid5)

They need root and create their own loop devices. Run them in a VM. All other
numbers come from a VM test runner that is not in this repository yet.

### Test cases for fstests

[fstests](https://git.kernel.org/pub/scm/fs/xfs/xfstests-dev.git) is the common test suite for Linux filesystems. We send a
test case for a bug together with the patch, so that it is noticed if the bug comes back. The numbers can still change when
they are accepted.

| Test | Bug | Without the patch | With the patch | Sent |
|---|---|---|---|---|
| [btrfs/362](../tests/fstests/362) | row 5, [interrupted replace](interrupted-replace.md) | fails in 15 of 15 runs | passes in 15 of 15 | [27 December 2026, version 2](https://lore.kernel.org/fstests/20261227074421.246094-1-caberliner@gmail.com/), its 3 runs each gave the same result |
| [btrfs/365](../tests/fstests/365) | row 3, [two missing disks](two-missing-disks.md) | fails in 21 of 21 runs | passes in 21 of 21 | [23 December 2026, version 2](https://lore.kernel.org/fstests/20261223110000.365003-1-caberliner@gmail.com/), [reviewed by Qu Wenruo](https://lore.kernel.org/fstests/14d79e72-c1c2-4b24-9840-7a8321b118d2@suse.com/) |
| [btrfs/367](../tests/fstests/367) | row 24, writing after an incomplete conversion from raid1 to raid5 | fails in 3 of 3 runs, 638 of 1200 files damaged | passes in 3 of 3 | not sent |
| [btrfs/368](../tests/fstests/368) | row 5, [replace started during a scrub](interrupted-replace.md#second-cause-a-running-scrub) | fails in 34 of 34 runs | passes in 34 of 34 | [27 December 2026, version 2](https://lore.kernel.org/fstests/20261227074423.246121-1-caberliner@gmail.com/), its 3 runs each gave the same result |
| [btrfs/369](../tests/fstests/369) | raid1, a different bad block on each disk ([speed-ups, patch 3](speed-ups.md)) | fails in 13 of 13 runs | passes in 13 of 13 | [24 December 2026, version 2](https://lore.kernel.org/fstests/20261224115436.876387-1-caberliner@gmail.com/) |
| [btrfs/370](../tests/fstests/370) | row 19, good blocks reported as unreadable | fails in 11 of 11 runs | passes in 11 of 11 | [24 December 2026, version 2](https://lore.kernel.org/fstests/20261224115436.876387-1-caberliner@gmail.com/) |
| [btrfs/371](../tests/fstests/371) | row 2, [files deleted before the replace](torstein-series.md) | fails in 11 of 11 runs, with version 2 by Torstein Eide only the part after a conversion | passes in 11 of 11 with version 2 + fix for patch 4 | [24 December 2026](https://lore.kernel.org/fstests/20261224115438.876450-1-caberliner@gmail.com/) |
| [btrfs/372](../tests/fstests/372) | row 2, small writes during the replace | fails in 11 of 11 runs | passes in 11 of 11 with patch 1 or all of version 2 | [24 December 2026](https://lore.kernel.org/fstests/20261224115438.876450-1-caberliner@gmail.com/) |
| [btrfs/381](../tests/fstests/381) | row 25, mount with `clear_cache` | fails in 3 of 3 runs | passes in 5 of 5 with the revert | [25 December 2026](https://lore.kernel.org/fstests/20261225081548.329879-1-caberliner@gmail.com/) |
| [btrfs/378](../tests/fstests/378) | row 20, wrong parity after `replace -r` | fails in 3 of 3 runs | passes in 3 of 3 with the accepted patch | not sent |
| [btrfs/380](../tests/fstests/380) | row 21, a read-only scrub writes parity | fails in 3 of 3 runs | passes in 3 of 3 with the accepted patch | not sent |
| [btrfs/382](../tests/fstests/382) | row 23, one block that can't be repaired stops the scrub | fails in 3 of 3 runs | passes in 3 of 3 | not sent |
| [btrfs/404](../tests/fstests/404) | row 24, data written before a disk was added to a degraded raid1 | fails in 3 of 3 runs | passes in 3 of 3 | not sent |
| [btrfs/383](../tests/fstests/383) | row 31, reading a file without checksums overwrites good blocks | fails in 3 of 3 runs | passes in 3 of 3 | not sent |
| [btrfs/405](../tests/fstests/405) | row 4, "no space" after a missing disk was replaced | fails in 8 of 8 runs (3 with default options, 5 with other mkfs options) | passes in 8 of 8 | [27 December 2026, version 2](https://lore.kernel.org/fstests/20261227111808.527814-1-caberliner@gmail.com/) |
| [btrfs/430](../tests/fstests/430) | row 26, replace with a read error and a wrong parity | fails in 3 of 3 runs | passes in 3 of 3 | [27 December 2026](https://lore.kernel.org/fstests/20261227145302.1109021-1-caberliner@gmail.com/) |
| [btrfs/431](../tests/fstests/431) | row 26, scrub of a raid1 file without checksums overwrites good blocks | fails in 3 of 3 runs | passes in 3 of 3 | not sent |
| [btrfs/407](../tests/fstests/407), [408](../tests/fstests/408), [409](../tests/fstests/409) | row 8, write errors on the new disk | fail in 3 of 3 runs | pass in 3 of 3 | not sent |
| [btrfs/410](../tests/fstests/410) | row 29, first mount with `clear_cache` | fails in 3 of 3 runs | passes in 3 of 3 | not sent |
| [btrfs/411](../tests/fstests/411) | row 28, remount with `clear_cache` | fails or crashes in 6 of 6 runs | passes in 6 of 6 | [27 December 2026](https://lore.kernel.org/fstests/20261227191139.1745209-1-caberliner@gmail.com/) |
| [btrfs/433](../tests/fstests/433) | row 8, a disk vanishes during a replace or while it is removed ([patch](../patches/write-errors/0001-btrfs-fix-the-device-counters-if-a-device-vanishes-d.patch)) | fails in 3 of 3 runs, or **crashes the kernel** (3 of 3 on another machine) | passes in 3 of 3 on both | not sent |
| [btrfs/434](../tests/fstests/434) | row 27, "no space" on the first replace | fails in 3 of 3 runs | passes in 3 of 3 | not sent |
| [btrfs/440](../tests/fstests/440) | row 1, write hole | fails in 3 of 3 runs | passes in 3 of 3 with an older state of the [next version](../experimental/write-hole-next/README.md) | not sent |

- btrfs/370 still fails on disks with 4K logical sectors, as the dm-dust helper of fstests always uses 512 bytes. btrfs/369 version 2 was also run on such disks: 3 of 3 runs fail without the patch, 3 of 3 pass with it.
- **Existing tests:** all 363 btrfs tests were run once with the patch for row 3 and once with the patch for row 5: no new failure,
  only btrfs/282 fails, also on the base. Before that, the 19 tests about replace were run 3 times each on the base and with the patch for row 3 and the patch for
  row 5, each alone. All 57 runs passed on all three kernels.
- To run the new tests, copy the two files of a test (`362` and `362.out`) to `tests/btrfs/` of fstests.
- Next: larger runs of the existing tests for the base and each patch, and test cases for more rows.
