# Speed-ups

[Overview](../README.md) · [All errors](errors.md)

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

1. [Do not repair data reads in rmw_workers](../patches/speed-ups/0001-btrfs-raid56-do-not-repair-data-reads-in-rmw_work.patch): fixes a hang. Version 1
   added it for raid5 metadata, for raid6 it is an old bug of the base.
   [Reviewed by Qu Wenruo](https://lore.kernel.org/linux-btrfs/5c123c74-378e-4485-b0c1-8c95d2b68df9@suse.com/) on 23 December 2026.
2. [Only rebuild the vertical stripes covered by the read](../patches/speed-ups/0002-btrfs-raid56-only-rebuild-the-vertical-stripes-co.patch): reads less, idea 2, suggested by Qu Wenruo.
   [Reviewed by Qu Wenruo](https://lore.kernel.org/linux-btrfs/f22d5c8d-612c-4c2d-84c1-98b635ee9451@suse.com/) on 23 December 2026.
3. [Retry the failed mirror for each block](../patches/speed-ups/0003-btrfs-retry-the-failed-mirror-for-each-block-in-t.patch): new in version 3, a bug fix for the read repair,
   also for raid1 and raid10. If one bad block fails a whole read, the repair never tried that disk again for the other blocks.
   With a different unreadable block on each copy, 383 of 384 direct 64K reads failed although a good copy of every block was there. With the patch none fails.
4. [Rebuild reads from a missing device in one go](../patches/speed-ups/0004-btrfs-raid56-rebuild-reads-from-a-missing-device-.patch): the patch of version 1, reads in larger pieces.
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
read only what it needs. That is our [idea 2](speed-up-ideas.md#2-repair-read-only-the-rows-that-are-needed). Both ways compared on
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

## Ideas

**The numbered ideas are only read from the code or calculated, unless the table says "measured".** Idea 1 together with
the write hole prototype is measured [here](write-hole.md#what-it-costs).
Only the first row, without a number, is a finished patch, its numbers are measured (see above). "Risk"
means the risk for the data if the change has a bug. "Planned" means that we want to
look at it and measure first, not that there will be a patch. "Testing" means
that a first version of a patch exists, for some only to measure if it helps. The numbers link to the
[details](speed-up-ideas.md) with the code, the objections and the mailing list.

| # | Idea | When it helps | Expected gain | Risk for the data | Status |
|---|---|---|---|---|---|
| – | Reading with a missing disk: rebuild the range in one go | only with a missing disk | 75 to 88 % less to read (measured in a VM) | low, only reads | [accepted](https://github.com/btrfs/linux/commit/754436863abe), [version 3 as sent](https://lore.kernel.org/linux-btrfs/20261224100735.564359-1-caberliner@gmail.com/) |
| [1](speed-up-ideas.md#1-small-writes-read-only-what-the-new-parity-needs) | Small writes: read only what the new parity needs | normal use | one to two thirds less to read per small write (measured in the VM, [details](speed-up-ideas.md#1-small-writes-read-only-what-the-new-parity-needs)) | medium, write path | testing |
| [2](speed-up-ideas.md#2-repair-read-only-the-rows-that-are-needed) | Repair: read only the rows that are needed | only with errors or a missing disk | 88 % less to read, same number of requests (measured, [see above](speed-ups.md)) | low to medium | [accepted](https://github.com/btrfs/linux/commit/754436863abe), [version 3 as sent](https://lore.kernel.org/linux-btrfs/20261224100735.564359-1-caberliner@gmail.com/), [reviewed by Qu Wenruo](https://lore.kernel.org/linux-btrfs/f22d5c8d-612c-4c2d-84c1-98b635ee9451@suse.com/) |
| [3](speed-up-ideas.md#3-more-raid56-work-at-the-same-time) | More raid5/6 work at the same time | normal use, many small writes | time, not amount (guess) | low | testing |
| [4](speed-up-ideas.md#4-scrub-one-disk-after-the-other) | Scrub one disk after the other | scrub | fewer head movements, same amount (guess) | none | planned |
| [5](speed-up-ideas.md#5-repair-neighbouring-blocks-together) | Repair neighbouring blocks together | only with errors | 6,300 instead of 70,000 requests for 400 MiB with a missing disk (measured in the VM) | medium | measured, not planned: more code than the patch above |
| [6](speed-up-ideas.md#6-scrub-several-parity-rows-at-once) | Scrub several parity rows at once | scrub, replace | less waiting and fewer head movements (guess) | medium | testing |
| [7](speed-up-ideas.md#7-scrub-the-whole-filesystem-read-each-block-once) | Scrub the whole filesystem, read each block once | scrub | 40 % less to read (calculated) | medium to high | planned (measure only) |
| [8](speed-up-ideas.md#8-collect-compressed-writes) | Collect compressed writes | normal use with compression | parity written less often (guess, maybe small) | low | testing |
| [9](speed-up-ideas.md#9-small-writes-read-only-the-rows-that-change) | Small writes: read only the rows that change | normal use, very small writes | much less to read, but no caching (calculated) | medium | testing |
| [10](speed-up-ideas.md#10-adjustable-stripe-cache) | Adjustable stripe cache | normal use | depends on the load (guess) | low | testing |
| [11](speed-up-ideas.md#11-read-metadata-from-all-mirrors-in-turn) | Read metadata from all mirrors in turn | normal use | probably small (guess) | low | planned |
| [12](speed-up-ideas.md#12-hold-back-partial-stripes-for-a-moment) | Hold back partial stripes for a moment | normal use | unclear | low to medium | testing |
| [13](speed-up-ideas.md#13-calculate-the-parity-from-old-and-new-data) | Calculate the parity from old and new data | normal use, raid5 with 5 or more disks | none with 3 disks, compared with 1 | high | **rejected by us: too risky** |
