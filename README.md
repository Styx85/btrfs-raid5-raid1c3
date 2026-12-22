# btrfs: raid5 data + raid1c3 metadata

**Goal:** a btrfs pool with data in `raid5` and metadata in `raid1c3` that
survives a power cut, a dead disk and a disk replacement without losing files.

This is what I would like to run on my home server. btrfs itself calls RAID5/6
[unstable](https://btrfs.readthedocs.io/en/latest/Status.html), and the goal is
**not reached yet**: there is only a first prototype against the write hole.

> **Experimental.** Tested only in virtual machines, mostly with virtual disks. On
> real spare disks only the write hole prototype and one speed-up patch were tried.
> Do not use these patches on data you care about. They are not reviewed by the
> btrfs developers. The code and the tests were written with the help of an AI
> assistant (Claude).

## Problems, ideas and results

- **Base:** btrfs for-next at `fbedd949320` (20 December 2026)
- **VM result:** unpatched → with all patches of this repository
- **Mailing list:** what others have proposed or reported. Searched in a copy of
  the complete linux-btrfs archive (171,375 mails, up to 21 December 2026). "none
  found" means that we found nothing, not that there is nothing
- "reported" means: taken from the source, not reproduced here

| # | Error | State upstream | Mailing list | Idea | Our patch | VM result | Real disks |
|---|---|---|---|---|---|---|---|
| 1 | **Write hole:** power cut during a small write, then a disk dies. Old, unrelated files are lost. | open, [documented](https://btrfs.readthedocs.io/en/latest/btrfs-man5.html#raid56-status-and-recommended-practices) | [several proposals](docs/background.md#proposals-to-close-the-write-hole) | Never put new data next to committed data in the same full stripe. Not a new idea: [Zygo Blaxell, 2016](https://lore.kernel.org/linux-btrfs/20160624163929.GE14667@hungrycats.org). | [prototype](experimental/write-hole-prototype.patch), [limits](#write-hole-prototype) | raid5: 108 of 220 cases with loss → 0 of 220; raid6 with two missing disks: 72 of 168 → 0 of 168 | raid5, 3 old disks: 11 of 30 power cuts with damage → 0 of 30, [details](#write-hole-prototype-on-real-disks) |
| 2 | **Stale parity after replace:** free blocks are not copied, but parity still covers them. If another disk dies later, files are lost. | open | [our report](https://ratatoskr.run/linux-btrfs/2026/12/18202954); maybe the same: [Yauhen Kharuzhy 2016](https://lore.kernel.org/linux-btrfs/20160502184305.GL21960@jeknote.loshitsa1.net), errors on the second replace, cause never found. [Patch by Torstein Eide](https://lore.kernel.org/linux-btrfs/20261221-btrfs-raid56-replace-parity-v1-1-9563bb1bf000@gmail.com/) for our report, 21 December 2026: fixes the stale parity test of this row, but not all writes during a replace, [compared here](#comparison-with-the-patch-by-torstein-eide) | Copy everything that parity covers, not only used blocks. | [0003](patches/0003-btrfs-raid56-keep-parity-consistent-during-device-re.patch) | 16 of 112 replaces with loss → 0 of 112 | – |
| 3 | **Two missing disks mixed up** during replace (raid6, raid1c3, raid1c4). Wrong data on the new disk. | open | [our patch](https://ratatoskr.run/linux-btrfs/2026/12/18202955); no earlier report found | Compare the device, not its empty block device pointer. | [0001](patches/0001-btrfs-scrub-do-not-mix-up-missing-devices-during-rep.patch) | without checksums 3 of 12 orders with damaged files, with `CONFIG_BTRFS_ASSERT` 6 of 12 crash → 0 of 12 | – |
| 4 | **"No space" on the second replace** after two disks were missing. | open | none found in the whole archive (the code was posted in February 2026) | Recalculate the available space after a replace. | [0002](patches/0002-btrfs-update-per-profile-available-space-after-devic.patch) | 3 of 12 orders failed → 0 of 12 | – |
| 5 | **Interrupted replace skips data:** after an unmount or a remount to read-only in the middle, the resumed replace can leave a gap and still reports success. Does not depend on the profile, raid1 is affected too. Only happens if a transaction is committed after the interruption. | open again: fixed in 2013, came back in 2016; patch posted | [our patch](https://lore.kernel.org/linux-btrfs/20261222094754.244112-1-caberliner@gmail.com/), 22 December 2026. [Fix by Ilya Dryomov 2013](https://lore.kernel.org/linux-btrfs/1381142577-7957-1-git-send-email-idryomov@gmail.com), undone by [another fix 2016](https://lore.kernel.org/linux-btrfs/1463719510-3014-1-git-send-email-fdmanana@kernel.org); no report of that found | Only move the cursor after a completely copied chunk. | [0004](patches/0004-btrfs-dev-replace-only-advance-the-cursor-after-a-co.patch) | triggered on purpose, 0004 alone: 28 of 28 runs with missing data → 0 of 28, [details](#notes-on-row-5) | – |
| 6 | **Not mountable after `replace cancel`** and an unmount. | open, patch posted | [patch by Qu Wenruo](https://lore.kernel.org/linux-btrfs/2aea43e5ab371e941bc4c489536a44399f73885a.1797832239.git.wqu@suse.com), 21 December 2026, same bug, more complete fix (also safe against a crash); [same message, other cause](https://ratatoskr.run/linux-btrfs/2026/03/7628257/t) | Write the canceled state to disk at once. | [0005](patches/0005-btrfs-dev-replace-write-back-the-canceled-state.patch) | 3 of 3 not mountable → 0 of 3 | – |
| 7 | **False I/O error on good data:** checksums are zeroed before they are deleted, a small write can read them in between. | open | none found in the whole archive | Do not zero them, just delete them. | [0006](patches/0006-btrfs-do-not-zero-csums-before-they-are-deleted.patch) | not seen in 13 unpatched runs (a 14th ran out of space in the VM); with an early version of 0003 alone 4 of 14 → 0 of 13 | – |
| 8 | **Write errors on the new disk are ignored:** replace reports "finished, 0 write errs", both for copied data and for normal writes. All profiles. | open | probably hit by users: [2024](https://lore.kernel.org/linux-btrfs/98c97077-b801-46b0-9410-8cc57780a0c0@roosoft.ltd.uk) and [2026](https://lore.kernel.org/linux-btrfs/CAAYHqBbwwFUD5C7SyRYmrXKYtZfx=_=hQpXrSfk=oi5Dp=QUAA@mail.gmail.com), both without reported errors, but with more than 60 million write errors on the new disk, then not mountable; cause not named there | Count the errors and keep the old disk if there are any. | [0007](patches/0007-btrfs-dev-replace-fail-if-the-target-device-had-writ.patch) | reports success, later loss → replace fails, old disk stays, no loss | – |
| 9 | **Paused replace, mounted degraded without the new disk:** files written meanwhile are missing on it later. | open | no user report found; [Christian Brauner 2026](https://lore.kernel.org/linux-btrfs/20260616-work-btrfs-preexisting-fixes-v1-7-c4abe2f6d4f0@kernel.org) fixes a similar case with balance | Start the replace over in that case. | [0008](patches/0008-btrfs-dev-replace-start-over-if-the-target-device-wa.patch) | loss in the only run → 0 of 6 | – |
| 10 | **Replace can hang at the end**, probably because a memory barrier is missing. | hangs reported since 2020, barrier still missing in the base | hangs reported by Zygo Blaxell [2020](https://lore.kernel.org/linux-btrfs/20200627024256.GT10769@hungrycats.org) and [2021](https://lore.kernel.org/linux-btrfs/20211129214647.GH17148@hungrycats.org). Nikolay Borisov [suspected the barrier](https://lore.kernel.org/linux-btrfs/cfceba98-f925-8a95-5b09-caec932efc42@suse.com) and proposed a one-line change, with it [37 replaces ran without a hang](https://lore.kernel.org/linux-btrfs/YdDB0PSBKa2GMAPV@hungrycats.org). Same change as a patch by [Fan Ye 2026](https://lore.kernel.org/linux-btrfs/20260822-btrfs-dev-replace-bio-counter-barrier-v1-1-e718ae7d25e5@gmail.com) | Use the wake-up variant with a barrier. | none, see their patch | artificial test in the kernel, waiter not done after 200 ms: 228 times in 4.0 million rounds → 0 in 4.7 million with their patch | – |
| 11 | **Use after free of the new disk** when a suspended replace is canceled, or when a replace fails to start. | reported, reproduced on the base | [series by Christian Brauner](https://lore.kernel.org/linux-btrfs/20260616-work-btrfs-preexisting-fixes-v1-0-c4abe2f6d4f0@kernel.org), June 2026, no reply found; similar bug fixed by [Qu Wenruo 2017](https://lore.kernel.org/linux-btrfs/20170330063251.16872-5-quwenruo@cn.fujitsu.com) | Wait for running writes before freeing the disk. | none, see their series | with a memory checker (KASAN) and slowed down disks. Base: cancel 2 of 2. On top of 0001 to 0008: cancel 2 of 2, failed start (forced error) 2 of 3 → with patches 3 to 5 of their series (adapted) 0 of 2 and 0 of 5 | – |
| 12 | **Full balance of a raid6 pool under load** stops with "no space" while it moves the raid1c3 metadata. No data lost. | open | no report of the same case found; maybe related: [RFC by Qu Wenruo 2019](https://lore.kernel.org/linux-btrfs/20191121075455.31383-1-wqu@suse.com) | – | none | reproduced, unchanged | – |
| 13 | **Metadata becomes `single`** with fewer than 3 disks left. It happens when new chunks are needed while a disk is missing, and also during the replace itself, which reports no error. raid6 metadata with two missing disks is affected too. If a disk with one of the only copies is lost later, the pool can't be mounted. | known since 2015, still open | proposals by [Zhao Lei 2015](https://lore.kernel.org/linux-btrfs/235d36018fd877b09cfc9f3d4e2fd32ef5d43cde.1437126914.git.zhaolei@cn.fujitsu.com), [Anand Jain 2016](https://lore.kernel.org/linux-btrfs/1461812780-538-1-git-send-email-anand.jain@oracle.com/), Qu Wenruo 2019 ([August](https://lore.kernel.org/linux-btrfs/20190829071731.11521-1-wqu@suse.com), [November](https://lore.kernel.org/linux-btrfs/20191107062710.67964-1-wqu@suse.com)), all for raid1, and [Logan Finley 2026](https://lore.kernel.org/linux-btrfs/20260811230427.4059275-1-logan_finley@selinc.com), who also covers raid1c3 and raid1c4 (reviewed by Qu Wenruo, not merged). With it the new metadata has one copy less until the balance | Use at least 4 disks. After a replace run `btrfs balance start -f -dconvert=raid5,soft -mconvert=raid1c3,soft -sconvert=raid1c3,soft <mountpoint>`. | none, see the patch by Logan Finley | 3 disks: unmountable after losing a disk in 8 of 12 cases → 0 of 6 with their patch, or 0 of 6 after the balance. raid1c4 with 4 disks: 2 of 4 → 0 of 4 with their patch. raid1c3 with 4 disks: 0 of 8 even without it, [more runs, raid6](#notes-on-row-13) | – |
| 14 | **Rebuild from too many failed disks:** while a replace is running, raid5 accepts two disks with read errors at once. A small write then damages neighbouring data without checksums, or the kernel crashes with `CONFIG_BTRFS_ASSERT`. | open | none found in the whole archive | Do not raise the limit of tolerated errors during a replace. | [0009](patches/0009-btrfs-do-not-tolerate-an-extra-failed-device-during-.patch) | 3 of 3 runs with damaged blocks → 0 of 3; the crash is gone too | – |
| 15 | **Lost writes reported as successful:** while a replace is running, failed writes to two old disks at once are accepted (raid5, raid1). The new data can then be on no disk at all, without an error. | open | none found in the whole archive | Same patch as row 14. Errors of the new disk do not count, as the old one still has the data. | [0009](patches/0009-btrfs-do-not-tolerate-an-extra-failed-device-during-.patch) | direct writes to two failing disks. raid5: 43 of 128 lost without an error → 0; raid1: 128 of 128 → 1 of 1024, [not from the replace](#notes-on-row-15) | – |
| 16 | **Memory corruption with a missing new disk:** a replace was interrupted, then the pool is mounted degraded and the new disk can't be opened. Small writes write behind a buffer in the kernel (raid5 and raid6 with 4, 8, 12 … disks). | open | none found in the whole archive | The new disk has no entry in this buffer, so skip it. | [0010](patches/0010-btrfs-raid56-fix-out-of-bounds-write-with-a-missing-.patch) | raid5 with 4 disks, memory checker (KASAN): out-of-bounds write on the base (1 of 1) and on top of 0001 to 0008 (1 of 1) → none with the fix (1 run) | – |
| 17 | **Replace of a missing disk hangs at the end** while files are read and written. The pool is then blocked. | open | not reported by us yet. Same symptom, maybe the same bug: Zygo Blaxell [2020](https://lore.kernel.org/linux-btrfs/20200627024256.GT10769@hungrycats.org), raid5 with a failed disk (see also row 10), and [2022](https://lore.kernel.org/linux-btrfs/Yt4tDieKURNGuysK@hungrycats.org), "often a hang at the end of a raid5 replace" | – | none | raid5 with raid5 metadata, 3 disks, 2 CPUs: 6 of 8 runs hang on the base, 3 of 7 with 0001, 0003 and 0004 (not tested with all ten patches), [details](#notes-on-row-17) | – |
| 18 | **Writing with two missing disks hangs**, raid6 data with raid6 metadata. No replace needed. | open | not reported by us yet, no report of it found (171,462 mails, up to 22 December 2026). The kernel already avoids a [related deadlock](https://lore.kernel.org/linux-btrfs/6620c738ea5f959085bfad0c0c843880f4c4e6e2.1668384746.git.wqu@suse.com) (Qu Wenruo 2022), but only if data and metadata share the same chunks | Do not use raid6 for metadata, but raid1c3. | none | 4 disks, 2 CPUs: 3 of 5 runs hang on the base, 1 of 5 with 0001, 0003 and 0004, [details](#notes-on-row-18) | – |

### Final test series in the VM

Patches 0009 and 0010 are newer, they were only tested for rows 14 to 16.

100 runs with patches 0001 to 0008 on 21 December 2026, raid5 and raid6 data with
mostly raid1c3 metadata. After most scenarios each disk (raid6: also each pair) was
removed in turn and every file was compared with its checksum.

| Part | Runs | Result |
|---|---|---|
| Stale parity | 16 | 112 replaces and 16 controls, 0 with loss |
| Crash, cancel, bad target, paused replace, continuous replace under load | 33 | 30 clean, 2 invalid, 1 hit the time limit; those 3 were repeated and are clean |
| Replace, balance, scrub, write load | 27 | no loss; rows 12 and 13 showed up |
| Plain replace, random writes during replace, writes before, at and behind the copy position | 24 | no loss |

- **Invalid** means that the replace was already finished when the test wanted
  to interrupt it. One of the two showed unreadable files: a disk came back with
  old content after the pool had been written without it. That needs a scrub.
- 1281 replaces ran under write load, without a wrong or failed read.
- Power cut during a replace: loss in 1 of 8 runs unpatched, 0 of 9 patched. Two
  of the 9 logged a kernel warning: an existing `WARN_ON` in
  `btrfs_dev_replace_finishing()` when the commit fails, here because the test
  cuts off all disks. It also exists unpatched.
- Two missing disks: all 12 orders, with and without checksums, no damage.
- Not covered: real disks, long run times, large pools, the write hole.

### Notes on row 5

The test triggers the bug on purpose: mount with `nodiscard`, start a replace,
delete a large preallocated file, remount read-only in the middle of a data chunk,
then unmount and mount again, or remount read-write. Deleting the now unused block
groups causes the transaction commit that the bug needs. After the resumed replace,
the data chunks of the old and the new disk are compared directly. Runs with
missing data on the new disk:

| Data profile | Base | Base + 0004 |
|---|---|---|
| raid0 | 4 of 4 | 0 of 4 |
| raid1 | 4 of 4 | 0 of 4 |
| raid1, `nodatasum` | 4 of 4 | 0 of 4 |
| raid5 | 4 of 4 | 0 of 4 |
| raid5, `nodatasum` | 4 of 4 | 0 of 4 |
| raid6 | 4 of 4 | 0 of 4 |
| raid6, `nodatasum` | 4 of 4 | 0 of 4 |

- The numbers show that the bug is real, not how often it happens in daily use.
  Without a commit after the interruption nothing is lost.
- The mail and the patch description show 3 of 3 for the two raid6 rows. One more run
  per row and kernel was made after the mail was sent, with the same result.
- 68 to 276 MiB were missing, and the replace finished with 0 errors.
- With checksums a scrub finds the gap. With `nodatasum` it prints "no errors
  found". On raid1 with `nodatasum` all files still looked fine in 3 of the 4 runs,
  until the good disk was removed: then 5 files had wrong content.
- In another test on raid5, 2 files were still lost with 0004 alone after a disk was
  removed. The same blocks were lost without an interruption, so this is not the gap
  but most likely the stale parity of row 2. It was gone with 0001 and 0003 added.
- Runs in which the pool was too small for the test are not counted. `single`,
  `dup`, raid10, raid1c3 and raid1c4 are not tested, the changed code is the same for
  all profiles.

### Notes on row 13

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
  files were read. Mounting it writable was not tested.

### Notes on row 15

- The test writes with `O_DIRECT` and without `fsync`. With `fsync`, unpatched
  raid1 failed at the first write and went read-only: the superblock could not
  be written to the two failing disks either. So this bug matters most if only
  parts of the old disks can't be written, or for programs without `fsync`.
  The case with only some bad sectors is not tested.
- With `single`, `raid0` or `dup`, a failed write to the old disk is now an error
  during a replace too, like without a replace. If it hits metadata, the pool goes
  read-only. So replacing a dying disk is harder with these profiles.
- One write in 1024 was still reported as successful on raid1 with the patch.
  This also happens without a replace and without our patches: 2 of 1024 writes
  when both mirrors fail. It seems to come from the fallback of direct writes to
  the page cache, the cause is not clear yet. With `fsync` the error was always
  reported (0 of 1536).

### Write hole prototype

[`experimental/write-hole-prototype.patch`](experimental/write-hole-prototype.patch)
goes on top of the other patches. The disk format does not change.

The test: power cut while small files are written, every mix of old and new disk
contents, then disks are missing. Cases in which old files were lost:

| Pool | Missing | Without prototype | With prototype |
|---|---|---|---|
| raid5, 3 disks, nearly full | 1 | 36 of 54 | 0 of 54 |
| raid5, 3 disks, after `fsync` | 1 | 12 of 54 | 0 of 54 |
| raid5, 4 disks, nearly full | 1 | 48 of 56 | 0 of 56 |
| raid5, 4 disks, after `fsync` | 1 | 12 of 56 | 0 of 56 |
| raid6, 4 disks, nearly full | 2 | 48 of 84 | 0 of 84 |
| raid6, 4 disks, after `fsync` | 2 | 24 of 84 | 0 of 84 |

**Databases and a virtual machine image.** Small transactions with `fsync` in
SQLite and PostgreSQL 18, one of three disks answers 20 ms later than the others,
then a power cut. The machine image is one 300 MiB file with ext4 inside, mounted
through a loop device (no real guest). SQLite runs in there, and the subvolume
gets a snapshot while it is running. After that
the pool is checked with all disks and without each single one: integrity check
of the database, all confirmed transactions, old rows, ext4 inside the image,
snapshots, other files. Power cuts after which something was damaged or lost:

| Test | Unpatched | Patches 0001–0010 | With prototype |
|---|---|---|---|
| SQLite | 3 of 18 | 4 of 18 | 0 of 18 |
| SQLite, `nodatacow` | 5 of 18 | 4 of 18 | 0 of 18 |
| PostgreSQL | 4 of 15 | 4 of 15 | 0 of 15 |
| PostgreSQL, `nodatacow` | 3 of 15 | 4 of 15 | 0 of 15 |
| Machine image | 2 of 9 | 0 of 9 | 0 of 9 |
| Machine image, `nodatacow` | 1 of 9 | 2 of 9 | 0 of 9 |
| **Total** | **18 of 84** | **18 of 84** | **0 of 84** |

- Damage only showed up with a missing disk, never with all disks present. The
  patches 0001 to 0010 do not fix the write hole. The first two columns use the
  same seeds, so many of the cases are the same.
- What was hit: corrupt tables and indexes, unreadable write-ahead logs, a
  snapshot, the machine image itself, unrelated files.
- Not every loss is visible. Three times PostgreSQL started without any error,
  but the last confirmed transaction was gone. In one machine image the integrity
  check of SQLite passed, but 9 confirmed transactions were missing and the
  balances no longer added up.
- The prototype wrote 2 to 29 % fewer SQLite and 2 to 3 % fewer PostgreSQL
  transactions, and not fewer in the machine image. Rough numbers, since one
  disk was slowed down on purpose.
- SQLite ran with a write-ahead log and with a rollback journal, 9 power cuts
  each. In the machine image only 19 to 30 transactions fit in before the power
  cut, and it mostly hit the moment when SQLite empties its write-ahead log.
- The kernel of the second column also contains the patch by Logan Finley from
  row 13. Databases of 32 and 51 MiB, virtual disks.

#### Write hole prototype on real disks

Three old hard disks of different sizes, passed through to a VM, data raid5 and metadata
raid1c3. 30 simulated power cuts per kernel, all of them valid:

| | Without prototype | With prototype |
|---|---|---|
| **Power cuts with damage** | **11 of 30** | **0 of 30** |
| SQLite database damaged, confirmed transactions lost | 6 | 0 |
| Old files lost, in 2 cases also new ones | 7 | 0 |

- Two power cuts hit both the database and files, so 6 and 7 add up to 11.
- Damage only showed up with a missing disk, never with all three disks present.
- **How it works:** the pool is filled with 6000 small files, a third of them is deleted
  again. Then small files and SQLite transactions are written and synced for 20 to 26
  seconds, one disk answers writes 40 ms later. The power cut: all three disks
  start to fail in the middle of the writes. After that everything is read and compared,
  with all disks and without each single one.
- The kernels took turns in blocks of ten rounds. The pool was created again for each
  block, and a scrub ran before each round, so old damage is not counted twice. All
  checks and scrubs ran with the same kernel without the prototype.
- The prototype writes less in the same time (see below). With the same rate of damage
  per new file, about 6 of its 30 rounds would still have been hit.
- Not covered: raid6, `nodatacow`, a nearly full pool, a real power cut with the write
  cache of the disks.

An earlier run with 6 power cuts per kernel and about 14 GB of mixed files (music, movies,
documents) in the pool: 1 of 6 with damage without the prototype (one new file), 0 of 6 with
it. After the last power cut all 13,068 mixed files were correct with both kernels. This run
says less, because part of the mixed files was on two disks only, and btrfs treats such raid5
chunks like raid1.

**The prototype is clearly slower on real disks.** Average of the same 30 rounds, all data
chunks are on all three disks:

| Average per round | Without prototype | With prototype | Difference |
|---|---|---|---|
| New files, written and synced | 273 | 146 | 46 % fewer |
| Confirmed SQLite transactions | 46 | 33 | 29 % fewer |
| Scrub before each round (with unmount) | 41 s | 135 s | 3.2 times as long |

- The scrub ran with the same kernel without the prototype on both pools. So the
  difference comes from the pool that the prototype wrote, not from the scrub code.
- The cause is explained below. It was measured in a VM, not on these disks.

**Why it is slower.** The same amount of data written in a VM with three virtual disks
(6000 small files and a database for the fill, then 45 SQLite transactions with
`fsync` and 250 files, synced again and again). The last column is the prototype together with
[idea 1](docs/speed-up-ideas.md#1-small-writes-read-only-what-the-new-parity-needs)
(read only what the new parity needs), which is still being tested. Sum over all
disks, average of 3 runs. During the transactions one disk answered writes 40 ms later:

| | Without prototype | With prototype | Prototype and idea 1 |
|---|---|---|---|
| Full stripes in use after the fill | 1,470 | 4,258 | 4,258 |
| Fill: read | 220 MiB, 3,525 requests | 1,125 MiB, 18,006 requests | 599 MiB, 12,003 requests |
| Fill: written | 322 MiB, 5,934 requests | 387 MiB, 13,236 requests | 386 MiB, 13,254 requests |
| Transactions and files: read | 13 MiB, 213 requests | 155 MiB, 2,484 requests | 95 MiB, 1,656 requests |
| Transactions and files: written | 97 MiB, 5,032 requests | 104 MiB, 6,549 requests | 104 MiB, 6,670 requests |
| Scrub after the fill: read | 469 MiB, 6,602 requests | 950 MiB, 17,207 requests | 950 MiB, 17,208 requests |

Time with the virtual disks limited to 120 requests and 100 MB per second each, two
runs, no extra delay. The two rows with transactions started from a smaller fill. This
does not model head movements:

| | Without prototype | With prototype | Prototype and idea 1 |
|---|---|---|---|
| Fill | 30 / 37 s | 92 / 91 s | 77 / 74 s |
| 45 transactions | 2.4 / 2.3 s | 10.4 / 10.2 s | 8.7 / 8.6 s |
| 45 transactions and 250 files | 7.6 / 8.2 s | 18.7 / 18.4 s | 16.4 / 16.3 s |
| Scrub after the fill | 19 / 19 s | 70 / 70 s | 80 / 70 s |

- **Writing:** every small piece of data gets its own full stripe. Before btrfs writes
  into it, it reads the whole stripe with its parity, although nothing in there is
  needed. Without the prototype, small pieces share a stripe and most of these reads
  are saved. The prototype also needs more separate writes.
- **Scrub:** the same data is spread over 2.9 times as many full stripes. Scrub works
  through them one after the other. This fits the 3.2 times on the real disks.
- **Idea 1 helps, but only a little.** It saves a third of the read requests. It does
  not change the number of stripes, so the scrub stays as slow as before.
- Not reading at all and writing zeros into the rest of the stripe would save more
  reads, but a bug there could overwrite good data. By our calculation it would not
  close the gap either. Only letting small pieces share a stripe safely would do that,
  and it would help the scrub too (see [next steps](#next-steps)). Neither is built.

**Balance gives the lost space back** inside of the data chunks. It packs the copied extents one behind the
other into shared full stripes. Nothing refers to the copies before all of them
are written, and after that nothing is added to their stripes. In a test with
files of different sizes the blocked space went from 68 MiB to 0.1 MiB; without
packing it stayed at 68 MiB. The chunks themselves are not packed tightly:
in this test their total size grew from 300 to 480 MiB, for 34 MiB of data.

To check this rule, the power was cut at the moment when balance starts to pack
the next block group. A kernel that breaks the rule on purpose shows that the
test finds such errors:

| Pool | Rule broken on purpose | Prototype |
|---|---|---|
| raid5, 3 disks | 11 of 48 | 0 of 48 |
| raid5, 4 disks | 6 of 30 | 0 of 60 |

What it can not do yet:

- **Small files need a lot of space until the next balance**, at least one full
  stripe each (128K with 3 disks, 192K with 4). About 66 MiB of small files
  blocked another 184 MiB with 3 disks. Data can use up all unallocated space
  long before the pool is full, and then metadata may run out of space.
- **On a full pool the old way comes back.** If no free full stripe is left, new
  data shares one again, with a warning in the kernel log. In the test with the
  nearly full pool 1.1 to 3.1 MB per run were written this way. The warnings in
  the log fall into the phase where the pool was filled, but the counter was
  only read at the end.
- `nodatacow` and `fallocate` no longer write in place, and direct writes go
  through the page cache.
- In 2 of 93 load test runs a replace could not start ("no space"), probably
  because small files had used up the pool. 7 more runs did not finish: 2 hit
  the crash of row 14, 5 ran out of time. No files were lost. Repeated with
  patch 0009 and more time, all of them passed.
- Suspected from reading the code, not tested: a direct write that is already running
  when a balance starts to convert the data to raid5/6 could still open the write hole,
  because the check for raid5/6 is done only once before the write.
- Not tested: long run times. On the real disks the pool was created again after ten
  power cuts at the latest.

More links, fixed problems and the write hole proposals:
[docs/background.md](docs/background.md)

### Comparison with the patch by Torstein Eide

On 21 December 2026 Torstein Eide sent [a patch for row 2](https://lore.kernel.org/linux-btrfs/20261221-btrfs-raid56-replace-parity-v1-1-9563bb1bf000@gmail.com/).
It copies the free sectors of a full stripe, like 0003, and is much smaller.
We ported it to `fbedd949320` (the last hunk by hand) and ran the same VM tests
with seven kernels built from one tree with one configuration.
[`on-top-of-torstein/0001`](patches/on-top-of-torstein/0001-btrfs-raid56-keep-the-replace-target-in-sync-with-P-.patch)
adds some of the other parts of 0003 on top of his patch.

Runs with loss (stale parity: replaces with loss). After each run, each disk (raid6: also each pair) was removed in turn to check for loss.

| Scenario | Base | Torstein | Torstein + add-on | 0003 alone |
|---|---|---|---|---|
| Stale parity, raid5 + raid6 | 16 of 128 | 0 of 128 | 0 of 128 | 0 of 128 |
| Writes during replace at the copy point, raid5 + raid6 | 8 of 8 | 0 of 8 | 0 of 4 (raid5) | 0 of 8 |
| Writes behind the copy point, raid5 | 4 of 4 | 4 of 4 | 0 of 4 | 0 of 4 |
| Writes at the end of a full stripe, raid5 | 4 of 4 | 4 of 4 | 0 of 4 | 0 of 4 |
| Random writes during replace, raid5 (raid5 metadata) | 3 of 3 | 2 of 3 | 0 of 3 | 0 of 3 |
| Random writes during replace, raid6 (raid6 metadata) | 3 of 3 | 0 of 3 | – | 0 of 3 |
| Many replaces in a row under load, raid5 | 6 of 6 | 2 of 6 | 0 of 6 | 0 of 6 |
| Many replaces in a row under load, raid6 | 0 of 3 | 0 of 3 | – | 0 of 3 |

- The raid6 variants of "behind" and "end of a full stripe" showed no loss on any of the five kernels tested, so these tests do not detect the problem there.
- Cause of the remaining losses with his patch: a small write (RMW) into a full stripe that was empty when it was copied sends only its new sectors to the new disk. Parity is computed from the old disk's content of the other sectors.
- Suspected from the code, not confirmed: his patch copies sectors that are free in the committed state, so it could overwrite blocks that the running transaction has just allocated. A test kernel compared about 380,000 copied free sectors with the old disk right before writing them, also with an artificial delay, and none had changed. The add-on commits before copying a RAID56 block group anyway.
- Interrupted replace and power cuts: the results depend on 0004 and on the write hole, not on the parity patch.
- The add-on is a reduced version of 0003. A larger one, which also checks the stripe cache for replaced disks and drops the cache after each block group, gave the same results in the same 37 runs.
- In the 10-patch series with his patch instead of 0003, 2 of 10 runs with many replaces and small files under load had losses, the unpatched base 3 of 10, his patch alone and 0003 none. Also 1 of 3 runs "many replaces in a row under load, raid6" had losses in that series, none on the other kernels. Cause not checked yet.

## Under investigation

Errors we ran into while testing. They happen on the unpatched base, but the cause
is not proven, there is no fix yet and they are not reported to the mailing list as bugs of their own yet.
If you know one of them or have an idea, please open an issue.

| Row | What happens | Runs that hang on the base | Next step |
|---|---|---|---|
| [17](#notes-on-row-17) | A replace of a missing disk hangs at the end while files are read and written | 6 of 8 (raid5), 1 more with raid6 | Let it hang again with a longer time limit and check if rebuilds wait in the queue |
| [18](#notes-on-row-18) | Writing with two missing disks hangs, raid6 metadata | 3 of 5 | The same, and compare with raid1c3 metadata |

For each of them the kernel printed in one run where it was stuck: all workers of the
`btrfs-rmw` queue were blocked. All runs were done in a VM with 2 CPUs, where only 4 of
these workers run at a time. More CPUs were not tested.

### Notes on row 17

- **Test:** files are written and read back all the time, the new disk is slowed down
  to 20 ms per write.
- **Seen:** in one run on the base the kernel printed where it was stuck. The replace
  waits until all running I/O is done. Four `btrfs-rmw` workers want to write back
  rebuilt blocks and wait for the end of the replace.
- **Not proven for the other runs:** they were stopped after 150 to 200 seconds, too
  early for such a message. On the base they stopped at the same point, right after
  the "finished" line. With 0003 this line is missing, which fits, as 0003 already
  waits before it. The same cause is assumed, but row 18 is possible too.
- **From the code:** with 2 CPUs this work queue runs only 4 workers at a time, so
  all of them were blocked.
- **Suspected:** more rebuilds are waiting in the queue. They are counted as running
  I/O but never get a worker, so both sides wait forever. Not measured.
- With raid6 metadata and two missing disks, one run on the base hung at the same
  point. One run with the three patches also stood still, it was stopped after 120
  seconds.
- Two more runs on the base were stopped by hand and are not counted.
  The one run with raid1c3 metadata did not hang, that is too little to rule it out.
- Probably not the missing barrier of row 10, as all four workers are blocked. Not
  tested with that patch. It can not explain the hangs on raid1 that Zygo Blaxell
  also mentions, so there may be more than one bug.

Shortened call traces from the run on the base where the kernel reported it
(7.4-rc7, the base commit without patches):

```
btrfs (the replace, holds chunk_mutex)      btrfs-rmw recover_rbio_work (4 of 4 workers)
  btrfs_rm_dev_replace_blocked                btrfs_bio_counter_inc_blocked
  btrfs_dev_replace_finishing                 btrfs_repair_bbio_failure
  btrfs_dev_replace_by_ioctl                  btrfs_check_read_bio
  btrfs_ioctl                                 btrfs_raid56_end_io
                                              rbio_orig_end_io
```

New reads wait in `btrfs_bio_counter_inc_blocked` too.

### Notes on row 18

- **Seen:** in one run on the base the kernel printed where it was stuck. All four
  `btrfs-rmw` workers want to write a part of a full stripe, look up the checksums for
  it and wait for a metadata block.
- **From the code:** if this metadata block is on a missing disk, it has to be rebuilt,
  and that uses the same work queue. With 2 CPUs it runs only 4 workers at a time.
- **Suspected:** the rebuild never gets a worker, so all of them wait forever. Not
  measured.
- **Not proven for the other three runs:** they stopped at the same step of the test,
  while files were written, but were ended too early for such a message.
- All runs are from the test for row 13. As far as we know the patches change nothing
  here. 3 of 5 runs on the base and 1 of 5 with 0001, 0003 and 0004 are too few to say
  that the patches help.
- raid1c3 metadata does not need this rebuild. raid5 metadata was not tested for this.

Shortened call trace, the same for all 4 `btrfs-rmw` workers (`rmw_rbio_work`):

```
bit_wait_io
read_extent_buffer_pages
btrfs_search_slot
btrfs_lookup_csums_bitmap
rmw_rbio
```

## Speed-ups

Not a bug fix: the data was read correctly before, only slowly.

**Reading with a missing disk (raid5, raid6).** If a disk is missing, btrfs still
maps reads of its data to that disk. Such a read fails at once inside btrfs, and
the range is then rebuilt block by block. Each of these rebuilds reads the full
stripe from the remaining disks again: up to 16 times for 64K of data.
[The patch](patches/speed-ups/0001-btrfs-raid56-rebuild-reads-from-a-missing-device-in-.patch)
notices the missing disk before the read and rebuilds the range in one go.
It applies to `fbedd949320`, alone or on top of 0010.
[Sent to linux-btrfs](https://lore.kernel.org/linux-btrfs/20261222102239.289467-1-caberliner@gmail.com/) on 22 December 2026, no answer yet.

The mirrored profiles (raid1, raid1c3, raid1c4, raid10) already check before a
read whether the disk is there, raid5 and raid6 did not. They still have to read
more than a mirror, because the data is computed from the other disks. Only the
repeated reads of the same stripe go away.

Average over each missing disk in turn, 400 MiB in large files and 52 MiB in
2000 small files:

| Pool | Files | Read from the disks | Less to read | Time |
|---|---|---|---|---|
| raid5, 3 disks | large | 4534 → 534 MiB | 88 % | 3.0 → 0.9 s |
| raid5, 3 disks | small | 579 → 146 MiB | 75 % | 0.69 → 0.38 s |
| raid6, 4 disks | large | 5100 → 600 MiB | 88 % | 2.8 → 1.2 s |
| raid6, 4 disks | small | 652 → 165 MiB | 75 % | 0.65 → 0.47 s |

- Only while a disk is missing. With all disks present nothing changes. A disk that
  is present but returns errors is still repaired block by block.
- One run per kernel (the unpatched raid5 twice, same result), VM with virtual
  disks in RAM. So the time says little about real disks, the amount of data read
  is the better number.
- The patched raid6 run shared the computer with other tests, its times vary a lot
  (1.0 to 1.5 s for the large files).
- No wrong or unreadable file in the read tests. Repeated with a memory checker (KASAN)
  and large folios, one run each, no message: raid5 with 3 and 4 disks and one missing,
  raid6 with 4 and 5 disks and one missing or any two missing, also with `nodatasum`
  (raid5 with 3 disks, raid6 with 4 and two missing) and while a missing disk is
  replaced. With one disk missing and a second one damaged (raid6, 4 disks) all files
  were fine too, but it was not checked if large folios were hit.
- raid5 with 2 and raid6 with 3 disks do not use the changed code.
- No loss in the scrub and balance tests with and without the patch, one run each. The
  full balance of raid6 stopped with "no space" on both (row 12).
- **Replacing a missing disk is not safer with the patch.** If one more disk fails
  after the replace, files can be lost or the pool can not be mounted, with and
  without the patch. Finished runs with loss (raid5 and raid6 metadata):

  | Pool | Base | With the patch |
  |---|---|---|
  | raid5, 3 disks, one missing | 2 of 2 | 6 of 6 |
  | raid6, 4 disks, two missing, one replaced | 2 of 2 | 3 of 3 |

  On raid5 this is most likely the stale parity of row 2: with 0001, 0003 and 0004
  0 of 4 finished runs had a loss (3 more did not finish). On raid6 there was still
  loss with these three, most likely because the replace leaves `single` chunks
  behind (row 13).
- A separate problem: 7 more runs of this test on the base (6 raid5, 1 raid6) hung
  at the end of the replace and are not counted. With
  the patch all runs finished, but from the code it most likely does not fix the cause
  (rows 17 and 18).
- Mailing list: no report of this cause and no patch for it found in the archive
  (171,460 mails, up to 22 December 2026). Rebuilds do not use cached data since
  [a fix by Qu Wenruo, 2022](https://lore.kernel.org/linux-btrfs/5c6e45e599134cf203b76956d314b28835211990.1654751908.git.wqu@suse.com),
  which is needed for correct data. The patch leaves that as it is. A
  [slow replace of a missing raid5 disk, 2016](https://lore.kernel.org/linux-btrfs/1468495129.19617.127.camel@seblu.net)
  is a different code path.

**On real disks.** Three old hard disks of different sizes (the smallest has 4 GB), passed
through to a VM. After six simulated power cuts one disk was left out, then 13,068 mixed
files (about 14 GB) were read and compared with their checksums:

| Missing disk | Before | With the patch | Less time |
|---|---|---|---|
| disk A | 1 h 49 min | 17 min | 84 % |
| disk B | 1 h 56 min | 23 min | 80 % |

- All files were correct in all four runs.
- One run each, and not a clean comparison: "before" is the kernel with the write hole
  prototype, "with the patch" is the base kernel plus this patch, and the pool was
  created and filled again in between. Even with the patch the times differ: without
  the 4 GB disk the first pool took 9 minutes and the second 14.
- The "before" run without disk B is a repeat, the first try hit a 90 minute limit.
- At most about 6 GB of the data can profit. Then the small disk was full. The rest is
  on two disks only, and btrfs treats such raid5 chunks like raid1.
- Amount of data read without disk A: 17.4 GB with the patch. Before, only the last 35
  minutes were counted, and that alone was 19.1 GB.

### Ideas

**The numbered ideas are only read from the code or calculated. The first
measurements are running, there are no results in this table yet.** Idea 1 together with
the write hole prototype is measured [above](#write-hole-prototype).
Only the first row, without a number, is a finished patch, its numbers are measured (see above). "Risk"
means the risk for the data if the change has a bug. "Planned" means that we want to
look at it and measure first, not that there will be a patch. "Testing" means
that a first version of a patch exists, for some only to measure if it helps. The numbers link to the
[details](docs/speed-up-ideas.md) with the code, the objections and the mailing list.

| # | Idea | When it helps | Expected gain | Risk for the data | Status |
|---|---|---|---|---|---|
| – | Reading with a missing disk: rebuild the range in one go | only with a missing disk | 75 to 88 % less to read (measured in a VM) | low, only reads | [patch sent](https://lore.kernel.org/linux-btrfs/20261222102239.289467-1-caberliner@gmail.com/) |
| [1](docs/speed-up-ideas.md#1-small-writes-read-only-what-the-new-parity-needs) | Small writes: read only what the new parity needs | normal use | one to two thirds less to read per small write (calculated) | medium, write path | testing |
| [2](docs/speed-up-ideas.md#2-repair-read-only-the-rows-that-are-needed) | Repair: read only the rows that are needed | only with errors or a missing disk | up to about 23 times less to read (calculated) | low to medium | testing |
| [3](docs/speed-up-ideas.md#3-more-raid56-work-at-the-same-time) | More raid5/6 work at the same time | normal use, many small writes | time, not amount (guess) | low | testing |
| [4](docs/speed-up-ideas.md#4-scrub-one-disk-after-the-other) | Scrub one disk after the other | scrub | fewer head movements, same amount (guess) | none | planned |
| [5](docs/speed-up-ideas.md#5-repair-neighbouring-blocks-together) | Repair neighbouring blocks together | only with errors | fewer single reads | medium | testing |
| [6](docs/speed-up-ideas.md#6-scrub-several-parity-rows-at-once) | Scrub several parity rows at once | scrub, replace | less waiting and fewer head movements (guess) | medium | testing |
| [7](docs/speed-up-ideas.md#7-scrub-the-whole-filesystem-read-each-block-once) | Scrub the whole filesystem, read each block once | scrub | 40 % less to read (calculated) | medium to high | planned (measure only) |
| [8](docs/speed-up-ideas.md#8-collect-compressed-writes) | Collect compressed writes | normal use with compression | parity written less often (guess, maybe small) | low | testing |
| [9](docs/speed-up-ideas.md#9-small-writes-read-only-the-rows-that-change) | Small writes: read only the rows that change | normal use, very small writes | much less to read, but no caching (calculated) | medium | testing |
| [10](docs/speed-up-ideas.md#10-adjustable-stripe-cache) | Adjustable stripe cache | normal use | depends on the load (guess) | low | testing |
| [11](docs/speed-up-ideas.md#11-read-metadata-from-all-mirrors-in-turn) | Read metadata from all mirrors in turn | normal use | probably small (guess) | low | planned |
| [12](docs/speed-up-ideas.md#12-hold-back-partial-stripes-for-a-moment) | Hold back partial stripes for a moment | normal use | unclear | low to medium | testing |
| [13](docs/speed-up-ideas.md#13-calculate-the-parity-from-old-and-new-data) | Calculate the parity from old and new data | normal use, raid5 with 5 or more disks | none with 3 disks, compared with 1 | high | **rejected by us: too risky** |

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
copied because the replace starts over.

Patches that only make btrfs faster are in `patches/speed-ups/`, see [Speed-ups](#speed-ups).

## Tests

- `tests/replace-stale.sh`: stale parity after replace (row 2)
- `tests/replace-two-missing.sh`: two missing disks (rows 3 and 4)
- `tests/replace-read-errors.sh`: read errors on two disks during a replace (row 14)
- `tests/replace-write-errors.sh`: write errors on two disks during a replace (row 15, raid5)

They need root and create their own loop devices. Run them in a VM. All other
numbers come from a VM test runner that is not in this repository yet.

## Next steps

1. Write hole: let new files share a full stripe safely, so that small files
   need less space even without a balance, and keep space for metadata. VM only.
2. Repeat everything on three real spare disks with mixed data (music, movies,
   many small files, databases, a virtual machine image): cause the errors
   above, compare all checksums, check the databases. Done for the write hole (row 1).

Plan and rules for contributors and coding agents: [AGENTS.md](AGENTS.md)

## License

GPL-2.0-only, like the Linux kernel.
