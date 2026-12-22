# Write hole, variant A

Results, costs and known gaps: [write hole status](write-hole.md).

State: **prototype in the VM**, see `experimental/write-hole-prototype.patch`. Scope: data RAID5/6 block groups,
not zoned, metadata not on RAID5/6.

An independent review found gaps in the sharing part below: a fast fsync logs an
extent before the ordered extent is finished, direct I/O splits ordered extents,
and balance can put `nodatacow` extents next to other files. So the prototype
starts simpler:

1. Every data extent gets whole full stripes for itself, nothing is shared.
2. No writes in place on RAID5/6 data, `nodatacow` and `fallocate` included.
3. Direct writes go through the page cache.

4. The unusable rest of a full stripe is counted as used
   (`bytes_stripe_unusable` in sysfs). Without this, a full pool accepted
   writes and dropped them later.
5. If no free full stripe is left, the extent shares one like before, with a
   warning (`bytes_stripe_shared` in sysfs). The alternative would be to lose
   data that was already accepted.
6. Balance packs: each copied extent is put right behind the last one, if the
   rest of that full stripe is still free. The position is forgotten before the
   files are switched to the copies, so nothing is added to a stripe that a
   file refers to.

A review of the prototype found no path that damages data, apart from the
fallback in 5, but these limits:

- The reservation only counts the size of the data, not the full stripes it
  needs. So data chunks can take all unallocated space early. Metadata may then
  run out of space, and scrub and balance can stop with "no space".
- On a full pool every extent tries all smaller sizes first. Writing gets slow.
- Compressed data needs at least one full stripe per 128K of input.

This wastes space with small files until the next balance. Sharing full stripes
for new files comes next.

The text below is the original design with sharing.

## Rule

> A file extent enters the fs tree or the log tree only when all writes to its
> full stripes are finished. After that, nothing is written to these full
> stripes until they are completely free again.

A power cut can then only damage parity of full stripes that hold no committed
data. No change of the disk format, no journal, no resync after a crash.

## Why "do not reuse old gaps" is not enough

1. A transaction commit does not wait for running data writes. File A can be
   committed while file B is still being written to the same full stripe.
2. fsync commits A through the log tree in the middle of a transaction.
3. Balance and fallocate reserve space first and write it in place later.

## Mechanism

**Allocation** (`btrfs_find_space_for_alloc()`), only for data RAID5/6:

- Each block group has at most one *open* full stripe: `{start, next, pending,
  sealed, waiters}`.
- If the extent fits into the rest of the open stripe, put it there.
- Otherwise seal the open stripe and search for completely free full stripes:
  start aligned, free up to the end of the last touched full stripe. The last
  one becomes the new open stripe if it is only partly used.
- So an extent shares at most one full stripe with others: its last or only one.
- The rest of a sealed stripe stays in the free space cache, but it can not be
  found any more, because only completely free full stripes are searched. It
  comes back when the last extent of the stripe has been deleted and unpinned.
- The cluster allocator is not used for these block groups.

**Completion:** `pending` counts extents that were allocated in the stripe and
whose I/O is not finished.

- When the I/O of an ordered extent is done, its stripe is sealed and `pending`
  is decremented. This happens in the bio completion path, not in the worker.
- If `pending` is not 0, the ordered extent is parked on `waiters` instead of
  being queued for `btrfs_finish_ordered_io()`. The last one queues them all.
- Workers never sleep for this. Commit and fsync need no extra hook, since both
  only see extents after `btrfs_finish_ordered_io()`.
- Extents that are freed again before they were written
  (`btrfs_free_reserved_extent()`) also decrement `pending`.

**In-place writers:**

- Balance: extents of the data relocation inode only share full stripes with
  each other. Nothing references them until all of them are written. Seal the
  stripe before the file pointers are switched.
- `fallocate` and `nodatacow`: never share a full stripe with other files. Other
  files are then safe, the file itself is **not protected**.

## Open points

1. **New dependency:** completing A now waits for the submission of B, another
   inode. Can the task that has to submit B ever wait for A (folio locks,
   extent locks, reflink, chunk allocation, reclaim)?
2. **Full pool:** free space in sealed stripes is counted as free. A buffered
   write can then pass the reservation and fail in writeback. Zoned btrfs has
   `zone_unusable` for the same problem, which could be the model. First
   version: ENOSPC, tests only with enough space.
3. **Space cost:** worst case one full stripe per fsync of a small file (128K
   with 3 disks). To be measured, also how much balance gets back.
4. Existing pools: old gaps are simply not used any more.
5. Degraded pool: a crash while a disk is missing. The rule does not depend on
   the disk being present, but it has to be tested.
6. Replace and scrub write to the same full stripes. Do they need anything?

## Test

Crash at many points while small files are written, for each missing disk.
Base: 36 of 54 cases with loss. Plus fsync, balance and delete/rewrite load.
