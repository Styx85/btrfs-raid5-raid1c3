# Two missing disks mixed up during replace: status

As of 23 December 2026. This is row 3 of the [error table](../README.md#problems-ideas-and-results).

**The bug:** two disks of a raid6 pool are missing and one of them is replaced. btrfs can then
write the content of the *other* missing disk to the new one. The replace reports 0 errors.

| Question | State |
|---|---|
| Reproduced? | yes, in the VM on the unpatched base |
| Fixed? | yes, one changed line, [patch 0001](../patches/0001-btrfs-scrub-do-not-mix-up-missing-devices-during-rep.patch), 0 of 12 orders with damage or a crash |
| Sent to the mailing list? | yes, [20 December 2026](https://ratatoskr.run/linux-btrfs/2026/12/18202955). [Version 2](https://lore.kernel.org/linux-btrfs/20261223090100.365002-1-caberliner@gmail.com/) with the same code and a clearer description was sent on 23 December 2026 |
| Accepted? | patch [reviewed by Qu Wenruo](https://lore.kernel.org/linux-btrfs/3cfb8e06-d340-4c75-8c78-699997228553@gmx.com/) on 23 December 2026, to be added to for-next soon. The test case was [reviewed](https://lore.kernel.org/fstests/14d79e72-c1c2-4b24-9840-7a8321b118d2@suse.com/) too |
| Test case for fstests? | sent on 23 December 2026, [version 2](https://lore.kernel.org/fstests/20261223110000.365003-1-caberliner@gmail.com/) is easier to read after a comment in the review ([version 1](https://lore.kernel.org/fstests/20261223090000.365001-1-caberliner@gmail.com/)). It fails in 21 of 21 runs without the patch, passes in 21 of 21 with it. The 19 existing replace tests pass 3 of 3 times each, with and without the patch |
| Reported before? | no earlier report found |
| Tested on real disks? | **not yet**, [see below](#real-disks) |

## Who is affected

| Profile | Effect |
|---|---|
| raid6, files without checksums (`nodatasum`, `nodatacow`) | **wrong content**, and a scrub afterwards finds no errors |
| raid6, files with checksums | files stay readable, but the new disk gets bad blocks that have to be repaired from the other disks |
| raid1c3, raid1c4 | the extra write has the same content, so no damage |
| any of these, kernel with `CONFIG_BTRFS_ASSERT` | the kernel can crash during the replace |
| raid5, raid1, raid10 | not affected, they do not survive two missing disks of the same chunk |

A pool with raid5 data and raid1c3 metadata, the goal of this repository, does not lose data
through this bug. It matters for raid6.

## Cause and fix

The replace looks for the part of each chunk that belongs to the missing disk. It compares the
block device pointer and the position on the disk. A missing disk has no block device, so the
pointer is empty for *all* missing disks. If two of them have a chunk at the same position,
both match. The second one is written over the first if it comes later in the chunk.

The fix compares the btrfs device itself. That was the case until a [cleanup in
2012](https://lore.kernel.org/linux-btrfs/6a89c4ce95ebf55b119c9e7560b3e64d03a78305.1352217243.git.sbehrens@giantdisaster.de). It was harmless
then: profiles that survive two missing disks were added later.

## Tests in the VM

raid6 data, raid1c3 metadata, 4 disks, 200 files. Two disks are missing and are replaced one
after the other, in all 12 possible orders. Script:
[`tests/replace-two-missing.sh`](../tests/replace-two-missing.sh)

| | Unpatched | All patches (0001 to 0008) |
|---|---|---|
| Without checksums: orders with damaged files | 3 of 12, each time 100 of 200 files | 0 of 12 |
| With `CONFIG_BTRFS_ASSERT`: orders with a crash | 6 of 12 | 0 of 12 |

- **Each order ran once** per kernel. The result depends on the position of the chunks, not on timing.
- **Damaged orders:** 2 then 3, 2 then 4, 3 then 4. The files were already wrong after the first replace.
- **With checksums**, 2 then 3 and 3 then 4 were tested without the assertion: all files readable,
  1600 checksum errors counted on the new disk.
- **Disk 1 first:** in these 3 orders the second replace stopped with "no space" on the unpatched
  kernel. That is a [separate bug](../README.md#problems-ideas-and-results), row 4, fixed by patch 0002.

## Real disks

Not tested yet. Three spare disks are available, and used as whole disks they can't show the
damage: raid6 on three disks has only one data block per stripe, so the data and both parity
blocks are identical (derived from how raid6 is calculated, not tested). The plan is two areas per disk, which gives four pool devices and two
replacements. This shows the bug on real hardware, but not the behaviour of six real disks.
