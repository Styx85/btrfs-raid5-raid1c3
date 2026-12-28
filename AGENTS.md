# AGENTS.md

Guide and plan for coding agents (and humans) working on this repository.

## Goal

btrfs with data `raid5` and metadata `raid1c3` that keeps every committed file
through a power cut, one dead disk and a replace, in any order. Not zoned.

## Layout

- `README.md`: short overview for humans. Keep it short, details belong in `docs/`.
- `docs/errors.md`: the error list. It is the source of truth for status.
  Once a patch is in for-next, cross out the number, error and profiles of its row (`~~text~~`), do not delete it. Then also update the counts
  in `docs/errors.md` and `README.md` and close the issue.
- `patches/`: one patch per problem, in order, on top of the base commit.
- `patches/speed-ups/`: patches that only make btrfs faster, not part of the series.
- `patches/on-for-next/`: patches on a newer base (`754436863abe`, 0011 on `9d98a7d1e527`), not part of the series. Sent, except 0010 and 0011.
- `patches/write-errors/`: newer series for row 8, not sent. Needs the series by Qu Wenruo and the two patches of row 5.
- `patches/conversion/`: series for row 24, not sent. On `754436863abe` alone.
- `patches/on-top-of-torstein/`: our addition to the patch by Torstein Eide (row 2), an
  alternative to 0003.
- `experimental/`: prototypes. Not finished, known limits. `write-hole-prototype.patch` goes on top of `patches/`,
  `write-hole-next/` is the newer, untested version, on `9d98a7d1e527` alone.
- `docs/background.md`: links to reports and proposals.
- `docs/write-hole.md`: status of row 1: results, costs, gaps, plan of the prototype.
- `docs/test-results.md`, `docs/patches-and-tests.md`, `docs/speed-ups.md`, `docs/torstein-series.md`: details.
- `docs/write-hole-design.md`: design and state of the write hole prototype.
- `docs/two-missing-disks.md`: status of row 3 of the table.
- `docs/interrupted-replace.md`: status of row 5 of the table.
- `docs/replace-cancel.md`: status of row 6 of the table.
- `docs/open-issues-from-the-list.md`: open problems reported by others, not tested here yet, with the test plan.
- `docs/replace-hang-barrier.md`: status of row 10 of the table.
- `docs/replace-use-after-free.md`: status of row 11 of the table.
- `docs/metadata-single.md`: status of row 13 of the table.
- `docs/speed-up-ideas.md`: all ideas to make btrfs faster, with their state.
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
- **Patches by others alone first.** Test them on the unpatched base without our own patches
  before saying that they work on the list (`Tested-by`). If they had to be adapted, say so.
- **Status pages.** When a result changes, update the entry in `docs/errors.md`, its page in `docs/` and
  the plan below together.
- **No new disk format** without a separate decision by the owner.
- **Independent review** of every kernel change before its result is published:
  a second person or a separate agent session, not the author.
- **Sashiko.** The btrfs developers expect that the findings of [Sashiko](https://sashiko.dev), an AI
  reviewer for kernel patches, are dealt with. Check our own patches for the same kind of problems before
  sending, read its review after sending, verify each finding in the code or with a test and send
  a new version if it is real. Its findings are hints, not proof.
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
- [x] Patch 0007 loses the write error count if the replace is interrupted: patch 0011 (draft), VM test on raid1
- [ ] 0011: freeze, raid5/6, `O_DSYNC`, split it for the mailing list
- [x] 0003 and the add-on in `on-top-of-torstein/`: with `replace -r`, or after a write error of the old disk, a write can overwrite good data on the new disk. No fix found that is not worse in another case, stays a known limit
- [ ] Reproduce the problems in `docs/open-issues-from-the-list.md`, row 1 first, then 3, 4, 12, 6, 5, 2, 9, 10
- [x] 0003: use after free from clearing the stripe cache (KASAN, 4 of 4 runs), corrected on 24 December 2026, 0 of 3 runs
- [ ] `replace -r` copies wrong parity, also on the base: write a patch
- [ ] Check for loss always before any scrub, also before `scrub -r`: according to the code it writes new parity on raid5/6. Measure this
- [x] A scrub overwrites the cursor of a running replace: data is missing on the new disk, also on the base
- [x] Fix for that: patch 0012, sent on 23 December 2026 with btrfs/368
- [x] Speed-up series version 2 (3 patches), sent on 23 December 2026, patches 1 and 2 reviewed by Qu Wenruo
- [x] Speed-up series version 3 (4 patches), sent on 24 December 2026 with btrfs/369 and btrfs/370
- [x] btrfs/369 version 2 (comments from Sashiko), and btrfs/371 and btrfs/372 for the series by Torstein Eide, sent on 24 December 2026
- [x] Replace target missing after an interrupted replace: patch 0010, VM test
- [ ] Direct writes without `fsync` sometimes report success although both raid1
      mirrors failed, also without a replace: find the cause
- [ ] Hangs with all `btrfs-rmw` workers blocked (rows 17 and 18): prove the cause, then fix it
- [ ] Patches by others, each alone on the base, first in the VM, then on real disks:
  - [ ] Qu Wenruo, replace cancel (row 6). Works in the VM, better than our 0005. Paused replace and raid1c3
        done in the VM. Left: real disks, then drop 0005
  - [ ] Logan Finley, degraded writes (row 13). Works in the VM, also alone. Left: real disks
  - [ ] Fan Ye, memory barrier (row 10). Works in the VM together with our patches
  - [ ] Christian Brauner, use after free (row 11). Works in the VM together with our patches,
        which had to be adapted to the base
- [ ] Write hole, variant A: the allocator never uses free space in a full
      stripe that already holds committed data
  - [x] design, reviewed before coding
  - [x] prototype: every extent gets whole full stripes for itself
  - [ ] fsynced data in the running transaction counts as committed
  - [x] count unusable free space as used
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
  - [ ] converting an existing pool to raid5/6: direct writes during the conversion, and wrong
        stripe length of the first chunk. Both can lose files, fixes are being tested
  - [ ] repeat all crash tests with these fixes, then update the patch file
  - [x] test script from Qu Wenruo's objection in 2022 (nearly full pool): works as posted, but
        "no space" with half used stripes on raid5 with 3 disks
  - [x] decide what happens when no free full stripe is left: "no space" by default, unprotected
        writes only with a mount option
  - [ ] build that, with a reserve for balance (done, power cuts on a nearly full pool without loss), balance and replace on a
        full pool, independent review, update the patch file
  - [ ] speed: try to write small data to a mirror first and move it later
- [ ] Test cases for fstests: sent for rows 2, 3, 5 and 19 and for the read repair of raid1. Every patch needs one before it is posted, plus a run of the
      existing tests and a local Sashiko review
- [ ] Reading with a missing disk: wait for the answers to version 3 of the series
- [ ] Speed-ups: test the ideas in `docs/speed-up-ideas.md`, safety first, then speed
- [ ] Rerun all scenarios with unusual sizes, follow up with 64K
- [ ] Clean up the VM test runner and add it to `tests/`
- [ ] Real disks: all errors from the table, fill in the last column. Done: row 1. Next: rows 6,
      13, 5, 3, 10, 11. Mixed data, as each kind stresses something else:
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
