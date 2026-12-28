# Comparison with the patches by Torstein Eide

[Overview](../README.md) · [All errors](errors.md)

On 21 December 2026 Torstein Eide sent [a patch for row 2](https://lore.kernel.org/linux-btrfs/20261221-btrfs-raid56-replace-parity-v1-1-9563bb1bf000@gmail.com/).
It copies the free sectors of a full stripe, like 0003, and is much smaller.
We ported it to `fbedd949320` (the last hunk by hand) and ran the same VM tests
with seven kernels built from one tree with one configuration.
[`on-top-of-torstein/0001`](../patches/on-top-of-torstein/0001-btrfs-raid56-keep-the-replace-target-in-sync-with-P-.patch)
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
- To try it: `tests/replace-write-race.sh` and `tests/convert-then-replace.sh`, or the fstests [btrfs/371 and btrfs/372](patches-and-tests.md#test-cases-for-fstests).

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

**Version 4** (27 December 2026): in one VM run per kernel, 73 and 87 of about 1070 files could not be read on the base if one of the other
disks was missing after the replace, and none with version 4. Patches 1, 4 and 7 will be sent as a separate series, the RAID5/6 parts are on hold.
