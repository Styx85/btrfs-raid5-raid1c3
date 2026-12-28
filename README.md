# btrfs: raid5 data + raid1c3 metadata

**Goal:** a btrfs pool with data in `raid5` and metadata in `raid1c3` that
survives a power cut, a dead disk and a disk replacement without losing files.

This is what I would like to run on my home server. btrfs itself calls RAID5/6
[unstable](https://btrfs.readthedocs.io/en/latest/Status.html), and the goal is
**not reached yet**: there is only a first prototype against the write hole.

> **Experimental.** Tested mostly in virtual machines with virtual disks. On real spare
> disks there are results for the write hole prototype, the speed-up patches and [disk replacement](#disk-replacement-on-real-disks).
> Do not use these patches on data you care about. Most of them are not
> reviewed by the btrfs developers. The code and the tests were written with the help of an AI
> assistant (Claude).

## Status on 28 December 2026

**Posting patches to the mailing list is paused until at least mid-January 2027.** The btrfs developers
plan new formats for RAID5/6 (RAID stripe tree, variable stripe length) and do not want to rework the current one.
Patches that are only for RAID5/6 will most likely stay in this repository.

| Part of the goal | State |
|---|---|
| **Power cut** (row 1) | [new version](docs/write-hole.md#state-on-28-december-2026) with 12 patches, no loss in the tests so far, but the last version is an [untested draft](experimental/write-hole-next/README.md). On hold, will not be sent to the list |
| **Disk replacement** (row 2) | open. A series by Torstein Eide fixes it in our tests, but the RAID5/6 parts of it are on hold |
| **Errors during a replace** (rows 8, 9, 14 to 16) | row 8: new series of 7 patches, tested, not sent. The others are being reworked |
| **Scrub** (rows 20 to 23, 26) | first series (3 patches) accepted for btrfs for-next, of the second one patch 1 of 2 is reviewed, row 26 is on hold |
| **"No space" on a replace** (rows 4 and 27) | row 4: patch sent. Row 27: patch works on real disks, but needs the fix for a hang (row 17) too |
| **Conversion from raid1** (row 24) | patches tested, not sent yet |
| **Reading with a missing disk** (row 19) | done, accepted for btrfs for-next |
| **Mount with `clear_cache`** (rows 25, 28, 29) | two patches sent, one ready |

**Not only RAID5/6:** rows 3 to 6, 8 to 11, 13, 15, 17, 22, 24, 25 and 27 to 30 can also hit other profiles like raid1.

## Problems, ideas and results

- **Base:** btrfs for-next at `fbedd949320` (20 December 2026)
- **VM result:** unpatched → with all patches of this repository
- ~~**Crossed out**~~ means fixed: the patch is accepted and in btrfs for-next. It is not in every released kernel yet
- **Affected profiles:** in brackets means taken from the source code, not tested here. **all** means that the
  bug does not depend on the profile. It was usually tested with some of them only
- **Mailing list:** what others have proposed or reported. Searched in a copy of
  the complete linux-btrfs archive (171,375 mails, up to 21 December 2026). "none
  found" means that we found nothing, not that there is nothing
- "reported" means: taken from the source, not reproduced here
- **More open problems from the mailing list** that can hit such a pool, mostly not tested here yet: [separate page](docs/open-issues-from-the-list.md).
  Most important: never mount with `clear_cache` if the pool uses `space_cache=v2`
- **Rows 20 to 30** are newer. They were tested on for-next from 24 to 28 December 2026, rows 20 to 25, 28 and 29 up to `754436863abe`, row 26 on `bd31419c44f2`, row 27 on `9d98a7d1e527`

| # | Error | Affected profiles | State upstream | Mailing list | Idea | Our patch | VM result | Real disks |
|---|---|---|---|---|---|---|---|---|
| 1 | **[Write hole](docs/write-hole.md):** power cut during a small write, then a disk dies. Old, unrelated files are lost. [Issue 9](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/9) | raid5, raid6 | open, [documented](https://btrfs.readthedocs.io/en/latest/btrfs-man5.html#raid56-status-and-recommended-practices) | [several proposals](docs/background.md#proposals-to-close-the-write-hole) | Never put new data next to committed data in the same full stripe. Not a new idea: [Zygo Blaxell, 2016](https://lore.kernel.org/linux-btrfs/20160624163929.GE14667@hungrycats.org). | [prototype](experimental/write-hole-prototype.patch), [status and limits](docs/write-hole.md) | raid5: 108 of 220 cases with loss → 0 of 220; raid6 with two missing disks: 72 of 168 → 0 of 168 | raid5, 3 old disks: 11 of 30 power cuts with damage → 0 of 30, [details](docs/write-hole.md#tests-on-real-disks) |
| 2 | **Stale parity after replace:** free blocks are not copied, but parity still covers them. If another disk dies later, files are lost. [Issue 10](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/10) | raid5, raid6 | open | [our report](https://ratatoskr.run/linux-btrfs/2026/12/18202954); maybe the same: [Yauhen Kharuzhy 2016](https://lore.kernel.org/linux-btrfs/20160502184305.GL21960@jeknote.loshitsa1.net), errors on the second replace, cause never found. [Patch by Torstein Eide](https://lore.kernel.org/linux-btrfs/20261221-btrfs-raid56-replace-parity-v1-1-9563bb1bf000@gmail.com/) for our report, 21 December 2026: fixes the stale parity test of this row, but not all writes during a replace. Qu Wenruo pointed to several critical bugs in it. [Version 2](https://lore.kernel.org/linux-btrfs/20261223-btrfs-raid56-replace-parity-v2-0-d994f401eff9@gmail.com/), 23 December 2026, contains our add-on as patches 1 to 3. [We found a problem in patch 1](https://lore.kernel.org/linux-btrfs/20261223144353.1074011-1-caberliner@gmail.com/), which is ours: with `replace -r` it can overwrite good data on the new disk. [Version 3](https://lore.kernel.org/linux-btrfs/20261224-btrfs-raid56-replace-parity-v3-0-0eb557702f85@gmail.com/), 24 December 2026. Version 1 is [compared here](#comparison-with-the-patch-by-torstein-eide) | Copy everything that parity covers, not only used blocks. | [0003](patches/0003-btrfs-raid56-keep-parity-consistent-during-device-re.patch) | 16 of 112 replaces with loss → 0 of 112 | [4 of 4 successful replaces with loss → 0 of 8](#disk-replacement-on-real-disks) |
| ~~3~~ | ~~**[Two missing disks mixed up](docs/two-missing-disks.md)** during replace. raid6: wrong data on the new disk. raid1c3 and raid1c4: no damage, but a crash with `CONFIG_BTRFS_ASSERT`.~~ | ~~raid6: wrong data. raid1c3, raid1c4: crash only~~ | **patch accepted**, in [for-next](https://github.com/btrfs/linux/commit/67ba1c63e68b43b5644fa5cd1050c645952dbc9f) since 23 December 2026, [reviewed by Qu Wenruo](https://lore.kernel.org/linux-btrfs/3cfb8e06-d340-4c75-8c78-699997228553@gmx.com/) | [our patch, version 2](https://lore.kernel.org/linux-btrfs/20261223090100.365002-1-caberliner@gmail.com/) and [test case for fstests, version 2](https://lore.kernel.org/fstests/20261223110000.365003-1-caberliner@gmail.com/), 23 December 2026; no earlier report found | Compare the device, not its empty block device pointer. | [0001](patches/0001-btrfs-scrub-do-not-mix-up-missing-devices-during-rep.patch) | without checksums 3 of 12 orders with damaged files, with `CONFIG_BTRFS_ASSERT` 6 of 12 crash → 0 of 12 | – |
| 4 | **"No space" on the second replace** after a missing disk was replaced. If the pool was full while the disk was missing, new files fail too, until the next mount or another event that clears the state. [Issue 11](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/11) | raid1, raid1c3 (all others with redundancy) | patch posted, version 2 with the changes [requested by Qu Wenruo](https://lore.kernel.org/linux-btrfs/1ba1e8a9-5d1e-4786-a5ee-422723c16bc1@gmx.com/), no reply to it yet | [our patch, version 2](https://lore.kernel.org/linux-btrfs/20261227111806.527788-1-caberliner@gmail.com/) and [test case for fstests, version 2](https://lore.kernel.org/fstests/20261227111808.527814-1-caberliner@gmail.com/), 27 December 2026; no earlier report found in the whole archive (the code was posted in February 2026) | Recalculate the available space after replacing a missing disk. | [on-for-next/0007](patches/on-for-next/0007-btrfs-update-available-space-after-replacing-a-missi.patch). [0002](patches/0002-btrfs-update-per-profile-available-space-after-devic.patch) is the older version, without the fix for the full pool | older version: 3 of 12 orders failed → 0 of 12. New version: second replace 3 of 3 runs failed → 0 of 3, writing to the full pool 3 of 3 → 0 of 3 | – |
| 5 | **[Interrupted replace skips data](docs/interrupted-replace.md):** after an unmount or a remount to read-only in the middle, the resumed replace can leave a gap and still reports success. Does not depend on the profile, raid1 is affected too. Only happens if a transaction is committed after the interruption. [Issue 12](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/12) | **all** | open again: fixed in 2013, came back in 2016; patch posted, version 2 [reviewed by Qu Wenruo](https://lore.kernel.org/linux-btrfs/fc700a8b-5d0a-4f27-bbb1-46f7115045ac@gmx.com/) on 23 December 2026, not merged yet | [our patch, version 2](https://lore.kernel.org/linux-btrfs/20261223080100.362002-1-caberliner@gmail.com/) and [test case for fstests, version 2](https://lore.kernel.org/fstests/20261227074421.246094-1-caberliner@gmail.com/), 23 and 27 December 2026. [Second cause](docs/interrupted-replace.md#second-cause-a-running-scrub), a running scrub: [our patch](https://lore.kernel.org/linux-btrfs/20261223200758.1494579-1-caberliner@gmail.com/) and [test case, version 2](https://lore.kernel.org/fstests/20261227074423.246121-1-caberliner@gmail.com/), 23 and 27 December 2026. [Fix by Ilya Dryomov 2013](https://lore.kernel.org/linux-btrfs/1381142577-7957-1-git-send-email-idryomov@gmail.com), undone by [another fix 2016](https://lore.kernel.org/linux-btrfs/1463719510-3014-1-git-send-email-fdmanana@kernel.org); no report of that found | Only move the cursor after a completely copied chunk, and never for a scrub. | [0004](patches/0004-btrfs-dev-replace-only-advance-the-cursor-after-a-co.patch) and [0012](patches/0012-btrfs-scrub-only-update-the-replace-cursor-for-a-rep.patch) | triggered on purpose, 0004 alone: 28 of 28 runs with missing data → 0 of 28, [details](docs/interrupted-replace.md#tests-in-the-vm) | – |
| 6 | **[Not mountable after `replace cancel`](docs/replace-cancel.md)** and an unmount. [Issue 13](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/13) | **all** | open, patch posted | [patch by Qu Wenruo](https://lore.kernel.org/linux-btrfs/2aea43e5ab371e941bc4c489536a44399f73885a.1797832239.git.wqu@suse.com), 21 December 2026, same bug, more complete fix (also safe against a crash); [same message, other cause](https://ratatoskr.run/linux-btrfs/2026/03/7628257/t) | Write the canceled state to disk at once. | [0005](patches/0005-btrfs-dev-replace-write-back-the-canceled-state.patch), will probably be dropped for the series by Qu Wenruo | cancel, unmount, mount: 24 of 24 not mountable → 0 of 24, with their series and with 0005. Power cut during the cancel: only their series is safe | running |
| 7 | **False I/O error on good data:** checksums are zeroed before they are deleted, a small write can read them in between. [Issue 14](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/14) | raid5, raid6 | open | none found in the whole archive | Do not zero them, just delete them. | [0006](patches/0006-btrfs-do-not-zero-csums-before-they-are-deleted.patch) | not seen in 13 unpatched runs (a 14th ran out of space in the VM); with an early version of 0003 alone 4 of 14 → 0 of 13 | – |
| 8 | **Write errors on the new disk are ignored:** replace reports "finished, 0 write errs", both for copied data and for normal writes. [Issue 15](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/15) | **all** | open | probably hit by users: [2024](https://lore.kernel.org/linux-btrfs/98c97077-b801-46b0-9410-8cc57780a0c0@roosoft.ltd.uk) and [2026](https://lore.kernel.org/linux-btrfs/CAAYHqBbwwFUD5C7SyRYmrXKYtZfx=_=hQpXrSfk=oi5Dp=QUAA@mail.gmail.com), both without reported errors, but with more than 60 million write errors on the new disk, then not mountable; cause not named there | Count the errors and keep the old disk if there are any. | [0007](patches/0007-btrfs-dev-replace-fail-if-the-target-device-had-writ.patch) and [0011](patches/0011-btrfs-dev-replace-do-not-lose-write-errors-of-the-ta.patch) (draft). Newer: [series of 7 patches](patches/write-errors), needs [the series by Qu Wenruo](https://lore.kernel.org/linux-btrfs/cover.1797832239.git.wqu@suse.com/) and the two patches of row 5 | reports success, later loss → replace fails, old disk stays, no loss. 0007 alone loses the error count if the replace is interrupted: 36 of 36 runs reported success with an incomplete new disk. With 0011 on top: 60 of 60 canceled, the old disk stays, no loss (raid1 only). New series: 24 of 24 cases with write errors canceled, 12 of 12 without errors finished, data complete. fstests 407 to 409: fail in 3 of 3 runs → pass in 3 of 3 | – |
| 9 | **Paused replace, mounted degraded without the new disk:** files written meanwhile are missing on it later. [Issue 16](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/16) | **all** | open | no user report found; [Christian Brauner 2026](https://lore.kernel.org/linux-btrfs/20260616-work-btrfs-preexisting-fixes-v1-7-c4abe2f6d4f0@kernel.org) fixes a similar case with balance | Start the replace over in that case. | [0008](patches/0008-btrfs-dev-replace-start-over-if-the-target-device-wa.patch) | loss in the only run → 0 of 6 | – |
| 10 | **[Replace can hang at the end](docs/replace-hang-barrier.md)**, probably because a memory barrier is missing. [Issue 17](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/17) | **all** | hangs reported since 2020, barrier still missing in the base | hangs reported by Zygo Blaxell [2020](https://lore.kernel.org/linux-btrfs/20200627024256.GT10769@hungrycats.org) and [2021](https://lore.kernel.org/linux-btrfs/20211129214647.GH17148@hungrycats.org). Nikolay Borisov [suspected the barrier](https://lore.kernel.org/linux-btrfs/cfceba98-f925-8a95-5b09-caec932efc42@suse.com) and proposed a one-line change, with it [37 replaces ran without a hang](https://lore.kernel.org/linux-btrfs/YdDB0PSBKa2GMAPV@hungrycats.org). Same change as a patch by [Fan Ye 2026](https://lore.kernel.org/linux-btrfs/20260822-btrfs-dev-replace-bio-counter-barrier-v1-1-e718ae7d25e5@gmail.com) | Use the wake-up variant with a barrier. | none, see their patch | artificial test in the kernel, waiter not done after 200 ms: 251 times in 4.3 million rounds → 0 in 4.8 million with their patch | – |
| 11 | **[Use after free of the new disk](docs/replace-use-after-free.md)** when a suspended replace is canceled, or when a replace fails to start. [Issue 18](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/18) | **all** | reported, reproduced on the base | [series by Christian Brauner](https://lore.kernel.org/linux-btrfs/20260616-work-btrfs-preexisting-fixes-v1-0-c4abe2f6d4f0@kernel.org), June 2026, no reply found; similar bug fixed by [Qu Wenruo 2017](https://lore.kernel.org/linux-btrfs/20170330063251.16872-5-quwenruo@cn.fujitsu.com) | Wait for running writes before freeing the disk. | none, see their series | with a memory checker (KASAN) and slowed down disks. Base: cancel 2 of 2. On top of 0001 to 0008: cancel 2 of 2, failed start (forced error) 1 of 1 → with patches 3 to 5 of their series (adapted) 0 of 2 and 0 of 5 | – |
| 12 | **Full balance of a raid6 pool under load** stops with "no space" while it moves the raid1c3 metadata. No data lost. [Issue 19](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/19) | raid6 data with raid1c3 metadata | open | no report of the same case found; maybe related: [RFC by Qu Wenruo 2019](https://lore.kernel.org/linux-btrfs/20191121075455.31383-1-wqu@suse.com) | – | none | reproduced, unchanged | – |
| 13 | **[Metadata becomes `single`](docs/metadata-single.md)** with fewer than 3 disks left. It happens when new chunks are needed while a disk is missing, and also during the replace itself, which reports no error. raid6 metadata with two missing disks is affected too. If a disk with one of the only copies is lost later, the pool can't be mounted. [Issue 20](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/20) | raid1c3, raid1c4, raid6 metadata (raid1 with 2 disks) | known since 2015, still open | proposals by [Zhao Lei 2015](https://lore.kernel.org/linux-btrfs/235d36018fd877b09cfc9f3d4e2fd32ef5d43cde.1437126914.git.zhaolei@cn.fujitsu.com), [Anand Jain 2016](https://lore.kernel.org/linux-btrfs/1461812780-538-1-git-send-email-anand.jain@oracle.com/), Qu Wenruo 2019 ([August](https://lore.kernel.org/linux-btrfs/20190829071731.11521-1-wqu@suse.com), [November](https://lore.kernel.org/linux-btrfs/20191107062710.67964-1-wqu@suse.com)), all for raid1, and [Logan Finley 2026](https://lore.kernel.org/linux-btrfs/20260811230427.4059275-1-logan_finley@selinc.com), who also covers raid1c3 and raid1c4 (reviewed by Qu Wenruo, not merged). With it the new metadata has one copy less until the balance | Use at least 4 disks. After a replace run `btrfs balance start -f -dconvert=raid5,soft -mconvert=raid1c3,soft -sconvert=raid1c3,soft <mountpoint>`. | none, see the patch by Logan Finley | 3 disks: unmountable after losing a disk in 8 of 12 cases → 0 of 6 with their patch, or 0 of 6 after the balance. raid1c4 with 4 disks: 2 of 4 → 0 of 4 with their patch. raid1c3 with 4 disks: 0 of 8 even without it. **Their patch alone on the base:** no loss in 35 of 35 runs, [details](docs/metadata-single.md#the-patch-alone-on-the-unpatched-base) | – |
| 14 | **Rebuild from too many failed disks:** while a replace is running, raid5 accepts two disks with read errors at once. A small write then damages neighbouring data without checksums, or the kernel crashes with `CONFIG_BTRFS_ASSERT`. [Issue 21](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/21) | raid5 (raid6) | open | none found in the whole archive | Do not raise the limit of tolerated errors during a replace. | [0009](patches/0009-btrfs-do-not-tolerate-an-extra-failed-device-during-.patch) | 3 of 3 runs with damaged blocks → 0 of 3; the crash is gone too | – |
| 15 | **Lost writes reported as successful:** while a replace is running, failed writes to two old disks at once are accepted (raid5, raid1). The new data can then be on no disk at all, without an error. [Issue 22](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/22) | raid5, raid1 (all others with redundancy) | open | none found in the whole archive | Same patch as row 14. Errors of the new disk do not count, as the old one still has the data. | [0009](patches/0009-btrfs-do-not-tolerate-an-extra-failed-device-during-.patch) | direct writes to two failing disks. raid5: 43 of 128 lost without an error → 0; raid1: 128 of 128 → 1 of 1024, [not from the replace](#notes-on-row-15) | – |
| 16 | **Memory corruption with a missing new disk:** a replace was interrupted, then the pool is mounted degraded and the new disk can't be opened. Small writes write behind a buffer in the kernel (raid5 and raid6 with 4, 8, 12 … disks). [Issue 23](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/23) | raid5, raid6 | open | none found in the whole archive | The new disk has no entry in this buffer, so skip it. | [0010](patches/0010-btrfs-raid56-fix-out-of-bounds-write-with-a-missing-.patch) | raid5 with 4 disks, memory checker (KASAN): out-of-bounds write on the base (1 of 1) and on top of 0001 to 0008 (1 of 1) → none with the fix (1 run) | – |
| 17 | **Replace of a missing disk hangs at the end** while files are read and written. The pool is then blocked. [Issue 24](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/24) | raid5 (**all**) | open | not reported by us yet. Same symptom, maybe the same bug: Zygo Blaxell [2020](https://lore.kernel.org/linux-btrfs/20200627024256.GT10769@hungrycats.org), raid5 with a failed disk (see also row 10), and [2022](https://lore.kernel.org/linux-btrfs/Yt4tDieKURNGuysK@hungrycats.org), "often a hang at the end of a raid5 replace" | Torstein Eide will send [a patch from us](https://lore.kernel.org/linux-btrfs/20261227-btrfs-raid56-replace-parity-v4-0-223b14e5e1eb@gmail.com/) (patch 7 of his version 4) separately, as other profiles are affected too | not in this repository yet | raid5 with raid5 metadata, 3 disks, 2 CPUs: 6 of 8 runs hang on the base, 3 of 7 with 0001, 0003 and 0004 (not tested with all ten patches), [details](#notes-on-row-17) | – |
| 18 | **Writing with two missing disks hangs**, raid6 data with raid6 metadata. No replace needed. [Issue 25](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/25) | raid6 data with raid6 metadata | open | not reported by us yet, no report of it found (171,462 mails, up to 22 December 2026). The kernel already avoids a [related deadlock](https://lore.kernel.org/linux-btrfs/6620c738ea5f959085bfad0c0c843880f4c4e6e2.1668384746.git.wqu@suse.com) (Qu Wenruo 2022), but only if data and metadata share the same chunks | Do not use raid6 for metadata, but raid1c3. | none | 4 disks, 2 CPUs: 3 of 5 runs hang on the base, 1 of 5 with 0001, 0003 and 0004, [details](#notes-on-row-18) | – |
| ~~19~~ | ~~**Good blocks reported as unreadable:** with a missing disk, one bad block can make other blocks of the same 64K unreadable too, although enough data to rebuild them is there (raid5, raid6).~~ | ~~raid5, raid6~~ | **patch accepted**, in [for-next](https://github.com/btrfs/linux/commit/754436863abe) since 25 December 2026, [reviewed by Qu Wenruo](https://lore.kernel.org/linux-btrfs/f22d5c8d-612c-4c2d-84c1-98b635ee9451@suse.com/) | [Qu Wenruo suggested the same change](https://lore.kernel.org/linux-btrfs/1d82bd5d-0556-4600-bd24-7cc1cc60f771@gmx.com/) as a speed-up, 23 December 2026 | Rebuild only the rows that were asked for, [idea 2](docs/speed-up-ideas.md#2-repair-read-only-the-rows-that-are-needed). | [speed-ups/0002](patches/speed-ups/0002-btrfs-raid56-only-rebuild-the-vertical-stripes-co.patch), [sent](https://lore.kernel.org/linux-btrfs/20261223201201.1496716-1-caberliner@gmail.com/) on 23 December 2026 | raid5, one disk missing, bad blocks on purpose, direct reads: 1424 unreadable blocks → 173, which is the possible minimum in this test. Limit: files without checksums can then return wrong data from stale parity (row 2) instead of an error | – |
| ~~20~~ | ~~**Wrong parity after `replace -r`:** btrfs also calculates the content of healthy disks from the parity. If the parity is on the disk that `-r` should avoid and is wrong, the new parity can be wrong too. Files are then lost if another disk dies. Correction from 27 December: this can also hit data with checksums, if other blocks of the same full stripe are free. A read error on another disk can still lead to a wrong parity, see row 26.~~ | ~~raid5, raid6~~ | **patch accepted**, in [for-next](https://github.com/btrfs/linux/commit/8d515f556810) since 27 December 2026, [reviewed by Qu Wenruo](https://lore.kernel.org/linux-btrfs/5e5afe2d-edf9-439a-946e-3ed3b2726c3a@gmx.com/) | [our patch, version 2](https://lore.kernel.org/linux-btrfs/20261227072052.170154-1-caberliner@gmail.com/), 27 December 2026 | Only avoid the old disk itself. | [on-for-next/0001](patches/on-for-next/0001-btrfs-scrub-do-not-rebuild-healthy-data-stripes-for-.patch) | script in the patch, data with checksums: file unreadable after another disk failed in 3 of 3 runs → 0 of 3 | – |
| ~~21~~ | ~~**A read-only scrub writes parity**, even if the pool is mounted read-only (raid5, raid6).~~ | ~~raid5, raid6~~ | **patch accepted**, in [for-next](https://github.com/btrfs/linux/commit/bd31419c44f2) since 27 December 2026, [reviewed by Qu Wenruo](https://lore.kernel.org/linux-btrfs/5e5afe2d-edf9-439a-946e-3ed3b2726c3a@gmx.com/) | [our patch, version 2](https://lore.kernel.org/linux-btrfs/20261227072052.170154-1-caberliner@gmail.com/), 27 December 2026, not changed since version 1 | Compare only, do not write. | [on-for-next/0003](patches/on-for-next/0003-btrfs-scrub-do-not-write-P-Q-in-a-read-only-scrub.patch) | reproduced with the script in the patch, nothing is written with it | parity written in 5 of 5 read-only scrubs → 0 of 9 |
| ~~22~~ | ~~**`replace -r` ignores `-r` with the raid stripe tree** (raid1, raid10): data without checksums is copied from the old disk although it returns garbage.~~ | ~~raid1, raid10, only with the raid stripe tree~~ | **patch accepted**, in [for-next](https://github.com/btrfs/linux/commit/894736a1842b) since 27 December 2026, [reviewed by Qu Wenruo](https://lore.kernel.org/linux-btrfs/5e5afe2d-edf9-439a-946e-3ed3b2726c3a@gmx.com/) | [found by Umer Saleem](https://lore.kernel.org/linux-btrfs/53e2c2dedb3db2a8dd4f4e2d05cd5976@gmail.com/), [our patch](https://lore.kernel.org/linux-btrfs/20261227072052.170154-1-caberliner@gmail.com/), 27 December 2026, first posted on 26 December, [tested by Umer Saleem](https://lore.kernel.org/linux-btrfs/afba7b0a0d030b76b3cb5fc6ee2037b4@gmail.com/) | Choose the disk before the check for the stripe tree. | [on-for-next/0002](patches/on-for-next/0002-btrfs-scrub-avoid-the-source-device-for-replace-r-wi.patch), needs 0001 of the same directory | wrong data in 6 of 6 runs → good in both runs of Umer Saleem and in our tests. The stripe tree is experimental, do not use it for real data | – |
| 23 | **One block that can't be repaired stops the scrub:** all wrong parity behind it stays, and files are lost if a disk dies later (raid5, raid6). The aborted scrub can even be reported as finished. [Issue 26](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/26) | raid5, raid6 | patches posted on 26 December 2026, patch 1 of 2 [reviewed by Qu Wenruo](https://lore.kernel.org/linux-btrfs/161c259e-999d-4b9f-b258-95e9e9f7cef7@suse.com/), no reply to patch 2 yet | [our series](https://lore.kernel.org/linux-btrfs/20261226161732.40677-1-caberliner@gmail.com/); probably the same abort: [Stefan N, 2023](https://lore.kernel.org/linux-btrfs/CA+W5K0r4Jkhwm2ztJYwKQ1w91Cb0tObcd4PA6bLDOH18xbmYAg@mail.gmail.com/) | Skip only the affected rows and go on. The status stays "aborted". | [on-for-next/0004](patches/on-for-next/0004-btrfs-scrub-do-not-hide-the-scrub-error-after-fixing.patch) and [0005](patches/on-for-next/0005-btrfs-scrub-keep-checking-P-Q-after-an-unrepairable-.patch) | wrong parity behind the block repaired: 0 of 10 → 10 of 10 runs (raid5 and raid6). raid5, one disk removed after the scrub: 93, 92 and 95 of 840 files unreadable → 1 in each of 3 runs, the one that was damaged beyond repair on purpose | – |
| 24 | **New files are lost after an incomplete conversion**, e.g. raid1 to raid5 on a nearly full pool: free space in the old profile counts as usable, so btrfs accepts writes that it can't store. Only `fsync` and `syncfs` report it. Also with raid1 only, after writing while a disk was missing. [Issue 5](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/5) | raid1, conversion from raid1 to raid5 (every conversion) | open | cause described by [Nguyen Ngoc Thang](https://lore.kernel.org/linux-btrfs/20261220152139.129510-1-ngocthang2710.1999@gmail.com/), 20 December 2026, with a test patch | Count free space per profile. If the profile changes later, use the old one instead of losing data. | series of 4 patches, tested, not sent and not published yet | raid1 to raid5: 703 of 800 new files damaged → 0 of 97 accepted files, then "no space". raid1 after replacing a missing disk: 474 of 500 → 0 of 26. 3 runs each, writing back was delayed on purpose in the first test. Price: a conversion can stop with "no space" where it finished before | – |
| 25 | **Mounting with `clear_cache` can damage the metadata**, since 6.14, if the pool uses `space_cache=v2` and rebuilding takes longer than the commit interval. [Issue 27](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/27) | **all** | revert posted, no review yet | [analysis by Zygo Blaxell](https://lore.kernel.org/linux-btrfs/axPTpBvTjVRtBXoP@hungrycats.org/), [our revert](https://lore.kernel.org/linux-btrfs/20261225081547.329734-1-caberliner@gmail.com/), 25 December 2026 | Go back to one transaction for the rebuild. | [on-for-next/0006](patches/on-for-next/0006-Revert-btrfs-handle-free-space-tree-rebuild-in-multi.patch) | fstest 381: fails in 3 of 3 runs → passes in 5 of 5 | – |
| 26 | **One read error during scrub or replace makes good blocks "wrong":** one bad block fails the read of the whole 64K. Blocks without a checksum and free blocks are then rebuilt from the parity without a check. If the parity is wrong and its disk is replaced, the new parity is wrong too, and files (also with checksums) are lost if another disk dies. Files without checksums are even overwritten at once. With `-r`, the second part only happens since our own patch in row 20. [Issue 28](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/28) | raid5, raid6 | patch posted on 27 December 2026. Qu Wenruo sees the gap, but would fix it in another way, and [does not want to work on the RAID5/6 replace problems for now](https://lore.kernel.org/linux-btrfs/77ada769-74e8-455d-bae2-88f64853f276@gmx.com/) | [our patch](https://lore.kernel.org/linux-btrfs/20261227145301.1108975-1-caberliner@gmail.com/), first posted on 26 December as part of the series of row 20 | Read the failed blocks again one by one, and only rebuild the ones that are really unreadable. | [on-for-next/0008](patches/on-for-next/0008-btrfs-scrub-do-not-use-a-wrong-rebuild-for-readable-.patch), the script to reproduce it is in the patch | raid5, one more disk removed after the replace: 192 of 2880 files with checksums wrong in 3 of 3 runs → 0. Without checksums, no disk missing: 192 of 3072 wrong in 3 of 3 runs → 0. Also on top of version 4 by Torstein Eide: script with raid5 unreadable in 3 of 3 runs → 0 of 3, raid6 5 of 5 → 0 of 5, fstest 430 fails in 3 of 3 → passes in 3 of 3, 75 fstests (replace, scrub, raid) with the same results. Not fixed: free blocks that are really unreadable | – |
| 27 | **"No space" on the first replace** of a nearly full pool with a small disk, although there is free space inside the chunks. btrfs can't create the second system chunk that it needs. [Issue 29](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/29) | **all** | open, not sent yet | not reported by us yet | Allocate the system chunk directly before the replace needs it. | [on-for-next/0011](patches/on-for-next/0011-btrfs-allocate-a-system-chunk-for-replace-if-there-i.patch), fstest 434 | fstest 434: fails in 3 of 3 runs → passes in 3 of 3. **With the patch the replace gets further and can hit the hang of row 17**, seen in one run under load on small disks | first replace: 0 of 9 → **9 of 9**. Later replaces: 0 of 18 → 7 of 18, [details](#no-space-on-real-disks) |
| 28 | **Remount with `clear_cache` fails or crashes** if a block group used bitmaps in the free space tree, since 6.17. [Issue 30](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/30) | **all** | patch posted on 27 December 2026, no reply yet | [syzbot 2025](https://lore.kernel.org/linux-btrfs/691b2afb.a70a0220.f6df1.000f.GAE@google.com/), [our patch](https://lore.kernel.org/linux-btrfs/20261227191137.1745167-1-caberliner@gmail.com/) and [test case](https://lore.kernel.org/fstests/20261227191139.1745209-1-caberliner@gmail.com/) | Reset the cached state when the tree is rebuilt. | [on-for-next/0009](patches/on-for-next/0009-btrfs-reset-cached-bitmap-state-when-rebuilding-the-.patch), fstest 411 | 6 cases with 3 runs each: all fail or crash → all fine | – |
| 29 | **First mount with `clear_cache` fails** with -EEXIST if the rebuild allocates a new metadata chunk. Rare: needs little metadata space, e.g. `single` with 64K nodes. No damage seen. [Issue 31](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/31) | **all** | open, patch ready, not sent yet | none found | Skip block groups that were created during the rebuild. | [on-for-next/0010](patches/on-for-next/0010-btrfs-skip-new-block-groups-when-rebuilding-the-free.patch), fstest 410 | fails in 3 of 3 runs → 0 of 3. On a 1 GB pool, where another task creates the chunk: 41 of 53 → 5 of 53, so a small gap is left | – |
| 30 | **`fsync` lost after a power cut**, if one disk missed the last superblock write (raid1, raid1c3, also raid5 with raid1c3 metadata). The old content is back, without an error. [Issue 32](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/32) | raid1, raid1c3, raid5 data with raid1c3 metadata | open, patch by someone else, version 2 announced | [patch by Miroslav Cimerman](https://lore.kernel.org/linux-btrfs/20261227024106.2931963-1-mc@raidlab.org/), [our test results](https://lore.kernel.org/linux-btrfs/20261228072237.31241-1-caberliner@gmail.com/) | Commit the transaction if a superblock write fails. | none, his patch | writes to the first disk fail: old content in 24 of 24 cases → 0 of 24. The disk is missing and comes back later: 18 of 18 → still 18 of 18 with version 1 | – |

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

### Disk replacement on real disks

Three old hard disks, raid5 data with raid1c3 metadata, files written and read during the replace,
26 and 27 December 2026. Three jobs per case and kernel. After each replace every file was read
with one disk removed, for each disk in turn.

**All four successful replaces without the patches left wrong parity on the new disk:** if one of the
other two disks failed afterwards, 61 to 89 of about 1070 files could not be read. A scrub repaired
this. **After all eight successful replaces with the patches every file could be read.**

| Case | Without the patches | With the patches |
|---|---|---|
| Replace a healthy disk | 1 successful (with loss), 1 "no space", 1 hang | 3 successful, 0 with loss |
| Replace a disk that returns garbage, with `-r` | 3 stopped after 45 minutes, no result | 2 successful, 0 with loss, 1 "no space" |
| Replace a missing disk | 3 successful (all with loss) | 3 successful, 0 with loss |

- The test kernel had patches for row 2, for a hang and for rows 20 and 21. **Not all of them are
  published yet**, so this can't be repeated with the patches of this repository alone. It only tests them
  together, not each one on its own.
- "No space" came up in six jobs, with and without the patches, in four of them only on a second replace. The cause is not known yet.
  No disk was missing in these jobs, so row 4 does not explain it.
- No comparison for `-r` on these disks: the unpatched kernel did not finish in time. One run in a VM (27 December) shows that it is slow, not stuck: it took more than five times as long to reach the same point.
- After the failed replace with `-r`, 77 files could not be read with another disk missing, even after a scrub. One was damaged
  beyond repair by the test itself. The other 76 fit row 23, those patches were not in the test kernel either.
- Small areas of the disks and few runs. This does not say how often it happens in normal use.

### "No space" on real disks

The same three disks, areas of 75 GB, 14 GB and 2 GB, nearly full, 27 and 28 December 2026. 18 jobs, each on a
new filesystem, and each disk was the first one to be replaced in three jobs per kernel. Only the first replace of a job counts here.

| First disk to be replaced | Without 0011 | With 0011 |
|---|---|---|
| 75 GB | 0 of 3 | 3 of 3 |
| 14 GB | 0 of 3 | 3 of 3 |
| 2 GB | 0 of 3 | 3 of 3 |

- Later replaces in the same job worked in 0 of 18 cases without the patch and in 7 of 18 with it. The small disk then had only 1 MiB
  of unallocated space left.
- **One file was lost in one of the nine jobs with the patch:** it could not be read if one of the other disks was missing. This looks like
  row 2, which is not fixed by this patch. In a VM with larger disks (one run each) the kernel without and with
  the patch lost about the same: 73 and 87 files without it, 73 and 89 with it, depending on the missing disk, and none with
  version 4 of the series by Torstein Eide on top. For small disks this check is still missing.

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

**Everything about this has its own page: [write hole status](docs/write-hole.md)** with all
results, the costs, the known gaps and the plan. In short:

| Test | Without prototype | With prototype |
|---|---|---|
| VM, raid5, one disk missing: cases with lost old files | 108 of 220 | 0 of 220 |
| VM, raid6, two disks missing: cases with lost old files | 72 of 168 | 0 of 168 |
| VM, databases and machine images: power cuts with damage | 18 of 84 | 0 of 84 |
| **Three old real disks, raid5: power cuts with damage** | **11 of 30** | **0 of 30** |

- **Slower:** about 46 % fewer small synced files in the same time on the real disks, and scrub
  takes 3.2 times as long.
- **Known gaps:** when an existing pool is converted to raid5/6, and when no free full stripe is left on a
  full pool. [A newer version](docs/write-hole.md#state-on-28-december-2026) closes them in the
  tests so far. It is here as an [untested draft](experimental/write-hole-next/README.md).
- [The patch](experimental/write-hole-prototype.patch) goes on top of the other patches. The disk
  format does not change. Not for real data.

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
- In the 10-patch series with his patch instead of 0003, 2 of 10 runs with many replaces and small files under load had losses, the unpatched base 3 of 10, his patch alone and 0003 none. Also 1 of 3 runs "many replaces in a row under load, raid6" had losses in that series, none on the other kernels. Cause not checked yet. Correction from 24 December 2026: in the 10 runs a read-only scrub ran before each check for loss. According to the code it writes new parity on raid5/6, so it can hide losses. The runs with losses still count, the runs without prove nothing.

**Version 2 of his series.** On 23 December 2026 he sent [version 2](https://lore.kernel.org/linux-btrfs/20261223-btrfs-raid56-replace-parity-v2-0-d994f401eff9@gmail.com/)
with our add-on split into patches 1 to 3. Results on `67ba1c63e68b`, raid5 with 3 disks, runs with loss if another disk fails after the replace:

| Scenario | Base | Version 2 | Version 2 without patch 1 | Version 2 + fix for patch 4 |
|---|---|---|---|---|
| Writes behind the copy point, with and without `-r` | 6 of 6 | 0 of 6 | 6 of 6 | – |
| Writes at the end of a full stripe, with and without `-r` | 6 of 6 | 0 of 6 | 6 of 6 | – |
| Replace right after a conversion from raid1 to raid5 | 3 of 3 | 3 of 3 | – | 0 of 3 |
| The same, with a remount after the conversion | 1 of 1 (script) | 0 of 3 | – | 0 of 1 |

- The first two tests write on purpose next to space that was free when it was copied. Two tests closer to normal use showed little or no loss on the base (0 to 2 of 200 files). A third one, with small files next to space reserved with `fallocate`, lost 46 or 47 of 200 new files on the base and none with version 2 (1 run each, with `-r`).
- The conversion problem was first pointed out by Sashiko. The first raid56 block group gets a full stripe length of only one sector until the next mount, so patch 4 misses free space there. raid6 with 4 disks gave the same result (3 runs each). Until this is fixed: remount after a conversion, before you replace a disk. On the base this alone does not help against row 2.
- To try it: `tests/replace-write-race.sh` and `tests/convert-then-replace.sh`, or the fstests [btrfs/371 and btrfs/372](#test-cases-for-fstests).

**Review on the list.** On 23 December 2026 Qu Wenruo replied to the patch that it has several
critical bugs and pointed to the [review by Sashiko](https://sashiko.dev/#/patchset/20261221-btrfs-raid56-replace-parity-v1-1-9563bb1bf000@gmail.com),
an AI reviewer for kernel patches. It lists 6 points (1 critical, 2 high, 2 medium, 1 low). How they relate to
our tests and to 0003, so far only compared by reading the code:

| Point of the review | Our tests with his patch | 0003 |
|---|---|---|
| Free sectors are copied while a running transaction may already use them, new blocks are overwritten with old content | suspected before, not seen in about 380,000 copied sectors | waits and commits before it copies a RAID56 block group |
| Later small write into a full stripe that was skipped as empty | confirmed, 4 of 4 runs with loss | such writes send every sector that parity covers to the new disk |
| Read errors on free sectors: needless repair, wrong error count, sectors left out | not tested | clears the error after a successful repair, warns if a sector can not be copied. The raid6 case with a later failing repair is not checked yet |
| Chunk length that is not a multiple of the full stripe: reads or writes past the end | not tested | copies only up to the end of the stripe. The search past the end of the chunk is not checked yet |
| Missing `cond_resched()` | not tested | keeps the existing loop that has it |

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

**Accepted:** the four patches below are in btrfs [for-next](https://github.com/btrfs/linux/commit/754436863abe) since 25 December 2026.

Not a bug fix: the data was read correctly before, only slowly.

**Reading with a missing disk (raid5, raid6).** If a disk is missing, btrfs still
maps reads of its data to that disk. Such a read fails at once inside btrfs, and
the range is then rebuilt block by block. Each of these rebuilds reads the full
stripe from the remaining disks again: up to 16 times for 64K of data.
[Version 1](https://lore.kernel.org/linux-btrfs/20261222102239.289467-1-caberliner@gmail.com/) was sent on 22 December 2026.
[Qu Wenruo replied](https://lore.kernel.org/linux-btrfs/df0e0f84-ae11-41a5-92c5-a913b3bf2afb@gmx.com/) and suggested to read only what the rebuild needs.
[Version 2](https://lore.kernel.org/linux-btrfs/20261223201201.1496716-1-caberliner@gmail.com/), a series of 3 patches with both ways, was sent on 23 December 2026.
**[Version 3, a series of 4 patches](https://lore.kernel.org/linux-btrfs/20261224100735.564359-1-caberliner@gmail.com/)**, was sent on 24 December 2026:

1. [Do not repair data reads in rmw_workers](patches/speed-ups/0001-btrfs-raid56-do-not-repair-data-reads-in-rmw_work.patch): fixes a hang. Version 1
   added it for raid5 metadata, for raid6 it is an old bug of the base.
   [Reviewed by Qu Wenruo](https://lore.kernel.org/linux-btrfs/5c123c74-378e-4485-b0c1-8c95d2b68df9@suse.com/) on 23 December 2026.
2. [Only rebuild the vertical stripes covered by the read](patches/speed-ups/0002-btrfs-raid56-only-rebuild-the-vertical-stripes-co.patch): reads less, idea 2, suggested by Qu Wenruo.
   [Reviewed by Qu Wenruo](https://lore.kernel.org/linux-btrfs/f22d5c8d-612c-4c2d-84c1-98b635ee9451@suse.com/) on 23 December 2026.
3. [Retry the failed mirror for each block](patches/speed-ups/0003-btrfs-retry-the-failed-mirror-for-each-block-in-t.patch): new in version 3, a bug fix for the read repair,
   also for raid1 and raid10. If one bad block fails a whole read, the repair never tried that disk again for the other blocks.
   With a different unreadable block on each copy, 383 of 384 direct 64K reads failed although a good copy of every block was there. With the patch none fails.
4. [Rebuild reads from a missing device in one go](patches/speed-ups/0004-btrfs-raid56-rebuild-reads-from-a-missing-device-.patch): the patch of version 1, reads in larger pieces.
   Version 3 reports the real mirror number, as Qu Wenruo asked.

Unreadable 4K blocks when reading a 24 MiB file (buffered, 6144 blocks) with 0 to 2 unreadable sectors per full stripe, mean of 3 runs and of each disk missing:

| | Base | Patches 1 and 2 | Patches 1 to 4 |
|---|---|---|---|
| raid5, all disks present | 229 | 149 | 0 |
| raid5, one missing | 1271 | 248 | 248 |
| raid6, one missing | 449 | 203 | 0 |

With a missing raid5 disk, a second bad block in the same row is really lost, 171 blocks on average. Direct 4K reads fail for exactly these
blocks, buffered reads also fail for some blocks next to them.

The hang test and the full fstests run below were done with version 2. Version 3 passed the hang test too (0 of 6), and has no new failures in the 77 fstests
of the groups raid, replace, scrub and read_repair. 12 runs with KASAN (a kernel that checks memory accesses) gave no message.

The series applies to `fbedd949320`. On top of the patches 0001 to 0012 of this repository, the first one has a conflict.

Hang test, runs that hang (metadata cache emptied all the time, one disk missing, bad blocks):

| Profile | Base | Only patch 2 | Whole series |
|---|---|---|---|
| raid5 | 0 of 6 | 0 of 6 | 0 of 6 |
| raid6 | **6 of 6** | **6 of 6** | 0 of 6 |

fstests, all 363 btrfs tests and 801 generic tests of the group auto, one run each: same result for all 1164 tests with
and without the series (928 passed, 233 skipped, btrfs/282, generic/563 and generic/747 fail on both).

Where the saved reads come from, for 64K on the missing disk of a raid5 with 3 disks: the failed read costs
nothing, but the repair then runs once per 4K block, and each run reads 64K from both remaining disks. That is
16 × 128K = 2 MiB instead of 128K. For 400 MiB of files this gives 4533 MiB before and 533 MiB after, the measured values are
4534 and 534 MiB.

**Which way is better?** In [another reply](https://lore.kernel.org/linux-btrfs/1d82bd5d-0556-4600-bd24-7cc1cc60f771@gmx.com/) Qu Wenruo prefers a smaller change: let the rebuild
read only what it needs. That is our [idea 2](docs/speed-up-ideas.md#2-repair-read-only-the-rows-that-are-needed). Both ways compared on
**three old real hard disks**, raid5 with raid1c3 metadata, one disk missing. 512 MiB in large and 52 MiB in 2000 small files,
median of 4 rounds per kernel (all 24 runs valid, 23 December 2026):

| | Base | Second version of the patch | Idea 2 | Both |
|---|---|---|---|---|
| Large files, disk A missing: time | 676 s | 59 s | 408 s | 59 s |
| Large files, disk B missing: time | 348 s | 29 s | 248 s | 28 s |
| Large files: read from the disks | 5802 MiB | 683 MiB | 683 MiB | 683 MiB |
| Large files: read requests | 90,206 | 8,296 | 90,206 | 8,296 |
| Small files, disk A missing: time | 77 s | 21 s | 15 s | 11 s |
| Small files: read from the disks | 581 MiB | 148 MiB | 69 MiB | 69 MiB |

- With all disks present there is no difference: 29 s for the large files with every kernel. No wrong file in any run.
- **They fit together.** Idea 2 reads just as little, but still in single 4K requests, and that is slow on hard disks. It has another
  advantage: it can read blocks that are unreadable today (row 19).
- Result: both are in the series since version 2.
- Combining the repair of neighbouring blocks (idea 5) was measured too. It is about as fast as the patch, but larger.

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

**The numbered ideas are only read from the code or calculated, unless the table says "measured".** Idea 1 together with
the write hole prototype is measured [here](docs/write-hole.md#what-it-costs).
Only the first row, without a number, is a finished patch, its numbers are measured (see above). "Risk"
means the risk for the data if the change has a bug. "Planned" means that we want to
look at it and measure first, not that there will be a patch. "Testing" means
that a first version of a patch exists, for some only to measure if it helps. The numbers link to the
[details](docs/speed-up-ideas.md) with the code, the objections and the mailing list.

| # | Idea | When it helps | Expected gain | Risk for the data | Status |
|---|---|---|---|---|---|
| – | Reading with a missing disk: rebuild the range in one go | only with a missing disk | 75 to 88 % less to read (measured in a VM) | low, only reads | [accepted](https://github.com/btrfs/linux/commit/754436863abe), [version 3 as sent](https://lore.kernel.org/linux-btrfs/20261224100735.564359-1-caberliner@gmail.com/) |
| [1](docs/speed-up-ideas.md#1-small-writes-read-only-what-the-new-parity-needs) | Small writes: read only what the new parity needs | normal use | one to two thirds less to read per small write (measured in the VM, [details](docs/speed-up-ideas.md#1-small-writes-read-only-what-the-new-parity-needs)) | medium, write path | testing |
| [2](docs/speed-up-ideas.md#2-repair-read-only-the-rows-that-are-needed) | Repair: read only the rows that are needed | only with errors or a missing disk | 88 % less to read, same number of requests (measured, [see above](#speed-ups)) | low to medium | [accepted](https://github.com/btrfs/linux/commit/754436863abe), [version 3 as sent](https://lore.kernel.org/linux-btrfs/20261224100735.564359-1-caberliner@gmail.com/), [reviewed by Qu Wenruo](https://lore.kernel.org/linux-btrfs/f22d5c8d-612c-4c2d-84c1-98b635ee9451@suse.com/) |
| [3](docs/speed-up-ideas.md#3-more-raid56-work-at-the-same-time) | More raid5/6 work at the same time | normal use, many small writes | time, not amount (guess) | low | testing |
| [4](docs/speed-up-ideas.md#4-scrub-one-disk-after-the-other) | Scrub one disk after the other | scrub | fewer head movements, same amount (guess) | none | planned |
| [5](docs/speed-up-ideas.md#5-repair-neighbouring-blocks-together) | Repair neighbouring blocks together | only with errors | 6,300 instead of 70,000 requests for 400 MiB with a missing disk (measured in the VM) | medium | measured, not planned: more code than the patch above |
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
| Writes behind the copy point and at the end of a full stripe, raid5 | see [the comparison](#comparison-with-the-patch-by-torstein-eide) | no loss in 6 of 6 runs, base 6 of 6 with loss |
| Stale parity, raid5 and raid6 | see [the comparison](#comparison-with-the-patch-by-torstein-eide) | no loss in 16 of 16 runs |

All other results on this page for 0003 or for the whole series are from the old version. Very rare limit, only seen in the code: if a read returns
wrong data once without an error, it can stay in the cache and be written later.

**Wrong parity is copied by `replace -r`, also on the base:** with `-r` btrfs also calculates the content of the healthy disks from the
parity. If the parity was wrong before, the new parity can be wrong too. In the VM (raid5, 3 disks, parity made wrong on purpose, then
this disk replaced) one file was lost after another disk was removed, in 2 of 2 cases with `-r` and none without, same with 0003.
A scrub after the replace fixed it in 2 of 2 cases. So run a scrub after `replace -r`. [Our patch](patches/on-for-next/0001-btrfs-scrub-do-not-rebuild-healthy-data-stripes-for-.patch) for this is row 20.

**Newer patches, on a newer base:** the eight patches in `patches/on-for-next/` (rows 4, 20 to 23, 25 and 26) apply in order on for-next
`754436863abe`, not on top of the series above. All eight were sent to the mailing list. They were tested alone or per series,
not all eight together.

Our patch against scrub overwriting good blocks without a checksum was first [not wanted by Qu Wenruo](https://lore.kernel.org/linux-btrfs/1d74cd2c-6b0e-4bed-a067-5e902f7660db@suse.com/),
as it looked like a problem of `nodatacow` only. It also hits files with checksums, so it was sent again on 27 December (row 26).
Still use checksums, not `nodatacow`, on such a pool.

Patches that only make btrfs faster are in `patches/speed-ups/`, see [Speed-ups](#speed-ups).

## Tests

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
| [btrfs/362](tests/fstests/362) | row 5, [interrupted replace](docs/interrupted-replace.md) | fails in 15 of 15 runs | passes in 15 of 15 | [27 December 2026, version 2](https://lore.kernel.org/fstests/20261227074421.246094-1-caberliner@gmail.com/), its 3 runs each gave the same result |
| [btrfs/365](tests/fstests/365) | row 3, [two missing disks](docs/two-missing-disks.md) | fails in 21 of 21 runs | passes in 21 of 21 | [23 December 2026, version 2](https://lore.kernel.org/fstests/20261223110000.365003-1-caberliner@gmail.com/), [reviewed by Qu Wenruo](https://lore.kernel.org/fstests/14d79e72-c1c2-4b24-9840-7a8321b118d2@suse.com/) |
| [btrfs/368](tests/fstests/368) | row 5, [replace started during a scrub](docs/interrupted-replace.md#second-cause-a-running-scrub) | fails in 34 of 34 runs | passes in 34 of 34 | [27 December 2026, version 2](https://lore.kernel.org/fstests/20261227074423.246121-1-caberliner@gmail.com/), its 3 runs each gave the same result |
| [btrfs/369](tests/fstests/369) | raid1, a different bad block on each disk ([speed-ups, patch 3](#speed-ups)) | fails in 13 of 13 runs | passes in 13 of 13 | [24 December 2026, version 2](https://lore.kernel.org/fstests/20261224115436.876387-1-caberliner@gmail.com/) |
| [btrfs/370](tests/fstests/370) | row 19, good blocks reported as unreadable | fails in 11 of 11 runs | passes in 11 of 11 | [24 December 2026, version 2](https://lore.kernel.org/fstests/20261224115436.876387-1-caberliner@gmail.com/) |
| [btrfs/371](tests/fstests/371) | row 2, [files deleted before the replace](#comparison-with-the-patch-by-torstein-eide) | fails in 11 of 11 runs, with version 2 by Torstein Eide only the part after a conversion | passes in 11 of 11 with version 2 + fix for patch 4 | [24 December 2026](https://lore.kernel.org/fstests/20261224115438.876450-1-caberliner@gmail.com/) |
| [btrfs/372](tests/fstests/372) | row 2, small writes during the replace | fails in 11 of 11 runs | passes in 11 of 11 with patch 1 or all of version 2 | [24 December 2026](https://lore.kernel.org/fstests/20261224115438.876450-1-caberliner@gmail.com/) |
| [btrfs/381](tests/fstests/381) | row 25, mount with `clear_cache` | fails in 3 of 3 runs | passes in 5 of 5 with the revert | [25 December 2026](https://lore.kernel.org/fstests/20261225081548.329879-1-caberliner@gmail.com/) |
| [btrfs/405](tests/fstests/405) | row 4, "no space" after a missing disk was replaced | fails in 8 of 8 runs (3 with default options, 5 with other mkfs options) | passes in 8 of 8 | [27 December 2026, version 2](https://lore.kernel.org/fstests/20261227111808.527814-1-caberliner@gmail.com/) |
| [btrfs/430](tests/fstests/430) | row 26, replace with a read error and a wrong parity | fails in 3 of 3 runs | passes in 3 of 3 | [27 December 2026](https://lore.kernel.org/fstests/20261227145302.1109021-1-caberliner@gmail.com/) |

- btrfs/370 still fails on disks with 4K logical sectors, as the dm-dust helper of fstests always uses 512 bytes. btrfs/369 version 2 was also run on such disks: 3 of 3 runs fail without the patch, 3 of 3 pass with it.
- **Existing tests:** all 363 btrfs tests were run once with the patch for row 3 and once with the patch for row 5: no new failure,
  only btrfs/282 fails, also on the base. Before that, the 19 tests about replace were run 3 times each on the base and with the patch for row 3 and the patch for
  row 5, each alone. All 57 runs passed on all three kernels.
- To run the new tests, copy the two files of a test (`362` and `362.out`) to `tests/btrfs/` of fstests.
- Next: larger runs of the existing tests for the base and each patch, and test cases for more rows.

## Next steps

1. Errors during a replace (rows 8, 9, 14 to 16): rework the patches on the current for-next, split them into small series and send them.
2. Write hole: build and test the version for the nearly full pool, see the [plan](docs/write-hole.md#plan). VM only.
3. Send the series for the conversion (row 24) after the replies to the scrub patches.
4. Find out why `replace -r` took more than 45 minutes on the unpatched base in the [test on real disks](#disk-replacement-on-real-disks).

Plan and rules for contributors and coding agents: [AGENTS.md](AGENTS.md)

## License

GPL-2.0-only, like the Linux kernel.
