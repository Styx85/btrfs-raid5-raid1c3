# Test results

[Overview](../README.md) · [All errors](errors.md)

The results of single errors are in [the error list](errors.md), the ones of the [write hole patches](write-hole.md) on their own page.

## Final test series in the VM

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

## Disk replacement on real disks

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

## "No space" on real disks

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

## Notes on row 15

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

## Under investigation

Errors we ran into while testing. They happen on the unpatched base, but the cause
is not proven, there is no fix yet and they are not reported to the mailing list as bugs of their own yet.
If you know one of them or have an idea, please open an issue.

| Row | What happens | Runs that hang on the base | Next step |
|---|---|---|---|
| [17](test-results.md#notes-on-row-17) | A replace of a missing disk hangs at the end while files are read and written | 6 of 8 (raid5), 1 more with raid6 | Let it hang again with a longer time limit and check if rebuilds wait in the queue |
| [18](test-results.md#notes-on-row-18) | Writing with two missing disks hangs, raid6 metadata | 3 of 5 | The same, and compare with raid1c3 metadata |

**Update, 28 December 2026, row 17:** the cause is found. A write that the replace waits for has to read checksums first, and this read
waits for the end of the replace. The patch is part of [the series by Torstein Eide](torstein-series.md), patch 7 of version 4, and [here](../patches/replace-hang/0001-btrfs-dev-replace-block-data-bios-first-when-switchi.patch)
in a form that applies alone on `754436863abe` and `9d98a7d1e527`. An independent review found no new bug in it, but one case that can still hang:
many read repairs at the same time. 
Comparison on 28 December 2026, raid5 on 3 small disks, files are written and read all the time, up to 3 replaces per run. All with the patch for row 27:

| | Runs that hang |
|---|---|
| Without the patch | 6 of 11 (one more run never got to the end of a replace, "no space") |
| With the patch, and patches 1 and 4 by Torstein Eide | **0 of 12** |

Chance alone would give such a difference in about 1 of 200 cases. The two other patches do not change this code, but the patch was not run without them.
On the base without any patch, 1 of 1 run on small disks and 0 of 3 on larger disks hang, so the bug is not caused by the patch for row 27.
All 9 hangs of that day, also 2 of 3 on larger disks with the patch for row 27, are the same deadlock: a write for a RAID5 stripe has to read checksums,
this read waits for the end of the replace, and the replace waits for the write. The patch was not run on the larger disks.

For each of them the kernel printed in one run where it was stuck: all workers of the
`btrfs-rmw` queue were blocked. All runs were done in a VM with 2 CPUs, where only 4 of
these workers run at a time. More CPUs were not tested.

## Notes on row 17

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

## Notes on row 18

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
