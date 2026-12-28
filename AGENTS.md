# AGENTS.md

Guide and plan for coding agents (and humans) working on this repository.

## Goal

btrfs with data `raid5` and metadata `raid1c3` that keeps every committed file
through a power cut, one dead disk and a replace, in any order. Not zoned.

## Layout

- `README.md`: short overview for humans. Keep it short, details belong in `docs/`.
- `docs/errors.md`: the error list. It is the source of truth for status. Each row has a section with details below the table,
  and each open row has an issue.
  Once a patch is in for-next, cross out the number, error and profiles of its row (`~~text~~`), do not delete it. Then also update the counts
  in `docs/errors.md` and `README.md` and close the issue.
- `patches/`: one patch per problem, in order, on top of the base commit.
- `patches/replace-hang/`: patch for row 17, on `754436863abe` alone.
- `patches/speed-ups/`: patches that only make btrfs faster, not part of the series.
- `patches/on-for-next/`: patches on a newer base (`754436863abe`, 0011 and 0012 on `9d98a7d1e527`), not part of the series. Sent, except 0010 to 0012.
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
- `tests/`: stand-alone reproducers, need root and loop devices, so run them in a VM.
- `tests/fstests/`: test cases for [fstests](https://git.kernel.org/pub/scm/fs/xfs/xfstests-dev.git). The numbers can still change.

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
  **Sending is paused until at least mid-January 2027**, do not propose new mails before that.
- **A test case for each patch.** Before a patch is sent, it needs a test case for fstests that fails without it, and a run of the
  existing btrfs tests.
- **Changes to this repository.** New patches come as a pull request that names the issue, one per series. Small updates of the
  documentation can go directly to `main`. `main` can't be force pushed or deleted. Check all links and anchors before pushing.
- **Write for humans.** Short sentences, numbers with the count of runs, no wide tables.
- **No private data** in this repository: no addresses, host names, local paths, serial numbers or raw logs.

## Build

There are several bases, and the patches of different folders do not all apply together. Which folder needs which base is listed under
[Layout](#layout) and in [Patches and tests](docs/patches-and-tests.md). For the main series in `patches/`:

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

State: 28 December 2026. What is already done is in [the error list](docs/errors.md).

**Now**

- [ ] Hang at the end of a replace (row 17): finish the comparison of 12 runs with and 12 without the patch, then update the row
- [ ] When a patch reaches for-next: cross out its row, update the counts, close the issue

**When sending starts again, one after the other, each with the owner's approval**

- [ ] First mount with `clear_cache` fails (row 29), with btrfs/410
- [ ] Write errors on the new disk (row 8), with btrfs/407 to 409. The series should get shorter first
- [ ] Not decided: conversion series (row 24, btrfs/404) and "no space" on the first replace (row 27, btrfs/434). Row 27 needs the
      patch for row 17 too, otherwise the replace can hang instead

**On hold: write hole (row 1)**

The [next version](experimental/write-hole-next/README.md) has 12 patches and replaces the prototype. It is not planned for the mailing list.
What is missing is in [issue 8](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/8) and in [the status page](docs/write-hole.md):

- [ ] Repeat with exactly this code: power cuts, full pool, fstests, memory checker, speed
- [ ] Independent review of the last fixes
- [ ] Real disks, only after everything passes in the VM

**Patches by others**, each alone on the base

- [ ] Miroslav Cimerman, lost `fsync` (row 30): test version 2 when it is posted
- [ ] Qu Wenruo, replace cancel (row 6): works in the VM. Drop our 0005 once it is in for-next
- [ ] Logan Finley, degraded writes (row 13), Fan Ye, memory barrier (row 10), Christian Brauner, use after free (row 11): work in
      the VM, not tested on real disks

**No patch or no known cause yet**

- [ ] Writing with two missing disks hangs with raid6 metadata (row 18): prove the cause
- [ ] Full balance of a raid6 pool stops with "no space" (row 12)
- [ ] Later replaces on a nearly full pool still often fail with "no space" (row 27)
- [ ] Direct writes without `fsync` sometimes report success although both raid1 mirrors failed, also without a replace: find the cause
- [ ] [Problems reported by others](docs/open-issues-from-the-list.md): reproduce them, see the test plan there

**Later**

- [ ] Clean up the VM test runner and add it to `tests/`
- [ ] Rerun all scenarios with unusual sizes, follow up with 64K
- [ ] [Speed-ups](docs/speed-up-ideas.md): safety first, then speed
- [ ] Real disks for the other rows (so far rows 1, 2, 21 and 27), with mixed data: large files, many small files, databases, virtual
      machine images, and a pool filled to 50, 80 and 95 %

**Known limits, will not be fixed here**

- 0003 and the add-on in `patches/on-top-of-torstein/`: with `replace -r`, or after a write error of the old disk, a write can
  overwrite good data on the new disk. We found no fix that is not worse in another case.
