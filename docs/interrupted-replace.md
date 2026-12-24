# Interrupted replace skips data: status

As of 23 December 2026. This is row 5 of the [error table](../README.md#problems-ideas-and-results).

**The bug:** a running replace is interrupted by an unmount or a remount to read-only. When it
resumes, it can skip the rest of the chunk it was copying. The data is then missing on the new
disk, but the replace finishes with 0 errors.

| Question | State |
|---|---|
| Reproduced? | yes, in the VM, triggered on purpose: 28 of 28 runs |
| Fixed? | yes, [patch 0004](../patches/0004-btrfs-dev-replace-only-advance-the-cursor-after-a-co.patch), 0 of 28 runs with missing data |
| Sent to the mailing list? | yes, [22 December 2026](https://lore.kernel.org/linux-btrfs/20261222094754.244112-1-caberliner@gmail.com/). [Qu Wenruo replied](https://lore.kernel.org/linux-btrfs/bf850f1f-5b18-43f6-b32c-20a2dd41c500@suse.com/) the same day: the code looks good to him, the description has to be rewritten and a script to reproduce the bug is wanted. [Version 2](https://lore.kernel.org/linux-btrfs/20261223080100.362002-1-caberliner@gmail.com/) and a [test case for fstests](https://lore.kernel.org/fstests/20261223080000.362001-1-caberliner@gmail.com/) were sent on 23 December 2026. Version 2 of the patch was [reviewed by Qu Wenruo](https://lore.kernel.org/linux-btrfs/fc700a8b-5d0a-4f27-bbb1-46f7115045ac@gmx.com/) on 23 December 2026, it is not merged yet |
| Test case for fstests? | fails in 15 of 15 runs without the patch, passes in 15 of 15 with it. The 19 existing replace tests pass 3 of 3 times each, with and without the patch |
| Reported before? | fixed in 2013, came back in 2016. No report of the return found |
| Tested on real disks? | **not yet**, [see below](#real-disks) |

## Who is affected

- **All profiles that were tested**, also raid1: raid0, raid1, raid5 and raid6. `single`, `dup`,
  raid10, raid1c3 and raid1c4 are not tested, but use the same code.
- **Only if a transaction is committed after the interruption.** Without that nothing is lost.
  How often this happens in daily use is not known.
- **With checksums** a scrub finds the gap. **Without checksums** (`nodatasum`, `nodatacow`)
  the scrub prints "no errors found" although data is missing.

## Cause and fix

btrfs remembers with a cursor how far the replace has got. It moved the cursor to the end of a
chunk even if the copy of this chunk was interrupted in the middle. If that cursor was written
to disk, the resumed replace continued behind the chunk.

The patch only moves the cursor after a completely copied chunk. An interrupted chunk is copied
again from its start.

[Ilya Dryomov fixed this in 2013](https://lore.kernel.org/linux-btrfs/1381142577-7957-1-git-send-email-idryomov@gmail.com).
[Another fix in 2016](https://lore.kernel.org/linux-btrfs/1463719510-3014-1-git-send-email-fdmanana@kernel.org)
had to move the update of the cursor to an earlier place, before the check for the interruption.
As a side effect the bug was back.

## Not covered

- **Zoned disks:** a resumed replace seems to skip block groups there for another reason. Found by
  reading the code, not tested.
- **A scrub of another disk that is already running when the replace starts** overwrites the cursor of
  the replace, also with 0004. [See below](#second-cause-a-running-scrub).

## Tests in the VM

Mount with `nodiscard`, start a replace, delete a large preallocated file, remount read-only in
the middle of a data chunk, then unmount and mount again (3 runs per row) or remount read-write
(1 run per row). Deleting the now unused block groups causes the commit that the bug needs. After
the resumed replace, the data chunks of the old and the new disk are compared directly.

| Data profile | Runs with missing data: base | Base + 0004 | Damage on the base |
|---|---|---|---|
| raid0 | 4 of 4 | 0 of 4 | 4 files unreadable |
| raid1 | 4 of 4 | 0 of 4 | 5 files unreadable once the good disk is gone |
| raid1, `nodatasum` | 4 of 4 | 0 of 4 | 5 files with wrong content once the good disk is gone, in 1 run already before |
| raid5 | 4 of 4 | 0 of 4 | files unreadable without 1 more disk, for 2 of the 3 disks |
| raid5, `nodatasum` | 4 of 4 | 0 of 4 | 4 files with wrong content, with all disks present |
| raid6 | 4 of 4 | 0 of 4 | files unreadable without 2 more disks, for 3 of the 10 pairs |
| raid6, `nodatasum` | 4 of 4 | 0 of 4 | 3 or 4 files with wrong content, with all disks present |

- 68 to 276 MiB were missing on the new disk, with 0004 always 0.
- The mail and the patch description show 3 of 3 for the two raid6 rows. One more run per row
  and kernel was made after the mail was sent, with the same result.
- In another test on raid5, 2 files were still lost with 0004 alone after a disk was removed. The
  same blocks were lost without an interruption, so this is not the gap but most likely the
  stale parity of row 2. It was gone with 0001 and 0003 added.
- Runs in which the pool was too small for the test are not counted.

## Real disks

Not tested yet. Planned on three spare disks: raid1 on two of them, the third one is the
replacement, the unpatched base against 0004 alone.

## Second cause: a running scrub

A scrub cannot be started during a replace. But if a scrub of another disk is already running when the
replace starts, it writes its own position into the cursor of the replace. After an interruption the
resumed replace skips everything before that position and reports "finished, 0 write errs".

raid1, disk A is scrubbed while disk B is replaced, 250 files, read only from the new disk afterwards.
3 runs per number, all 54 runs valid, 23 December 2026:

| Case | Base | Base + 0004 | 0004 + set the cursor only for a replace |
|---|---|---|---|
| Scrub running, unmount and mount again | 230 / 230 / 230 files wrong | 160 / 158 / 160 | **0 / 0 / 0** |
| Scrub running, crash | 160 / 160 / 160 | 160 / 160 / 160 | **0 / 0 / 0** |
| 4 control cases without a running scrub | 0 | 0 | 0 |

raid5 and raid6 with raid1c3 metadata, 325 files, 6 runs per number (half of them unmounted, half crashed), base + 0004:

| Read with | 0004 alone | 0004 + 0012 |
|---|---|---|
| raid5, disk A missing too | 106 to 107 files wrong | **0** |
| raid6, disks A and C missing too | 44 to 45 files wrong | **0** |

- As long as all other disks are there, everything can be read. The missing copy only matters when more disks fail.
- 0012 does not need 0004 to work (raid1, 18 of 18 runs without a wrong file), but both change the same lines.
- 12 runs with a memory checker (KASAN) and Lockdep, no message.
- Not tested: zoned disks, a real power cut with a lost disk cache, how often this happens in practice.
- [Patch 0012](../patches/0012-btrfs-scrub-only-update-the-replace-cursor-for-a-rep.patch) was [sent to linux-btrfs](https://lore.kernel.org/linux-btrfs/20261223200758.1494579-1-caberliner@gmail.com/) on 23 December 2026, with a
  [test case for fstests](https://lore.kernel.org/fstests/20261223200800.1494604-1-caberliner@gmail.com/).
