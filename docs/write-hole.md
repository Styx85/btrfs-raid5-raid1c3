# Write hole: status

As of 28 December 2026. This is row 1 of the [error table](../README.md#problems-ideas-and-results).

**The bug:** a power cut during a small write to raid5 or raid6 leaves data and parity out of
sync. If a disk is missing later, old files that were never touched are rebuilt from the wrong
parity and are lost.

**The short version:** a prototype without a new disk format closes the hole in the tests, in the
VM and on real disks. It is slow with small synced writes, and it still has gaps. It is **not
ready for real data**.

| Question | State |
|---|---|
| Does the bug happen on real disks? | yes, after 11 of 30 simulated power cuts, [details](#tests-on-real-disks) |
| Does the prototype help? | yes, 0 of 30 on real disks, 0 of 220 (raid5) and 0 of 168 (raid6) cases in the VM, 0 of 84 power cuts with databases and machine images |
| What does it cost? | about 46 % fewer small synced files and 29 % fewer SQLite transactions in the same time, scrub takes 3.2 times as long, [details](#what-it-costs) |
| Does it still have gaps? | yes, [see below](#known-gaps). A newer version closes the gap on a nearly full pool in the first tests, [see here](#new-version-for-the-nearly-full-pool) |
| Is there a faster way? | [an idea](#plan) is checked on paper, not built yet |

## State on 28 December 2026

**On hold.** There is a new version with 12 patches (about 2000 new lines) on for-next `9d98a7d1e527`. It was offered to the btrfs
developers as an RFC and declined, so it will not be sent to the list. **The code is here as an
[untested draft](../experimental/write-hole-next/README.md):** the last fixes are not reviewed, and most tests with them are missing.
"The patch file" further down means the [old prototype](../experimental/write-hole-prototype.patch), with the gaps below.

### Why the first prototype is not enough

| Problem of the first prototype | Next version |
|---|---|
| [No protection on a nearly full pool](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/1) | "no space" instead of unprotected writes |
| [Free space is counted wrong](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/2), so metadata can run out of space | reserves full stripes, does not count space it can't use |
| [First chunk after a conversion is not protected](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/3) | fixed |
| [Direct writes during a conversion are not protected](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/4) | fixed, final state not tested yet |
| [New files are lost after an incomplete conversion](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/5), also without the prototype | free space is counted per profile |
| [Balance can fail on a completely full raid6 pool](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/6) | better, **not solved** |
| [Small synced writes and scrub are slow](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/7) | **not solved** |

What has to be done before the next version can be trusted: [missing tests and review](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/8).

**What is new:** no writes in place on RAID5/6 any more (`nodatacow` and preallocated files use copy on write there, direct writes are
buffered), free space is counted per profile, one empty data chunk is kept for balance and given back if a scrub or replace needs it.

The versions k, l and m only differ in fixes from the reviews. m is the last one, and the one in this repository.

| Test | Base | New version |
|---|---|---|
| Power cut and missing disk, raid5: cases with lost files | 4 of 24 in each of 3 runs | 0 of 24 in each run (3 with k, 1 with l) |
| Power cut and missing disks, raid6: cases with lost files | 24 of 96 in each of 3 runs | 0 of 96 in each run (3 with k, 1 with l) |
| fstest for the write hole | fails in 3 of 3 runs | passes in 3 of 3 (k) |
| Replace with many fill levels, raid5 and raid6 | – | all fine (k and l, m only raid5) |
| Power cut during a replace | 0 files lost in 2 runs | 0 files lost in 6 runs. **This test shows no difference**, only that nothing got worse |
| Full raid6 pool | – | no damaged file (k, l). One replace and one balance failed with "no space", as in all 16 runs on the base |
| 187 fstests | – | k: 165 pass, 19 skipped, btrfs/261 fails, 2 without a result as the test disks were too small. The fix for btrfs/261 is not tested yet |

**Not done with version m:** the power cut tests, a full pool, fstests, the memory checker, speed measurements and real disks.

**Limits that will stay:**

- Only data is protected. Metadata belongs on raid1c3.
- Each extent uses at least one full stripe, so small files need much more space until a balance packs them.
- "No space" comes earlier than today. On a completely full pool even balance can fail until something is deleted.
- `nodatacow` has no advantage on RAID5/6 any more, and `fallocate` does not guarantee space.
- An older kernel writes into half used stripes again.
- Not tested on a full pool with the experimental remap tree. Zoned devices are not changed.

## The idea

Never put new data next to committed data in the same full stripe. Then a power cut can only
damage parity that no old file needs. This is not our idea: [Zygo Blaxell described it in
2016](https://lore.kernel.org/linux-btrfs/20160624163929.GE14667@hungrycats.org). We found no patch
for it in the archive. Other proposals and the objections: [background](background.md#proposals-to-close-the-write-hole).
Details of the code: [design](write-hole-design.md).

## Known gaps

| Gap | When | State |
|---|---|---|
| **Direct writes during a conversion** | a direct write is already running when a balance starts to convert the data to raid5/6 | **confirmed in the VM** only for data converted from `single`, with `nodatacow` and with pauses built into the kernel: loss in 8 of 60 checks (raid5) and 39 of 240 (raid6). With a small fix 0 of 60 and 0 of 240. Without the pauses 0 of 50 so far. **From raid1 it happens too**, also with these pauses, but it takes a single write of more than 256 MiB: loss in 6 of 40 checks (raid5) and 31 of 160 (raid6) with `nodatacow`, 3 of 20 (raid5) with checksums. With the fix 0 of 40, 0 of 160 and 0 of 20. The fix is not in the patch file yet |
| **First chunk after a conversion** | data was converted to raid5/6 and the pool was not mounted again since then. btrfs then uses a wrong stripe length for the first raid5/6 chunk, so small files share full stripes there | **confirmed in the VM**, without any changes to the timing: raid1 converted to raid5 under write load, then a power cut and a missing disk: files lost in 4 of 18 checks with raid5 in each of 3 runs, and in 26 of 84 with raid6 (one run, up to two disks missing). That is no better than the unpatched base (4 of 18 in each of 3 runs, and 22 of 84). It also happens without writes during the balance (4 of 18, one run). btrfs reported all of them as errors, no wrong content. Gone after a new mount (raid5). **With a small fix 0 of 18 in each of 3 runs, and 0 of 84.** The fix is not in the patch file yet |
| **Full pool** | no completely free full stripe is left | **confirmed**, [see below](#nearly-full-pool). Either "no space" although much is free, or new data shares a full stripe again, unprotected, with a warning in the kernel log |
| **Conversion stopped by "no space"** | a conversion from raid1 to raid5 stops because the pool is full, then writing goes on | **confirmed in the VM, same as on the unpatched base**: btrfs accepts new files although it has no room for them in the new profile, and they are lost later. An old btrfs problem. The cause was [described by Nguyen Ngoc Thang](https://lore.kernel.org/linux-btrfs/20261220152139.129510-1-ngocthang2710.1999@gmail.com/) on 20 December 2026 with a test patch. We have a tested series for it, see [row 24](../README.md#problems-ideas-and-results) |

The first two and the last one only matter if an existing pool is converted. All results below are from pools
that were created with raid5 or raid6.

## Plan

1. The two fixes above are built, 44 write hole runs with them had no loss.
2. Full pool: [built, first results](#new-version-for-the-nearly-full-pool). The write hole
   tests and the memory checker are done. Next: little metadata space, databases on a nearly full pool, the mount time, an
   independent review, then update the patch file.
   Later: clean up automatically before space runs out.
3. Speed: write small data to a mirror (raid1 or raid1c3) first and move it to raid5/6 later, in
   complete full stripes. This does not need a new disk format either. Proposed by [Goffredo
   Baroncelli in 2016](https://lore.kernel.org/linux-btrfs/e6042e5a-d283-f66e-9d08-6028c9ba1946@libero.it)
   and others since then, bcachefs works in a similar way. So far only read from the code. The hard
   part is a pool that is nearly full.

## Nearly full pool

In 2022 Qu Wenruo [objected](https://lore.kernel.org/linux-btrfs/928e46e3-51d2-4d7a-583a-5440f415671e@gmx.com)
that an allocator like this one fails with "no space" where btrfs works today, and posted a test: fill
the pool with 64K files, delete every second one, write 4 MiB. We ran it with disks of 400 MB, prototype
with the two fixes from above, one run per case if not noted otherwise.

**His test as posted: the last write works, but far fewer small files fit.**

| Pool | Files until full, base | Files until full, prototype | Last write, prototype |
|---|---|---|---|
| raid5, 3 disks | 11,230 | 5,616 | works, protected |
| raid5, 4 disks | 16,203 | 5,402 | works, protected |
| raid6, 4 disks | 10,802 | 5,402 | works, protected |
| raid5, 3 disks of 1 GB | 24,288 | 12,144 | works, protected |

It works because the prototype gives each of these files its own full stripe, so deleting them frees
complete stripes. A balance between deleting and writing changed nothing about that.

**The state he describes: he is right.** For this we packed the files with a balance first and then
deleted every second one. A pool written by an old kernel should look similar.

| Pool | Last write of 4 MiB, base | Last write of 4 MiB, prototype (2 runs) |
|---|---|---|
| raid5, 3 disks | works | **fails after 2.5 MiB with "no space"**, although about 350 MiB are free |
| raid5, 4 disks | works | works, but only because a few free full stripes were left |
| raid6, 4 disks | works | works, for the same reason |

So here the prototype is worse than btrfs today. A balance before the write did not help on raid5 with
3 disks: it needs free full stripes itself. Cleaning up would have to start earlier.

After a new mount the same raid5 pool accepts another 140 MiB, but **without protection** and with a
warning. The free space in half used stripes is only counted once btrfs has read the chunk again. This
difference is a flaw of the prototype.

## New version for the nearly full pool

**Results of an older state of the new version, from 23 December.** It reports "no space" when no free full
stripe is left, already when a program writes, and never shares a stripe with committed data. It keeps a small reserve
so that a balance can still clean up. The mount option `raid56_share_stripes` brings the unprotected writes back.

Power cut on a nearly full pool, cases in which old files were lost. **3 runs per number with different seeds, all 24 runs
valid**, 23 December 2026:

| Pool | Base | Prototype in the patch file, with the two fixes | New version | New version with `raid56_share_stripes` |
|---|---|---|---|---|
| raid5, 3 disks, one missing | 12 of 18 in each run | 12 of 18 in each run | **0 of 18 in each run** | 12 of 18 in each run |
| raid6, 4 disks, up to two missing | 48 of 84 in each run | 48 of 84 in each run | **0 of 84 in each run** | 48 of 84 in each run |

- So the prototype in the patch file does **not** protect a nearly full pool, and neither does the mount option.
- The price: the new version took 34 to 39 of 100 new files on raid5 and 40 to 56 of 120 on raid6, then "no space". The
  others took all of them, partly at the expense of old files.
- **It is "full" much earlier on these small test pools:** about 267 of 504 MiB in the data chunks were used on raid5 and 215 of 542 MiB on
  raid6, the base got to 428 and 468 MiB with the same test. Most of the difference is the reserve, one empty data chunk (160 and
  256 MiB here). It does not grow with the pool, on large disks it is a few GiB. Another 61 to 71 MiB were free space in
  half used stripes, which only a balance gives back. That part can grow with the number of small files.
- **All earlier tests repeated with the new version:** 44 of 44 runs without any loss (write hole raid5 and raid6, SQLite, PostgreSQL,
  a virtual machine image, a crash during a balance). 16 runs with a memory checker (KASAN) and Lockdep, no message.
- Two rounds of review found errors in earlier versions, among them three ways to lose data that had already been accepted. They were
  reproduced and fixed. The newest version has not been reviewed yet.
- **Known problem: balance on a completely full raid6 pool fails with "No space left on device"** in 3 of 3 runs with the new version
  and also with the old prototype, 0 of 3 on the base. No data was damaged. raid5 was fine in 3 of 3. The reserve did not help
  here, the cause is being investigated. Until then it is not certain that balance can always give the space back on raid6.
- Still open: replace on a completely full pool (in this test it already failed to start on all kernels, also on the base), and
  pools with mixed data and metadata chunks, which are not protected.

## Tests in the VM

[`experimental/write-hole-prototype.patch`](../experimental/write-hole-prototype.patch)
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

## Tests on real disks

22 December 2026. Three old hard disks of different sizes, passed through to a VM, data raid5
and metadata raid1c3. 30 simulated power cuts per kernel, all of them valid. "With prototype"
also contains the patches 0001 to 0010, "without" is plain btrfs:

| | Without prototype | With prototype |
|---|---|---|
| **Power cuts with damage** | **11 of 30** | **0 of 30** |
| SQLite database damaged or not readable | 6 | 0 |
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
- The prototype writes less in the same time (see below). With the same rate of damage per
  new file or transaction, 6 to 8 of its 30 rounds would still have been hit.
- 0 of 30 is not a proof. The true rate could still be up to about 10 % per power cut. The
  rounds are not fully independent either: three fills per kernel, always with the same seed.
- The disks kept their power and their write cache. Missing flushes would not show up here.
- Not covered: raid6, `nodatacow`, a nearly full pool, a pool converted from raid1.

An earlier run with 6 power cuts per kernel and about 14 GB of mixed files (music, movies,
documents) in the pool: 1 of 6 with damage without the prototype (one new file), 0 of 6 with
it. After the last power cut all 13,068 mixed files were correct with both kernels. This run
says less, because part of the mixed files was on two disks only, and btrfs treats such raid5
chunks like raid1.

## What it costs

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
[idea 1](speed-up-ideas.md#1-small-writes-read-only-what-the-new-parity-needs)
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
  and it would help the scrub too (see [the plan](#plan)). Neither is built.

## Balance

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

## Limits

What it can not do yet, besides the [known gaps](#known-gaps):

- **Small files need a lot of space until the next balance**, at least one full
  stripe each (128K with 3 disks, 192K with 4). About 66 MiB of small files
  blocked another 184 MiB with 3 disks. Data can use up all unallocated space
  long before the pool is full, and then metadata may run out of space.
- **On a full pool the old way comes back** (patch file, not the [new version](#new-version-for-the-nearly-full-pool)). If no free full stripe is left, new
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
- Not tested: long run times. On the real disks the pool was created again after ten
  power cuts at the latest.
