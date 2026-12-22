# AGENTS.md

Guide and plan for coding agents (and humans) working on this repository.

## Goal

btrfs with data `raid5` and metadata `raid1c3` that keeps every committed file
through a power cut, one dead disk and a replace, in any order. Not zoned.

## Layout

- `README.md`: the problem table. It is the source of truth for status.
- `patches/`: one patch per problem, in order, on top of the base commit.
- `patches/speed-ups/`: patches that only make btrfs faster, not part of the series.
- `experimental/`: prototypes, on top of `patches/`. Not finished, known limits.
- `docs/background.md`: links to reports and proposals.
- `docs/write-hole.md`: status of the write hole prototype: results, costs, gaps, plan.
- `docs/interrupted-replace.md`: status of row 5 of the table.
- `docs/replace-cancel.md`: status of row 6 of the table.
- `docs/replace-hang-barrier.md`: status of row 10 of the table.
- `docs/replace-use-after-free.md`: status of row 11 of the table.
- `docs/metadata-single.md`: status of row 13 of the table.
- `docs/two-missing-disks.md`: status of row 3 of the table.
- `docs/write-hole-design.md`: design and state of the write hole prototype.
- `tests/`: stand-alone reproducers.

## Rules

- **VM first.** Never boot a test kernel on a machine with real data. Real
  disks only after everything passes in the VM, and only after the owner
  agrees to wipe them.
- **One problem, one patch.** Keep bug fixes separate from new behaviour.
- **Before and after.** Run every test on the unpatched base too. A test that
  does not fail there proves nothing.
- **Report failures.** Aborted or invalid runs are listed as such, not dropped.
- **No guesses.** Mark what is only derived from the code and not reproduced.
- **No new disk format** without a separate decision by the owner.
- **Independent review** of every kernel change before its result is published:
  a second person or a separate agent session, not the author.
- **Nothing goes upstream automatically.** Mails to linux-btrfs are written,
  checked and sent only with the owner's approval of the exact text.
- No private data (addresses, host names, local paths) in this repository.

## Build

```sh
git checkout fbedd949320 && git am /path/to/patches/*.patch
make O=../build defconfig   # then enable BTRFS_FS and BTRFS_ASSERT
make O=../build bzImage
scripts/checkpatch.pl --strict --no-signoff /path/to/patches/*.patch
```

Test with `CONFIG_BTRFS_ASSERT=y` and without it: some bugs crash with it and
damage data silently without it.

## How to test

1. Create the pool in a VM, write files, keep their checksums outside of it.
2. Cause the error (crash, cancel, unmount, bad target disk, missing disk).
3. Read everything with all disks, **before** any scrub.
4. Remove each disk in turn (raid6: each pair), mount degraded, read again.
   Damaged parity is only visible here.
5. Scrub, then repeat step 4.
6. Search the kernel log for `BUG`, `WARNING`, `assertion failed`.

Run with checksums and with `nodatasum`; without checksums, damage shows up as
wrong content instead of an I/O error.

### Provoke edge cases with unusual sizes

btrfs uses 64K stripes. Building a test kernel with 32K or 128K units, or using
odd disk counts, breaks hidden assumptions about alignment much faster. Use it
to find suspicious places, then:

1. find the assumption in the code that broke,
2. check whether it can also break with 64K,
3. reproduce it with 64K.

Only step 3 makes it a confirmed btrfs bug. Never ship the size change itself.

## Plan

- [x] Replace: patches 0001 to 0008, VM tests
- [x] Read or write errors on two disks during a replace: patch 0009, VM test
- [x] Replace target missing after an interrupted replace: patch 0010, VM test
- [ ] Direct writes without `fsync` sometimes report success although both raid1
      mirrors failed, also without a replace: find the cause
- [x] Try the patch by Logan Finley for degraded writes (row 13): works in the VM
- [ ] Write hole, variant A: the allocator never uses free space in a full
      stripe that already holds committed data
  - [x] design, reviewed before coding
  - [x] prototype: every extent gets whole full stripes for itself
  - [ ] fsynced data in the running transaction counts as committed
  - [x] count unusable free space as used
  - [ ] behaviour when no free full stripe is left (now: share one, warn)
  - [ ] keep unallocated space for metadata
  - [ ] let new extents share a full stripe, wait for them in fsync and commit
  - [x] measure lost space and how much balance gets back
  - [x] no writes in place on RAID5/6 data (`nodatacow`, `fallocate`); decide
        again once stripes are shared
  - [x] crash test before and after, 3 disks
  - [x] balance packs small extents into shared full stripes, crash test
  - [x] crash test with 4 disks and raid6
  - [x] crash test with small SQLite and PostgreSQL databases, 3 disks
  - [x] crash test with a small virtual machine image and snapshots, 3 disks
  - [x] crash test on three real disks: small files and SQLite, raid5
- [ ] Rerun all scenarios with unusual sizes, follow up with 64K
- [ ] Clean up the VM test runner and add it to `tests/`
- [ ] Real disks: all errors from the table, fill in the last column. Mixed data,
      as each kind stresses something else:
  - [ ] music collection: medium files, written once
  - [ ] large files (movies, 5 GB and more): full stripes, many chunks
  - [ ] many small files, created and deleted all the time: partial stripes,
        lost space
  - [ ] database (SQLite and PostgreSQL): small overwrites with `fsync`. Keep
        a list of confirmed transactions on another machine. After the crash
        all of them must be there, and the integrity check must pass
  - [ ] virtual machine image: random writes inside a large file, snapshots
  - [ ] fill the pool to 50, 80 and 95 %
  - [ ] compare the checksums of all untouched files after each crash
