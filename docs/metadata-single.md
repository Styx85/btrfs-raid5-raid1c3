# Metadata becomes `single`: status

As of 23 December 2026. This is row 13 of the [error table](../README.md#problems-ideas-and-results).

**The bug:** a disk is missing and fewer disks are left than the profile needs, for example 2 disks
with raid1c3. If btrfs needs a new metadata chunk now, it creates it with **only one copy** (`single`),
although two disks are there. This also happens during the replace itself, which reports no error.
If the disk with the only copy is lost later, the pool can't be mounted or files are gone.

**This affects the goal of this repository directly:** raid5 data and raid1c3 metadata on 3 disks.

| Question | State |
|---|---|
| Reproduced? | yes, in the VM: 8 of 12 cases not mountable after losing one more disk |
| Fixed? | mostly, with a [patch by Logan Finley](https://lore.kernel.org/linux-btrfs/20260811230427.4059275-1-logan_finley@selinc.com): 0 of 6, and [no loss in 35 of 35 runs](#the-patch-alone-on-the-unpatched-base) with the patch alone |
| On the mailing list? | known since 2015. The patch by Logan Finley is from August 2026, reviewed by Qu Wenruo, who wants more reviews before it is merged. Not merged yet |
| Workaround? | yes, [a balance after the replace](#what-you-can-do-now): 0 of 6 |
| Tested on real disks? | **not yet**, [see below](#next-tests) |

## What you can do now

- **Use at least 4 disks** with raid1c3. With one missing disk 3 are left, and nothing becomes `single`.
- **After every replace** check with `btrfs filesystem usage <mountpoint>` for `single` and run:

  ```sh
  btrfs balance start -f -dconvert=raid5,soft -mconvert=raid1c3,soft -sconvert=raid1c3,soft <mountpoint>
  ```

- Write as little as possible while a disk is missing.

## The patch by Logan Finley

If raid1c4 is not possible, use raid1c3, and if that is not possible, raid1. So new metadata still has
at least two copies while a disk is missing. It has one copy less than wanted until the balance.
It does not cover raid6 metadata.

Qu Wenruo [reviewed it](https://lore.kernel.org/linux-btrfs/20260811230427.4059275-1-logan_finley@selinc.com/t)
and called it a good middle ground. The complete solution would be to create chunks on the missing disk
too, which needs larger changes.

Older proposals, all for raid1: [Zhao Lei
2015](https://lore.kernel.org/linux-btrfs/235d36018fd877b09cfc9f3d4e2fd32ef5d43cde.1437126914.git.zhaolei@cn.fujitsu.com),
[Anand Jain 2016](https://lore.kernel.org/linux-btrfs/1461812780-538-1-git-send-email-anand.jain@oracle.com/),
Qu Wenruo 2019 ([August](https://lore.kernel.org/linux-btrfs/20190829071731.11521-1-wqu@suse.com),
[November](https://lore.kernel.org/linux-btrfs/20191107062710.67964-1-wqu@suse.com)).

## Tests in the VM

raid5 data. One disk is missing, files are written, the disk is replaced, then each disk is removed in
turn. Cases in which the pool could not be mounted:

| Metadata | Disks | Without the patch | With the patch | Without the patch, with balance |
|---|---|---|---|---|
| raid1c3 | 3 | **8 of 12** | 0 of 6 | 0 of 6 |
| raid1c4 | 4 | 2 of 4 | 0 of 4 | – |
| raid1c3 | 4 | 0 of 8 | – | – |

Half of the raid1c3 runs without the patch were on the unpatched base, the other half with our own
patches, with the same result. The kernel with the patch by Logan Finley also had our own patches.

### The patch alone on the unpatched base

35 valid runs per kernel and a few repeats (last two rows), raid5 data. One disk is missing, files are written, the disk is replaced, no balance. Then
each disk is removed in turn:

| Test | Without the patch | With the patch |
|---|---|---|
| raid1c3, 3 disks | not mountable without disk 3 in 5 of 5 runs | every single disk can be missing |
| raid1c4, 4 disks | not mountable without disk 4 in 5 of 5 runs | every single disk can be missing |
| Both, mounted writable and read-only (separate runs) | not mountable in 12 of 12 | always mountable, 12 of 12 |
| raid1c3, 3 disks, 200,000 small files written while the disk is missing | 5 of 5 runs with loss: about 110,000 files unreadable without disk 2, not mountable without disk 3 | no file lost in 5 of 5 |

- The balance is still needed afterwards to get the full number of copies back.
- Mounted writable, the unpatched pool could not be mounted without disk 2 either in 4 of 4 runs.
- Virtual disks. The last row has not been checked by a second reviewer yet.

### More runs

- **raid1c3, 3 disks, one missing.** With few new files no new chunk was needed, and
  the replace itself added `single` chunks. With 200,000 small files written while the
  disk was missing, there were `single` metadata chunks on both remaining disks even
  before the replace. When one of these disks was lost after the replace, about 111,700
  of 200,730 files were gone, with the other one the pool could not be mounted (2 of 2
  runs).
- **raid6 data and metadata, 4 disks, two missing, one replaced.** The replace added
  `single` chunks here too. What happened when one more disk was lost:

  | Kernel | Balance after the replace | Runs | Result |
  |---|---|---|---|
  | Base | no | 3 | without disk 4: not mountable in 3 of 3. Without disk 3: files lost or not mountable in 3 of 3 |
  | 0001, 0003, 0004 | no | 4 | without disk 4: not mountable in 4 of 4. Without disk 3: no loss |
  | Base | yes | 1 | no `single` chunks left, but 77 or 151 of 730 files unreadable, depending on the disk |
  | 0001, 0003, 0004 | yes | 2 | no loss |

  Disks 1 and 2 were missing, disk 1 was replaced. The balance ran with
  `-f -mconvert=raid6,soft -sconvert=raid6,soft` while disk 2 was still missing.
  So raid6 metadata needs both, the patches and the balance. Which of the three patches
  is needed was not tested. Runs that hang (rows 17 and 18) are not counted.
- After the loss of a disk the pool was only mounted read-only (`degraded,ro`) and all
  files were read in these runs.

## Next tests

1. Done: the patch by Logan Finley alone on the unpatched base, in the VM.
2. The same on three real spare disks: raid5 data, raid1c3 metadata, one disk replaced.
3. If the results are good, report them on the list (`Tested-by`). The patch is waiting for exactly
   this kind of feedback.
