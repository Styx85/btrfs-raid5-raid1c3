# All errors

31 btrfs errors that can hit a pool with raid5 data and raid1c3 metadata, as of 28 December 2026.
Many of them affect other profiles too. Click a number for the details.

✅ patch accepted, in btrfs for-next (5) · 📨 patch on the mailing list (13) · 🔧 patch exists, not sent (11) · ❌ no patch (2)

| # | Error | Affects | Patch | Issue |
|---|---|---|---|---|
| [1](#row-1) | Write hole: old files are lost after a power cut and a dead disk | raid5, raid6 | 🔧 draft here, on hold | [9](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/9) |
| [2](#row-2) | Stale parity after a replace: files are lost if another disk dies | raid5, raid6 | 📨 by Torstein Eide, on hold | [10](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/10) |
| ~~[3](#row-3)~~ | ~~Two missing disks are mixed up during a replace~~ | ~~raid6: wrong data. raid1c3, raid1c4: crash only~~ | ✅ fixed in for-next | – |
| [4](#row-4) | "No space" on the second replace after a missing disk was replaced | raid1, raid1c3 (all others with redundancy) | 📨 sent | [11](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/11) |
| [5](#row-5) | Interrupted replace skips data and still reports success | all | 📨 sent, reviewed | [12](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/12) |
| [6](#row-6) | Not mountable after `replace cancel` and an unmount | all | 📨 by Qu Wenruo | [13](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/13) |
| [7](#row-7) | False I/O error on good data while checksums are deleted | raid5, raid6 | 🔧 here | [14](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/14) |
| [8](#row-8) | Replace ignores write errors on the new disk | all | 🔧 here | [15](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/15) |
| [9](#row-9) | Paused replace, mounted without the new disk: new files are missing on it | all | 🔧 here | [16](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/16) |
| [10](#row-10) | Replace can hang at the end: missing memory barrier | all | 📨 by Fan Ye | [17](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/17) |
| [11](#row-11) | Use after free of the new disk when a suspended replace is canceled | all | 📨 by Christian Brauner | [18](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/18) |
| [12](#row-12) | Full balance of a raid6 pool under load stops with "no space" | raid6 data with raid1c3 metadata | ❌ none | [19](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/19) |
| [13](#row-13) | Metadata becomes `single` while a disk is missing | raid1c3, raid1c4, raid6 metadata (raid1 with 2 disks) | 📨 by Logan Finley, reviewed | [20](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/20) |
| [14](#row-14) | Replace: rebuild from too many failed disks damages other data | raid5 (raid6) | 🔧 here | [21](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/21) |
| [15](#row-15) | Replace: lost writes are reported as successful | raid5, raid1 (all others with redundancy) | 🔧 here | [22](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/22) |
| [16](#row-16) | Memory corruption if the new disk is missing after an interrupted replace | raid5, raid6 | 🔧 here | [23](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/23) |
| [17](#row-17) | Replace of a missing disk hangs at the end under load | raid5 (all) | 📨 with the series by Torstein Eide | [24](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/24) |
| [18](#row-18) | Writing with two missing disks hangs with raid6 metadata | raid6 data with raid6 metadata | ❌ none | [25](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/25) |
| ~~[19](#row-19)~~ | ~~Good blocks are reported as unreadable while a disk is missing~~ | ~~raid5, raid6~~ | ✅ fixed in for-next | – |
| ~~[20](#row-20)~~ | ~~Wrong parity after `replace -r`~~ | ~~raid5, raid6~~ | ✅ fixed in for-next | – |
| ~~[21](#row-21)~~ | ~~A read-only scrub writes parity~~ | ~~raid5, raid6~~ | ✅ fixed in for-next | – |
| ~~[22](#row-22)~~ | ~~`replace -r` ignores `-r` with the raid stripe tree~~ | ~~raid1, raid10, only with the raid stripe tree~~ | ✅ fixed in for-next | – |
| [23](#row-23) | One block that can't be repaired stops the scrub | raid5, raid6 | 📨 sent, half of it reviewed | [26](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/26) |
| [24](#row-24) | New files are lost after an incomplete conversion | raid1, conversion from raid1 to raid5 (every conversion) | 🔧 here | [5](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/5) |
| [25](#row-25) | Mounting with `clear_cache` can damage the metadata | all | 📨 sent | [27](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/27) |
| [26](#row-26) | One read error during scrub or replace makes good blocks "wrong" | raid5, raid6 | 📨 sent, on hold | [28](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/28) |
| [27](#row-27) | "No space" on the first replace of a nearly full pool with a small disk | all | 🔧 here, needs row 17 too | [29](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/29) |
| [28](#row-28) | Remount with `clear_cache` fails or crashes | all | 📨 sent | [30](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/30) |
| [29](#row-29) | First mount with `clear_cache` fails | all | 🔧 here | [31](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/31) |
| [30](#row-30) | `fsync` lost after a power cut if one disk missed the last superblock write | raid1, raid1c3, raid5 data with raid1c3 metadata | 📨 by Miroslav Cimerman | [32](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/32) |
| [31](#row-31) | Reading a file without checksums can overwrite good blocks with old data | all with redundancy, only files without checksums | 🔧 here | [37](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/37) |

**More problems** that others reported on the mailing list, mostly not tested here yet: [separate page](open-issues-from-the-list.md).

## Details

- **Result in the VM:** unpatched → with the patches of this repository. Base: btrfs for-next at `fbedd949320` (20 December 2026).
  Rows 20 to 30 are newer, they were tested on for-next from 24 to 28 December 2026, rows 20 to 25, 28 and 29 up to `754436863abe`, row 26 on `bd31419c44f2`, row 27 on `9d98a7d1e527`.
- **Affects:** in brackets means taken from the source code, not tested here. **all** means that the error does not depend on the profile. It was usually tested with some of them only.
- **Mailing list:** searched in a copy of the complete linux-btrfs archive (171,375 mails, up to 21 December 2026). "None found" means that we found nothing, not that there is nothing.
- **Accepted** does not mean that the patch is in every released kernel yet.

<a id="row-1"></a>

### 1. Write hole: old files are lost after a power cut and a dead disk

**[Write hole](write-hole.md):** power cut during a small write, then a disk dies. Old, unrelated files are lost.

- **Affects:** raid5, raid6
- **State:** open, [documented](https://btrfs.readthedocs.io/en/latest/btrfs-man5.html#raid56-status-and-recommended-practices)
- **Mailing list:** [several proposals](background.md#proposals-to-close-the-write-hole)
- **Idea:** Never put new data next to committed data in the same full stripe. Not a new idea: [Zygo Blaxell, 2016](https://lore.kernel.org/linux-btrfs/20160624163929.GE14667@hungrycats.org).
- **Our patch:** [prototype](../experimental/write-hole-prototype.patch), [status and limits](write-hole.md)
- **Result in the VM:** raid5: 108 of 220 cases with loss → 0 of 220; raid6 with two missing disks: 72 of 168 → 0 of 168
- **Real disks:** raid5, 3 old disks: 11 of 30 power cuts with damage → 0 of 30, [details](write-hole.md#tests-on-real-disks)

[Issue 9](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/9)

<a id="row-2"></a>

### 2. Stale parity after a replace: files are lost if another disk dies

**Stale parity after replace:** free blocks are not copied, but parity still covers them. If another disk dies later, files are lost.

- **Affects:** raid5, raid6
- **State:** open
- **Mailing list:** [our report](https://ratatoskr.run/linux-btrfs/2026/12/18202954); maybe the same: [Yauhen Kharuzhy 2016](https://lore.kernel.org/linux-btrfs/20160502184305.GL21960@jeknote.loshitsa1.net), errors on the second replace, cause never found. [Patch by Torstein Eide](https://lore.kernel.org/linux-btrfs/20261221-btrfs-raid56-replace-parity-v1-1-9563bb1bf000@gmail.com/) for our report, 21 December 2026: fixes the stale parity test of this row, but not all writes during a replace. Qu Wenruo pointed to several critical bugs in it. [Version 2](https://lore.kernel.org/linux-btrfs/20261223-btrfs-raid56-replace-parity-v2-0-d994f401eff9@gmail.com/), 23 December 2026, contains our add-on as patches 1 to 3. [We found a problem in patch 1](https://lore.kernel.org/linux-btrfs/20261223144353.1074011-1-caberliner@gmail.com/), which is ours: with `replace -r` it can overwrite good data on the new disk. [Version 3](https://lore.kernel.org/linux-btrfs/20261224-btrfs-raid56-replace-parity-v3-0-0eb557702f85@gmail.com/), 24 December 2026. Version 1 is [compared here](torstein-series.md)
- **Idea:** Copy everything that parity covers, not only used blocks.
- **Our patch:** [0003](../patches/0003-btrfs-raid56-keep-parity-consistent-during-device-re.patch)
- **Result in the VM:** 16 of 112 replaces with loss → 0 of 112
- **Real disks:** [4 of 4 successful replaces with loss → 0 of 8](test-results.md#disk-replacement-on-real-disks)

[Issue 10](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/10)

<a id="row-3"></a>

### 3. Two missing disks are mixed up during a replace ✅

**[Two missing disks mixed up](two-missing-disks.md)** during replace. raid6: wrong data on the new disk. raid1c3 and raid1c4: no damage, but a crash with `CONFIG_BTRFS_ASSERT`.

- **Affects:** raid6: wrong data. raid1c3, raid1c4: crash only
- **State:** **patch accepted**, in [for-next](https://github.com/btrfs/linux/commit/67ba1c63e68b43b5644fa5cd1050c645952dbc9f) since 23 December 2026, [reviewed by Qu Wenruo](https://lore.kernel.org/linux-btrfs/3cfb8e06-d340-4c75-8c78-699997228553@gmx.com/)
- **Mailing list:** [our patch, version 2](https://lore.kernel.org/linux-btrfs/20261223090100.365002-1-caberliner@gmail.com/) and [test case for fstests, version 2](https://lore.kernel.org/fstests/20261223110000.365003-1-caberliner@gmail.com/), 23 December 2026; no earlier report found
- **Idea:** Compare the device, not its empty block device pointer.
- **Our patch:** [0001](../patches/0001-btrfs-scrub-do-not-mix-up-missing-devices-during-rep.patch)
- **Result in the VM:** without checksums 3 of 12 orders with damaged files, with `CONFIG_BTRFS_ASSERT` 6 of 12 crash → 0 of 12

<a id="row-4"></a>

### 4. "No space" on the second replace after a missing disk was replaced

**"No space" on the second replace** after a missing disk was replaced. If the pool was full while the disk was missing, new files fail too, until the next mount or another event that clears the state.

- **Affects:** raid1, raid1c3 (all others with redundancy)
- **State:** patch posted, version 2 with the changes [requested by Qu Wenruo](https://lore.kernel.org/linux-btrfs/1ba1e8a9-5d1e-4786-a5ee-422723c16bc1@gmx.com/), no reply to it yet
- **Mailing list:** [our patch, version 2](https://lore.kernel.org/linux-btrfs/20261227111806.527788-1-caberliner@gmail.com/) and [test case for fstests, version 2](https://lore.kernel.org/fstests/20261227111808.527814-1-caberliner@gmail.com/), 27 December 2026; no earlier report found in the whole archive (the code was posted in February 2026)
- **Idea:** Recalculate the available space after replacing a missing disk.
- **Our patch:** [on-for-next/0007](../patches/on-for-next/0007-btrfs-update-available-space-after-replacing-a-missi.patch). [0002](../patches/0002-btrfs-update-per-profile-available-space-after-devic.patch) is the older version, without the fix for the full pool
- **Result in the VM:** older version: 3 of 12 orders failed → 0 of 12. New version: second replace 3 of 3 runs failed → 0 of 3, writing to the full pool 3 of 3 → 0 of 3

[Issue 11](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/11)

<a id="row-5"></a>

### 5. Interrupted replace skips data and still reports success

**[Interrupted replace skips data](interrupted-replace.md):** after an unmount or a remount to read-only in the middle, the resumed replace can leave a gap and still reports success. Does not depend on the profile, raid1 is affected too. Only happens if a transaction is committed after the interruption.

- **Affects:** **all**
- **State:** open again: fixed in 2013, came back in 2016; patch posted, version 2 [reviewed by Qu Wenruo](https://lore.kernel.org/linux-btrfs/fc700a8b-5d0a-4f27-bbb1-46f7115045ac@gmx.com/) on 23 December 2026, not merged yet
- **Mailing list:** [our patch, version 2](https://lore.kernel.org/linux-btrfs/20261223080100.362002-1-caberliner@gmail.com/) and [test case for fstests, version 2](https://lore.kernel.org/fstests/20261227074421.246094-1-caberliner@gmail.com/), 23 and 27 December 2026. [Second cause](interrupted-replace.md#second-cause-a-running-scrub), a running scrub: [our patch](https://lore.kernel.org/linux-btrfs/20261223200758.1494579-1-caberliner@gmail.com/) and [test case, version 2](https://lore.kernel.org/fstests/20261227074423.246121-1-caberliner@gmail.com/), 23 and 27 December 2026. [Fix by Ilya Dryomov 2013](https://lore.kernel.org/linux-btrfs/1381142577-7957-1-git-send-email-idryomov@gmail.com), undone by [another fix 2016](https://lore.kernel.org/linux-btrfs/1463719510-3014-1-git-send-email-fdmanana@kernel.org); no report of that found
- **Idea:** Only move the cursor after a completely copied chunk, and never for a scrub.
- **Our patch:** [0004](../patches/0004-btrfs-dev-replace-only-advance-the-cursor-after-a-co.patch) and [0012](../patches/0012-btrfs-scrub-only-update-the-replace-cursor-for-a-rep.patch)
- **Result in the VM:** triggered on purpose, 0004 alone: 28 of 28 runs with missing data → 0 of 28, [details](interrupted-replace.md#tests-in-the-vm)

[Issue 12](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/12)

<a id="row-6"></a>

### 6. Not mountable after `replace cancel` and an unmount

**[Not mountable after `replace cancel`](replace-cancel.md)** and an unmount.

- **Affects:** **all**
- **State:** open, patch posted
- **Mailing list:** [patch by Qu Wenruo](https://lore.kernel.org/linux-btrfs/2aea43e5ab371e941bc4c489536a44399f73885a.1797832239.git.wqu@suse.com), 21 December 2026, same bug, more complete fix (also safe against a crash); [same message, other cause](https://ratatoskr.run/linux-btrfs/2026/03/7628257/t)
- **Idea:** Write the canceled state to disk at once.
- **Our patch:** [0005](../patches/0005-btrfs-dev-replace-write-back-the-canceled-state.patch), will probably be dropped for the series by Qu Wenruo
- **Result in the VM:** cancel, unmount, mount: 24 of 24 not mountable → 0 of 24, with their series and with 0005. Power cut during the cancel: only their series is safe

[Issue 13](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/13)

<a id="row-7"></a>

### 7. False I/O error on good data while checksums are deleted

**False I/O error on good data:** checksums are zeroed before they are deleted, a small write can read them in between.

- **Affects:** raid5, raid6
- **State:** open
- **Mailing list:** none found in the whole archive
- **Idea:** Do not zero them, just delete them.
- **Our patch:** [0006](../patches/0006-btrfs-do-not-zero-csums-before-they-are-deleted.patch)
- **Result in the VM:** not seen in 13 unpatched runs (a 14th ran out of space in the VM); with an early version of 0003 alone 4 of 14 → 0 of 13

[Issue 14](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/14)

<a id="row-8"></a>

### 8. Replace ignores write errors on the new disk

**Write errors on the new disk are ignored:** replace reports "finished, 0 write errs", both for copied data and for normal writes.

- **Affects:** **all**
- **State:** open
- **Mailing list:** probably hit by users: [2024](https://lore.kernel.org/linux-btrfs/98c97077-b801-46b0-9410-8cc57780a0c0@roosoft.ltd.uk) and [2026](https://lore.kernel.org/linux-btrfs/CAAYHqBbwwFUD5C7SyRYmrXKYtZfx=_=hQpXrSfk=oi5Dp=QUAA@mail.gmail.com), both without reported errors, but with more than 60 million write errors on the new disk, then not mountable; cause not named there
- **Idea:** Count the errors and keep the old disk if there are any.
- **Our patch:** [0007](../patches/0007-btrfs-dev-replace-fail-if-the-target-device-had-writ.patch) and [0011](../patches/0011-btrfs-dev-replace-do-not-lose-write-errors-of-the-ta.patch) (draft). Newer: [series of 7 patches](../patches/write-errors), needs [the series by Qu Wenruo](https://lore.kernel.org/linux-btrfs/cover.1797832239.git.wqu@suse.com/) and the two patches of row 5
- **Result in the VM:** reports success, later loss → replace fails, old disk stays, no loss. 0007 alone loses the error count if the replace is interrupted: 36 of 36 runs reported success with an incomplete new disk. With 0011 on top: 60 of 60 canceled, the old disk stays, no loss (raid1 only). New series: 24 of 24 cases with write errors canceled, 12 of 12 without errors finished, data complete. fstests 407 to 409 and 433: fail in 3 of 3 runs → pass in 3 of 3

[Issue 15](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/15)

<a id="row-9"></a>

### 9. Paused replace, mounted without the new disk: new files are missing on it

**Paused replace, mounted degraded without the new disk:** files written meanwhile are missing on it later.

- **Affects:** **all**
- **State:** open
- **Mailing list:** no user report found; [Christian Brauner 2026](https://lore.kernel.org/linux-btrfs/20260616-work-btrfs-preexisting-fixes-v1-7-c4abe2f6d4f0@kernel.org) fixes a similar case with balance
- **Idea:** Start the replace over in that case.
- **Our patch:** [0008](../patches/0008-btrfs-dev-replace-start-over-if-the-target-device-wa.patch)
- **Result in the VM:** loss in the only run → 0 of 6

[Issue 16](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/16)

<a id="row-10"></a>

### 10. Replace can hang at the end: missing memory barrier

**[Replace can hang at the end](replace-hang-barrier.md)**, probably because a memory barrier is missing.

- **Affects:** **all**
- **State:** hangs reported since 2020, barrier still missing in the base
- **Mailing list:** hangs reported by Zygo Blaxell [2020](https://lore.kernel.org/linux-btrfs/20200627024256.GT10769@hungrycats.org) and [2021](https://lore.kernel.org/linux-btrfs/20211129214647.GH17148@hungrycats.org). Nikolay Borisov [suspected the barrier](https://lore.kernel.org/linux-btrfs/cfceba98-f925-8a95-5b09-caec932efc42@suse.com) and proposed a one-line change, with it [37 replaces ran without a hang](https://lore.kernel.org/linux-btrfs/YdDB0PSBKa2GMAPV@hungrycats.org). Same change as a patch by [Fan Ye 2026](https://lore.kernel.org/linux-btrfs/20260822-btrfs-dev-replace-bio-counter-barrier-v1-1-e718ae7d25e5@gmail.com)
- **Idea:** Use the wake-up variant with a barrier.
- **Our patch:** none, see their patch
- **Result in the VM:** artificial test in the kernel, waiter not done after 200 ms: 251 times in 4.3 million rounds → 0 in 4.8 million with their patch

[Issue 17](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/17)

<a id="row-11"></a>

### 11. Use after free of the new disk when a suspended replace is canceled

**[Use after free of the new disk](replace-use-after-free.md)** when a suspended replace is canceled, or when a replace fails to start.

- **Affects:** **all**
- **State:** reported, reproduced on the base
- **Mailing list:** [series by Christian Brauner](https://lore.kernel.org/linux-btrfs/20260616-work-btrfs-preexisting-fixes-v1-0-c4abe2f6d4f0@kernel.org), June 2026, no reply found; similar bug fixed by [Qu Wenruo 2017](https://lore.kernel.org/linux-btrfs/20170330063251.16872-5-quwenruo@cn.fujitsu.com)
- **Idea:** Wait for running writes before freeing the disk.
- **Our patch:** none, see their series
- **Result in the VM:** with a memory checker (KASAN) and slowed down disks. Base: cancel 2 of 2. On top of 0001 to 0008: cancel 2 of 2, failed start (forced error) 1 of 1 → with patches 3 to 5 of their series (adapted) 0 of 2 and 0 of 5

[Issue 18](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/18)

<a id="row-12"></a>

### 12. Full balance of a raid6 pool under load stops with "no space"

**Full balance of a raid6 pool under load** stops with "no space" while it moves the raid1c3 metadata. No data lost.

- **Affects:** raid6 data with raid1c3 metadata
- **State:** open
- **Mailing list:** no report of the same case found; maybe related: [RFC by Qu Wenruo 2019](https://lore.kernel.org/linux-btrfs/20191121075455.31383-1-wqu@suse.com)
- **Our patch:** none
- **Result in the VM:** reproduced, unchanged

[Issue 19](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/19)

<a id="row-13"></a>

### 13. Metadata becomes `single` while a disk is missing

**[Metadata becomes `single`](metadata-single.md)** with fewer than 3 disks left. It happens when new chunks are needed while a disk is missing, and also during the replace itself, which reports no error. raid6 metadata with two missing disks is affected too. If a disk with one of the only copies is lost later, the pool can't be mounted.

- **Affects:** raid1c3, raid1c4, raid6 metadata (raid1 with 2 disks)
- **State:** known since 2015, still open
- **Mailing list:** proposals by [Zhao Lei 2015](https://lore.kernel.org/linux-btrfs/235d36018fd877b09cfc9f3d4e2fd32ef5d43cde.1437126914.git.zhaolei@cn.fujitsu.com), [Anand Jain 2016](https://lore.kernel.org/linux-btrfs/1461812780-538-1-git-send-email-anand.jain@oracle.com/), Qu Wenruo 2019 ([August](https://lore.kernel.org/linux-btrfs/20190829071731.11521-1-wqu@suse.com), [November](https://lore.kernel.org/linux-btrfs/20191107062710.67964-1-wqu@suse.com)), all for raid1, and [Logan Finley 2026](https://lore.kernel.org/linux-btrfs/20260811230427.4059275-1-logan_finley@selinc.com), who also covers raid1c3 and raid1c4 (reviewed by Qu Wenruo, not merged). With it the new metadata has one copy less until the balance
- **Idea:** Use at least 4 disks. After a replace run `btrfs balance start -f -dconvert=raid5,soft -mconvert=raid1c3,soft -sconvert=raid1c3,soft <mountpoint>`.
- **Our patch:** none, see the patch by Logan Finley
- **Result in the VM:** 3 disks: unmountable after losing a disk in 8 of 12 cases → 0 of 6 with their patch, or 0 of 6 after the balance. raid1c4 with 4 disks: 2 of 4 → 0 of 4 with their patch. raid1c3 with 4 disks: 0 of 8 even without it. **Their patch alone on the base:** no loss in 35 of 35 runs, [details](metadata-single.md#the-patch-alone-on-the-unpatched-base)

[Issue 20](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/20)

<a id="row-14"></a>

### 14. Replace: rebuild from too many failed disks damages other data

**Rebuild from too many failed disks:** while a replace is running, raid5 accepts two disks with read errors at once. A small write then damages neighbouring data without checksums, or the kernel crashes with `CONFIG_BTRFS_ASSERT`.

- **Affects:** raid5 (raid6)
- **State:** open
- **Mailing list:** none found in the whole archive
- **Idea:** Do not raise the limit of tolerated errors during a replace.
- **Our patch:** [0009](../patches/0009-btrfs-do-not-tolerate-an-extra-failed-device-during-.patch)
- **Result in the VM:** 3 of 3 runs with damaged blocks → 0 of 3; the crash is gone too

[Issue 21](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/21)

<a id="row-15"></a>

### 15. Replace: lost writes are reported as successful

**Lost writes reported as successful:** while a replace is running, failed writes to two old disks at once are accepted (raid5, raid1). The new data can then be on no disk at all, without an error.

- **Affects:** raid5, raid1 (all others with redundancy)
- **State:** open
- **Mailing list:** none found in the whole archive
- **Idea:** Same patch as row 14. Errors of the new disk do not count, as the old one still has the data.
- **Our patch:** [0009](../patches/0009-btrfs-do-not-tolerate-an-extra-failed-device-during-.patch)
- **Result in the VM:** direct writes to two failing disks. raid5: 43 of 128 lost without an error → 0; raid1: 128 of 128 → 1 of 1024, [not from the replace](test-results.md#notes-on-row-15)

[Issue 22](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/22)

<a id="row-16"></a>

### 16. Memory corruption if the new disk is missing after an interrupted replace

**Memory corruption with a missing new disk:** a replace was interrupted, then the pool is mounted degraded and the new disk can't be opened. Small writes write behind a buffer in the kernel (raid5 and raid6 with 4, 8, 12 … disks).

- **Affects:** raid5, raid6
- **State:** open
- **Mailing list:** none found in the whole archive
- **Idea:** The new disk has no entry in this buffer, so skip it.
- **Our patch:** [0010](../patches/0010-btrfs-raid56-fix-out-of-bounds-write-with-a-missing-.patch)
- **Result in the VM:** raid5 with 4 disks, memory checker (KASAN): out-of-bounds write on the base (1 of 1) and on top of 0001 to 0008 (1 of 1) → none with the fix (1 run)

[Issue 23](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/23)

<a id="row-17"></a>

### 17. Replace of a missing disk hangs at the end under load

**Replace of a missing disk hangs at the end** while files are read and written. The pool is then blocked.

- **Affects:** raid5 (**all**)
- **State:** open
- **Mailing list:** not reported by us yet. Same symptom, maybe the same bug: Zygo Blaxell [2020](https://lore.kernel.org/linux-btrfs/20200627024256.GT10769@hungrycats.org), raid5 with a failed disk (see also row 10), and [2022](https://lore.kernel.org/linux-btrfs/Yt4tDieKURNGuysK@hungrycats.org), "often a hang at the end of a raid5 replace"
- **Idea:** Torstein Eide will send [a patch from us](https://lore.kernel.org/linux-btrfs/20261227-btrfs-raid56-replace-parity-v4-0-223b14e5e1eb@gmail.com/) (patch 7 of his version 4) separately, as other profiles are affected too
- **Our patch:** [replace-hang/0001](../patches/replace-hang/0001-btrfs-dev-replace-block-data-bios-first-when-switchi.patch), adapted so that it does not need the other patches of that series
- **Result in the VM:** raid5 with raid5 metadata, 3 disks, 2 CPUs: 6 of 8 runs hang on the base, 3 of 7 with 0001, 0003 and 0004 (not tested with all ten patches). In another test 3 of 72 replaces hang on the base, 0 of 80 with an earlier form of the patch on top of other replace patches. **The version here: 0 of 12 runs hang, without it 6 of 11**, both on top of the patch for row 27. The runs with it also had patches 1 and 4 by Torstein Eide, [details](test-results.md#notes-on-row-17)

[Issue 24](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/24)

<a id="row-18"></a>

### 18. Writing with two missing disks hangs with raid6 metadata

**Writing with two missing disks hangs**, raid6 data with raid6 metadata. No replace needed.

- **Affects:** raid6 data with raid6 metadata
- **State:** open
- **Mailing list:** not reported by us yet, no report of it found (171,462 mails, up to 22 December 2026). The kernel already avoids a [related deadlock](https://lore.kernel.org/linux-btrfs/6620c738ea5f959085bfad0c0c843880f4c4e6e2.1668384746.git.wqu@suse.com) (Qu Wenruo 2022), but only if data and metadata share the same chunks
- **Idea:** Do not use raid6 for metadata, but raid1c3.
- **Our patch:** none
- **Result in the VM:** 4 disks, 2 CPUs: 3 of 5 runs hang on the base, 1 of 5 with 0001, 0003 and 0004, [details](test-results.md#notes-on-row-18)

[Issue 25](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/25)

<a id="row-19"></a>

### 19. Good blocks are reported as unreadable while a disk is missing ✅

**Good blocks reported as unreadable:** with a missing disk, one bad block can make other blocks of the same 64K unreadable too, although enough data to rebuild them is there (raid5, raid6).

- **Affects:** raid5, raid6
- **State:** **patch accepted**, in [for-next](https://github.com/btrfs/linux/commit/754436863abe) since 25 December 2026, [reviewed by Qu Wenruo](https://lore.kernel.org/linux-btrfs/f22d5c8d-612c-4c2d-84c1-98b635ee9451@suse.com/)
- **Mailing list:** [Qu Wenruo suggested the same change](https://lore.kernel.org/linux-btrfs/1d82bd5d-0556-4600-bd24-7cc1cc60f771@gmx.com/) as a speed-up, 23 December 2026
- **Idea:** Rebuild only the rows that were asked for, [idea 2](speed-up-ideas.md#2-repair-read-only-the-rows-that-are-needed).
- **Our patch:** [speed-ups/0002](../patches/speed-ups/0002-btrfs-raid56-only-rebuild-the-vertical-stripes-co.patch), [sent](https://lore.kernel.org/linux-btrfs/20261223201201.1496716-1-caberliner@gmail.com/) on 23 December 2026
- **Result in the VM:** raid5, one disk missing, bad blocks on purpose, direct reads: 1424 unreadable blocks → 173, which is the possible minimum in this test. Limit: files without checksums can then return wrong data from stale parity (row 2) instead of an error

<a id="row-20"></a>

### 20. Wrong parity after `replace -r` ✅

**Wrong parity after `replace -r`:** btrfs also calculates the content of healthy disks from the parity. If the parity is on the disk that `-r` should avoid and is wrong, the new parity can be wrong too. Files are then lost if another disk dies. Correction from 27 December: this can also hit data with checksums, if other blocks of the same full stripe are free. A read error on another disk can still lead to a wrong parity, see row 26.

- **Affects:** raid5, raid6
- **State:** **patch accepted**, in [for-next](https://github.com/btrfs/linux/commit/8d515f556810) since 27 December 2026, [reviewed by Qu Wenruo](https://lore.kernel.org/linux-btrfs/5e5afe2d-edf9-439a-946e-3ed3b2726c3a@gmx.com/)
- **Mailing list:** [our patch, version 2](https://lore.kernel.org/linux-btrfs/20261227072052.170154-1-caberliner@gmail.com/), 27 December 2026
- **Idea:** Only avoid the old disk itself.
- **Our patch:** [on-for-next/0001](../patches/on-for-next/0001-btrfs-scrub-do-not-rebuild-healthy-data-stripes-for-.patch)
- **Result in the VM:** script in the patch, data with checksums: file unreadable after another disk failed in 3 of 3 runs → 0 of 3. fstest 378: fails in 3 of 3 → passes in 3 of 3

<a id="row-21"></a>

### 21. A read-only scrub writes parity ✅

**A read-only scrub writes parity**, even if the pool is mounted read-only (raid5, raid6).

- **Affects:** raid5, raid6
- **State:** **patch accepted**, in [for-next](https://github.com/btrfs/linux/commit/bd31419c44f2) since 27 December 2026, [reviewed by Qu Wenruo](https://lore.kernel.org/linux-btrfs/5e5afe2d-edf9-439a-946e-3ed3b2726c3a@gmx.com/)
- **Mailing list:** [our patch, version 2](https://lore.kernel.org/linux-btrfs/20261227072052.170154-1-caberliner@gmail.com/), 27 December 2026, not changed since version 1
- **Idea:** Compare only, do not write.
- **Our patch:** [on-for-next/0003](../patches/on-for-next/0003-btrfs-scrub-do-not-write-P-Q-in-a-read-only-scrub.patch)
- **Result in the VM:** reproduced with the script in the patch, nothing is written with it. fstest 380: fails in 3 of 3 runs → passes in 3 of 3
- **Real disks:** parity written in 5 of 5 read-only scrubs → 0 of 9

<a id="row-22"></a>

### 22. `replace -r` ignores `-r` with the raid stripe tree ✅

**`replace -r` ignores `-r` with the raid stripe tree** (raid1, raid10): data without checksums is copied from the old disk although it returns garbage.

- **Affects:** raid1, raid10, only with the raid stripe tree
- **State:** **patch accepted**, in [for-next](https://github.com/btrfs/linux/commit/894736a1842b) since 27 December 2026, [reviewed by Qu Wenruo](https://lore.kernel.org/linux-btrfs/5e5afe2d-edf9-439a-946e-3ed3b2726c3a@gmx.com/)
- **Mailing list:** [found by Umer Saleem](https://lore.kernel.org/linux-btrfs/53e2c2dedb3db2a8dd4f4e2d05cd5976@gmail.com/), [our patch](https://lore.kernel.org/linux-btrfs/20261227072052.170154-1-caberliner@gmail.com/), 27 December 2026, first posted on 26 December, [tested by Umer Saleem](https://lore.kernel.org/linux-btrfs/afba7b0a0d030b76b3cb5fc6ee2037b4@gmail.com/)
- **Idea:** Choose the disk before the check for the stripe tree.
- **Our patch:** [on-for-next/0002](../patches/on-for-next/0002-btrfs-scrub-avoid-the-source-device-for-replace-r-wi.patch), needs 0001 of the same directory
- **Result in the VM:** wrong data in 6 of 6 runs → good in both runs of Umer Saleem and in our tests. The stripe tree is experimental, do not use it for real data

<a id="row-23"></a>

### 23. One block that can't be repaired stops the scrub

**One block that can't be repaired stops the scrub:** all wrong parity behind it stays, and files are lost if a disk dies later (raid5, raid6). The aborted scrub can even be reported as finished.

- **Affects:** raid5, raid6
- **State:** patches posted on 26 December 2026, patch 1 of 2 [reviewed by Qu Wenruo](https://lore.kernel.org/linux-btrfs/161c259e-999d-4b9f-b258-95e9e9f7cef7@suse.com/), no reply to patch 2 yet
- **Mailing list:** [our series](https://lore.kernel.org/linux-btrfs/20261226161732.40677-1-caberliner@gmail.com/); probably the same abort: [Stefan N, 2023](https://lore.kernel.org/linux-btrfs/CA+W5K0r4Jkhwm2ztJYwKQ1w91Cb0tObcd4PA6bLDOH18xbmYAg@mail.gmail.com/)
- **Idea:** Skip only the affected rows and go on. The status stays "aborted".
- **Our patch:** [on-for-next/0004](../patches/on-for-next/0004-btrfs-scrub-do-not-hide-the-scrub-error-after-fixing.patch) and [0005](../patches/on-for-next/0005-btrfs-scrub-keep-checking-P-Q-after-an-unrepairable-.patch)
- **Result in the VM:** wrong parity behind the block repaired: 0 of 10 → 10 of 10 runs (raid5 and raid6). raid5, one disk removed after the scrub: 93, 92 and 95 of 840 files unreadable → 1 in each of 3 runs, the one that was damaged beyond repair on purpose. fstest 382: fails in 3 of 3 runs → passes in 3 of 3

[Issue 26](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/26)

<a id="row-24"></a>

### 24. New files are lost after an incomplete conversion

**New files are lost after an incomplete conversion**, e.g. raid1 to raid5 on a nearly full pool: free space in the old profile counts as usable, so btrfs accepts writes that it can't store. Only `fsync` and `syncfs` report it. Also with raid1 only, after writing while a disk was missing.

- **Affects:** raid1, conversion from raid1 to raid5 (every conversion)
- **State:** open
- **Mailing list:** cause described by [Nguyen Ngoc Thang](https://lore.kernel.org/linux-btrfs/20261220152139.129510-1-ngocthang2710.1999@gmail.com/), 20 December 2026, with a test patch
- **Idea:** Count free space per profile. If the profile changes later, use the old one instead of losing data.
- **Our patch:** [series of 4 patches](../patches/conversion), fstests 367 and 404, not sent
- **Result in the VM:** raid1 to raid5: 703 of 800 new files damaged → 0 of 97 accepted files, then "no space". raid1 after replacing a missing disk: 474 of 500 → 0 of 26. 3 runs each, writing back was delayed on purpose in the first test. Repeated on `754436863abe` with the same numbers. Price: a conversion can stop with "no space" where it finished before

[Issue 5](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/5)

<a id="row-25"></a>

### 25. Mounting with `clear_cache` can damage the metadata

**Mounting with `clear_cache` can damage the metadata**, since 6.14, if the pool uses `space_cache=v2` and rebuilding takes longer than the commit interval.

- **Affects:** **all**
- **State:** revert posted, no review yet
- **Mailing list:** [analysis by Zygo Blaxell](https://lore.kernel.org/linux-btrfs/axPTpBvTjVRtBXoP@hungrycats.org/), [our revert](https://lore.kernel.org/linux-btrfs/20261225081547.329734-1-caberliner@gmail.com/), 25 December 2026
- **Idea:** Go back to one transaction for the rebuild.
- **Our patch:** [on-for-next/0006](../patches/on-for-next/0006-Revert-btrfs-handle-free-space-tree-rebuild-in-multi.patch)
- **Result in the VM:** fstest 381: fails in 3 of 3 runs → passes in 5 of 5

[Issue 27](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/27)

<a id="row-26"></a>

### 26. One read error during scrub or replace makes good blocks "wrong"

**One read error during scrub or replace makes good blocks "wrong":** one bad block fails the read of the whole 64K. Blocks without a checksum and free blocks are then rebuilt from the parity without a check. If the parity is wrong and its disk is replaced, the new parity is wrong too, and files (also with checksums) are lost if another disk dies. Files without checksums are even overwritten at once. With `-r`, the second part only happens since our own patch in row 20.

- **Affects:** raid5, raid6. Scrub also overwrites good blocks of files without checksums on raid1 (fstest 431)
- **State:** patch posted on 27 December 2026. Qu Wenruo sees the gap, but would fix it in another way, and [does not want to work on the RAID5/6 replace problems for now](https://lore.kernel.org/linux-btrfs/77ada769-74e8-455d-bae2-88f64853f276@gmx.com/)
- **Mailing list:** [our patch](https://lore.kernel.org/linux-btrfs/20261227145301.1108975-1-caberliner@gmail.com/), first posted on 26 December as part of the series of row 20
- **Idea:** Read the failed blocks again one by one, and only rebuild the ones that are really unreadable.
- **Our patch:** [on-for-next/0008](../patches/on-for-next/0008-btrfs-scrub-do-not-use-a-wrong-rebuild-for-readable-.patch), the script to reproduce it is in the patch
- **Result in the VM:** raid5, one more disk removed after the replace: 192 of 2880 files with checksums wrong in 3 of 3 runs → 0. Without checksums, no disk missing: 192 of 3072 wrong in 3 of 3 runs → 0. Also on top of version 4 by Torstein Eide: script with raid5 unreadable in 3 of 3 runs → 0 of 3, raid6 5 of 5 → 0 of 5, fstest 430 fails in 3 of 3 → passes in 3 of 3, 75 fstests (replace, scrub, raid) with the same results. Not fixed: free blocks that are really unreadable

[Issue 28](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/28)

<a id="row-27"></a>

### 27. "No space" on the first replace of a nearly full pool with a small disk

**"No space" on the first replace** of a nearly full pool with a small disk, although there is free space inside the chunks. btrfs can't create the second system chunk that it needs.

- **Affects:** **all**
- **State:** open, not sent yet
- **Mailing list:** not reported by us yet
- **Idea:** Allocate the system chunk directly before the replace needs it.
- **Our patch:** [on-for-next/0011](../patches/on-for-next/0011-btrfs-allocate-a-system-chunk-for-replace-if-there-i.patch), fstest 434
- **Result in the VM:** fstest 434: fails in 3 of 3 runs → passes in 3 of 3. Not fixed: if only one disk has unallocated space left, there is no room for a second raid1 system chunk, and the replace still fails (3 of 3 runs). Under load, one first replace of 12 runs still failed too. **With the patch the replace gets further and can hit the hang of row 17**, seen in one run under load on small disks
- **Real disks:** first replace: 0 of 9 → **9 of 9**. Later replaces: 0 of 18 → 7 of 18, [details](test-results.md#no-space-on-real-disks)

[Issue 29](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/29)

<a id="row-28"></a>

### 28. Remount with `clear_cache` fails or crashes

**Remount with `clear_cache` fails or crashes** if a block group used bitmaps in the free space tree, since 6.17.

- **Affects:** **all**
- **State:** patch posted on 27 December 2026, no reply yet
- **Mailing list:** [syzbot 2025](https://lore.kernel.org/linux-btrfs/691b2afb.a70a0220.f6df1.000f.GAE@google.com/), [our patch](https://lore.kernel.org/linux-btrfs/20261227191137.1745167-1-caberliner@gmail.com/) and [test case](https://lore.kernel.org/fstests/20261227191139.1745209-1-caberliner@gmail.com/)
- **Idea:** Reset the cached state when the tree is rebuilt.
- **Our patch:** [on-for-next/0009](../patches/on-for-next/0009-btrfs-reset-cached-bitmap-state-when-rebuilding-the-.patch), fstest 411
- **Result in the VM:** 6 cases with 3 runs each: all fail or crash → all fine

[Issue 30](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/30)

<a id="row-29"></a>

### 29. First mount with `clear_cache` fails

**First mount with `clear_cache` fails** with -EEXIST if the rebuild allocates a new metadata chunk. Rare: needs little metadata space, e.g. `single` with 64K nodes. No damage seen.

- **Affects:** **all**
- **State:** open, patch ready, not sent yet
- **Mailing list:** none found
- **Idea:** Skip block groups that were created during the rebuild.
- **Our patch:** [on-for-next/0010](../patches/on-for-next/0010-btrfs-skip-new-block-groups-when-rebuilding-the-free.patch), fstest 410
- **Result in the VM:** fails in 3 of 3 runs → 0 of 3. On a 1 GB pool, where another task creates the chunk: 41 of 53 → 5 of 53, so a small gap is left

[Issue 31](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/31)

<a id="row-30"></a>

### 30. `fsync` lost after a power cut if one disk missed the last superblock write

**`fsync` lost after a power cut**, if one disk missed the last superblock write (raid1, raid1c3, also raid5 with raid1c3 metadata). The old content is back, without an error.

- **Affects:** raid1, raid1c3, raid5 data with raid1c3 metadata
- **State:** open, patch by someone else, version 2 announced
- **Mailing list:** [patch by Miroslav Cimerman](https://lore.kernel.org/linux-btrfs/20261227024106.2931963-1-mc@raidlab.org/), [our test results](https://lore.kernel.org/linux-btrfs/20261228072237.31241-1-caberliner@gmail.com/)
- **Idea:** Commit the transaction if a superblock write fails.
- **Our patch:** none, his patch
- **Result in the VM:** writes to the first disk fail: old content in 24 of 24 cases → 0 of 24. The disk is missing and comes back later: 18 of 18 → still 18 of 18 with version 1

[Issue 32](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/32)

<a id="row-31"></a>

### 31. Reading a file without checksums can overwrite good blocks with old data

**Reading a file without checksums can overwrite good blocks with old data:** if one block can't be read, the whole read fails. btrfs then takes all blocks of this read from the other copy and writes them back to the first disk, also over the good ones. If the other copy is old, e.g. because its disk was missing for some time, good data is lost just by reading the file. On raid5 and raid6 the same happens with an old parity.

- **Affects:** raid1, raid1c3, raid1c4, raid10, raid5, raid6, only files without checksums (`nodatacow`, `nodatasum`)
- **State:** open, not sent
- **Mailing list:** not reported by us yet. The same problem in scrub is row 26
- **Idea:** Read each block from the failed disk again, and only take the ones from the other copy that really can't be read.
- **Our patch:** [on-for-next/0012](../patches/on-for-next/0012-btrfs-do-not-overwrite-good-data-without-a-checksum-.patch), fstest 383
- **Result in the VM:** good blocks overwritten in 13 of 13 runs (raid1, raid10, raid5 and raid6 3 times each, raid1c3 once) → 0 of 13. fstest 383: fails in 3 of 3 runs → passes in 3 of 3. raid1c4 was not tested. Price: if a whole disk is dead, each block costs one more failed read, 256 MiB from it: raid1 about 340 → 480 ms, raid5 about 700 → 750 ms

[Issue 37](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/37)
