# Speed-up ideas for raid5/6

> **Only ideas 1, 2 and 5 are measured so far.** Everything else was read from the code or calculated
> from it on 22 December 2026 (btrfs for-next at `fbedd949320`, the same base as in the
> README). All gains in time are guesses. No idea has a finished patch. For 1, 2, 3,
> 5, 6, 8, 9, 10 and 12 there is a first version for tests.

The one finished speed-up, [reading with a missing disk](../README.md#speed-ups), is not
part of this list.

- The examples use 3 disks, data `raid5`, metadata `raid1c3`, 4K blocks and 64K per disk
  in a full stripe, unless noted otherwise.
- **Calculated** means: the amount of data, taken from the code. **Guess** means: a
  conclusion, not checked by a test.
- **Risk** means the risk for the data if the change has a bug.
- **Mailing list:** searched in a copy of the linux-btrfs archive up to 21 December 2026,
  all subjects, but the texts only for certain words. "None found" does not mean that
  there is nothing.
- **Status "planned"** means that we want to look at it and measure first. It does not
  mean that there will be a patch. **"Testing"** means that a first version of a patch
  exists, for some only to measure if it helps.

The table with all ideas, the expected gain, the risk and the status is in the
[README](../README.md#ideas). Here are the details, with the same numbers.

## 1. Small writes: read only what the new parity needs

*Effort: small to medium.*

If only a part of a full stripe is written, `rmw_read_wait_recover()` in `raid56.c` reads
all blocks of all disks. The new parity only needs the data blocks that are not being
overwritten. The old parity and the old content of the overwritten blocks are only used
for a repair. The idea: read those two only if a checksum does not match, a read fails or
a data disk is missing, and then repair as today.

Calculated, per write that is not in the stripe cache:

| Write | Read today | Read with the idea |
|---|---|---|
| raid5, 3 disks, one whole 64K strip | 192K | 64K |
| raid5, 3 disks, 4K | 192K | 124K |
| raid6, 4 disks, 4K | 256K | 124K |

**Measured** (VM, virtual disks limited to 120 requests and 150 MB per second, median):

| Small writes | Base | With idea 1 |
|---|---|---|
| raid5, 3 disks, scattered 4K | 34.9 MB read, 2.7 s | 23.2 MB, 2.1 s |
| raid5, 3 disks, 64K | 34.2 MB, 2.6 s | 11.4 MB, 1.6 s |
| raid5, 3 disks, many small files | 39.0 MB, 6.8 s | 14.8 MB, 6.1 s |
| raid6, 4 disks, scattered 4K | 46.5 MB, 2.8 s | 23.2 MB, 2.0 s |
| raid6, 4 disks, 64K | 45.5 MB, 2.8 s | 11.4 MB, 1.6 s |

The amount written and large files do not change. On very fast disks (RAM) 64K writes were slightly slower, 222 instead of
206 ms. The safety tests with damaged blocks are not finished: with checksums the same result as the base in all 60 runs,
without checksums still open.

**Objection:** Qu Wenruo added the full read [in November 2022](https://lore.kernel.org/linux-btrfs/b4ccc08e1001268298a740b818a80aa7911aa76c.1668384746.git.wqu@suse.com/)
on purpose, because safe data is more important than speed. The idea keeps his checksum
test of the data that is read and used. David Sterba [asked for numbers](https://lore.kernel.org/linux-btrfs/20221025134824.GK5824@twin.jikos.cz/)
back then, Qu Wenruo [did not have enough disks for a real test](https://lore.kernel.org/linux-btrfs/a9310323-f19e-258a-5dac-88a40e50ce06@gmx.com/).
We found no later measurement.

The risky part is the rare way "error found, read the rest". It has to be tested on
purpose. This part of the code (the read-modify-write path) was fixed several times in 2026
([July](https://lore.kernel.org/linux-btrfs/757cd3e5422b7a880fc853a32037a031e189149c.1783846776.git.wqu@suse.com/),
[September](https://lore.kernel.org/linux-btrfs/4ee4d3cf8971d35eb863407808c896d6120bcc59.1790758765.git.wqu@suse.com/),
[October](https://lore.kernel.org/linux-btrfs/cover.1793168898.git.wqu@suse.com/)).

## 2. Repair: read only the rows that are needed

*Effort: small.*

`btrfs_check_read_bio()` in `bio.c` repairs each bad 4K block on its own. Each repair ends
in `recover_rbio()` in `raid56.c`, which reads the full stripe except for the block it
looks for. The rows that were asked for are already known (`dbitmap`). The idea: read and
calculate only those. For 64K of bad data in one piece this would be 16 × 8K instead of
16 × 188K (calculated).

Only reads are affected, and the checksum is tested afterwards. Without checksums
(`nodatasum`) a mistake would stay unnoticed.

**Measured:** 88 % less to read with a missing disk, and fewer unreadable blocks, see
[Speed-ups](../README.md#speed-ups) and row 19 of the [error table](../README.md#problems-ideas-and-results). Without
checksums there is a limit: today the needless reads can hit an error, and the file is reported as unreadable. With the idea it is
rebuilt, and if the parity is stale, the content is wrong.

**Qu Wenruo [suggested the same](https://lore.kernel.org/linux-btrfs/1d82bd5d-0556-4600-bd24-7cc1cc60f771@gmx.com/)** on 23 December 2026.
Our patch was [sent](https://lore.kernel.org/linux-btrfs/20261223201201.1496716-1-caberliner@gmail.com/) the same day and [reviewed by Qu Wenruo](https://lore.kernel.org/linux-btrfs/f22d5c8d-612c-4c2d-84c1-98b635ee9451@suse.com/) on 23 December 2026. [Version 3](https://lore.kernel.org/linux-btrfs/20261224100735.564359-1-caberliner@gmail.com/) of the series with this patch unchanged was sent on 24 December 2026. It is not merged yet.

## 3. More raid5/6 work at the same time

*Effort: very small.*

By default the work queue `btrfs-rmw` runs at most 8 jobs at once, on small computers
"number of CPUs + 2" (`disk-io.c`). Each job waits for its disks. The mount option
`thread_pool=N` changes this limit, but only at the first mount: `remount,thread_pool=N`
does not change this queue (`btrfs_resize_thread_pool()` in `super.c`). The idea: a higher
limit of its own for this queue, and fix the remount.

It needs more memory, and other reads and writes may wait longer. In 2017 Liu Bo wanted to
[remove such limits everywhere](https://lore.kernel.org/linux-btrfs/20171030171440.27044-3-bo.li.liu@oracle.com/).
[Qu Wenruo](https://lore.kernel.org/linux-btrfs/94b02faa-8072-946e-3116-9348f683bc32@gmx.com/)
and [Nikolay Borisov](https://lore.kernel.org/linux-btrfs/44152d4a-9dee-c183-58a1-2ba3812f78fe@suse.com/)
liked the direction and asked for numbers. We found no later version.

## 4. Scrub one disk after the other

*Effort: no patch needed.*

`btrfs scrub start <mountpoint>` checks all disks at the same time. With raid5 each of
these runs also reads from the other disks to check the parity
(`scrub_raid56_parity_stripe()` in `scrub.c`), so they probably disturb each other. The
idea: run `btrfs scrub start -B <device>` for one disk after the other. No code change.

Zygo Blaxell [suggested this in 2020](https://lore.kernel.org/linux-btrfs/20200627022116.GR10769@hungrycats.org/),
Qu Wenruo [asked in the same direction in 2019](https://lore.kernel.org/linux-btrfs/2b0e5191-740f-0530-4825-0b0b6b653efb@gmx.com/).
It can also take longer, as only one disk works while the data is checked.

## 5. Repair neighbouring blocks together

*Effort: medium.*

`repair_one_sector()` in `bio.c` sends one request per bad 4K block, and
`rbio_can_merge()` in `raid56.c` does not merge rebuilds. The idea: ask for neighbouring
bad blocks together, and one by one only if that fails. It fits together with 2.

It would change the repair of all profiles. Qu Wenruo collected bad blocks in
[a series in 2022](https://lore.kernel.org/linux-btrfs/cover.1651559986.git.wqu@suse.com/).
The discussion was mostly about [the memory for that list](https://lore.kernel.org/linux-btrfs/20220512171629.GT18596@twin.jikos.cz/).
Christoph Hellwig [announced a way that needs no such record](https://lore.kernel.org/linux-btrfs/Yn40Fkhz0jyef1ow@infradead.org/).
Today the blocks are repaired one by one, probably since
[his rework in 2023](https://lore.kernel.org/linux-btrfs/20230121065031.1139353-11-hch@lst.de/).

## 6. Scrub several parity rows at once

*Effort: medium.*

Scrub reads data in groups, but the parity one full stripe at a time:
`scrub_raid56_parity_stripe()` reads the data and waits, then
`scrub_raid56_cached_parity()` waits for the parity. A replace uses the same way. The idea:
prepare and read several of them at once. The amount of data stays the same.

This code also writes parity, so a bug would be serious. Some of our own fixes change the
same place. A [faster scrub from 2023](https://lore.kernel.org/linux-btrfs/cover.1691044274.git.wqu@suse.com/)
by Qu Wenruo was about the data part. In 2024 he [wrote](https://lore.kernel.org/linux-btrfs/d6907ccb-70cd-4066-9bf7-2ead902f0974@gmx.com/)
that the parity part is still slow. No version for the parity found.

## 7. Scrub the whole filesystem, read each block once

*Effort: very large.*

Scrub runs per disk. With 3 disks and raid5 it reads 5 strips for each full stripe, 3
would be enough. With raid6 and 4 disks it reads 10, 4 would be enough (calculated for a
pool without errors, `scrub.c` and `scrub_assemble_read_bios()` in `raid56.c`).

Qu Wenruo has written patches for this: a [first version in 2022](https://lore.kernel.org/linux-btrfs/cover.1662191784.git.wqu@suse.com/)
without raid5/6, an [RFC in June 2023](https://lore.kernel.org/linux-btrfs/cover.1686977659.git.wqu@suse.com/)
and [14 patches with raid5/6 in July 2023](https://lore.kernel.org/linux-btrfs/cover.1688368617.git.wqu@suse.com/).
David Sterba [wanted a slowdown of scrub fixed first](https://lore.kernel.org/linux-btrfs/20230713121434.GV30916@twin.jikos.cz/).
In December 2024 Qu Wenruo wrote that this way
[does not fit other profiles well](https://lore.kernel.org/linux-btrfs/d6907ccb-70cd-4066-9bf7-2ead902f0974@gmx.com/),
because it can not skip large empty areas, and that
[the work is paused and he wants to continue it](https://lore.kernel.org/linux-btrfs/0b9036d3-df7f-42d4-beb9-cdcf903e9f1b@gmx.com/).
No newer version found. We do not plan a patch of our own for this.

## 8. Collect compressed writes

*Effort: very small.*

`raid56_parity_write()` only collects partial stripes if the caller asks for it
(`blk_start_plug()`). `submit_compressed_extents()` in `inode.c` does not, so each
compressed piece is started at once. The idea: collect them around that loop, about two
lines.

The gain may be small: later pieces can already join while the first one is still reading,
and the collecting ends as soon as the thread sleeps. No proposal found. Similar and
merged: collecting during `fsync`, [Liu Bo 2017](https://lore.kernel.org/linux-btrfs/20171115231028.474-1-bo.li.liu@oracle.com/).

## 9. Small writes: read only the rows that change

*Effort: medium.*

`rmw_read_wait_recover()` reads all 16 rows of a full stripe, but only the changed rows are
written. For a 4K write with 3 disks 4K instead of 192K would be enough (calculated,
together with 1). On hard disks the number of reads counts more than the amount, so the
gain in time is probably small.

**Drawback:** the full stripe can not go into the stripe cache then. Many small writes in a
row could become slower. Errors in the other rows would be noticed later. On the other
hand, a write would no longer fail because of a broken row that it does not touch, see the
[lost writes reported by Zygo Blaxell in 2024](https://lore.kernel.org/linux-btrfs/ZlqUe+U9hJ87jJiq@hungrycats.org/).
The objection from 1 applies here too.

## 10. Adjustable stripe cache

*Effort: small.*

The cache for full stripes has a fixed size of 1024 (`RBIO_CACHE_SIZE` in `raid56.c`), with
3 disks about 192 MiB. More could help with many scattered small writes, for example
databases, but needs more memory. No proposal found.

## 11. Read metadata from all mirrors in turn

*Effort: exists, only in experimental kernels.*

`find_live_mirror()` in `volumes.c` picks the copy by the process ID, so a process always
reads a block group from the same copy. Reading in turn exists already, but only with
`CONFIG_BTRFS_EXPERIMENTAL`. Here it only helps for the metadata, raid5 data has no copies.

Proposals: [Timofey Titovets 2018](https://lore.kernel.org/linux-btrfs/20180925183841.26936-1-nefelim4ag@gmail.com/),
[Michal Rostecki 2021](https://lore.kernel.org/linux-btrfs/20210209203041.21493-1-mrostecki@suse.de/)
and [Anand Jain 2021](https://lore.kernel.org/linux-btrfs/cover.1611114341.git.anand.jain@oracle.com/).
**Objection** to the last one: David Sterba [did not trust the average response time](https://lore.kernel.org/linux-btrfs/20210121175243.GF6430@twin.jikos.cz/)
it is based on, and in a test by Anand Jain the old way was
[about 25 % faster](https://lore.kernel.org/linux-btrfs/9f406301-c16a-72a5-4ff3-d3bda127895e@oracle.com/)
with equal disks.

## 12. Hold back partial stripes for a moment

*Effort: medium.*

Partial stripes are started as soon as the collecting ends (`raid_unplug()` in `raid56.c`).
A short wait could give more full stripes, but it delays each `fsync`, and often nothing
follows. It is probably better to place small files together when space is allocated. Zygo
Blaxell [mentioned that in 2024](https://lore.kernel.org/linux-btrfs/ZouGYZWkKM_W4hby@hungrycats.org/).
This belongs to the work on the [write hole](write-hole-design.md).

## 13. Calculate the parity from old and new data

*Effort: large.*

**Rejected by us: too risky.** This is our own decision, not one of the btrfs developers.

The idea: read only the old data and the old parity, and put the difference into the
parity.

- It only works if the old parity is correct. If it is not, the new parity takes over the
  error. Wrong old parity does happen, see row 2 of the [error table](../README.md#problems-ideas-and-results).
- It goes around the check of the whole full stripe that was
  [added in 2022](https://lore.kernel.org/linux-btrfs/b4ccc08e1001268298a740b818a80aa7911aa76c.1668384746.git.wqu@suse.com/).
- Compared with idea 1 it saves no reads with fewer than 5 disks (raid5). To write one
  strip it always reads 2 strips. Idea 1 reads 1 with 3 disks, 2 with 4 disks and 3 with
  5 disks.
