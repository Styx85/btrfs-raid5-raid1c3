# btrfs: raid5 data + raid1c3 metadata

**Goal:** a btrfs pool with data in `raid5` and metadata in `raid1c3` that
survives a power cut, a dead disk and a disk replacement without losing files.

This is what I would like to run on my home server. btrfs itself calls RAID5/6
[unstable](https://btrfs.readthedocs.io/en/latest/Status.html), and the goal is
**not reached yet**: the write hole is still open.

> **Experimental.** Tested only in virtual machines with virtual disks so far.
> Do not use these patches on data you care about. They are not reviewed by the
> btrfs developers. The code and the tests were written with the help of an AI
> assistant (Claude).

## Problems, ideas and results

- **Base:** btrfs for-next at `fbedd949320` (20 December 2026)
- **VM result:** unpatched → with all patches of this repository
- **Mailing list:** what others have proposed or reported
- "reported" means: taken from the source, not reproduced here

| # | Error | State upstream | Mailing list | Idea | Our patch | VM result | Real disks |
|---|---|---|---|---|---|---|---|
| 1 | **Write hole:** power cut during a small write, then a disk dies. Old, unrelated files are lost. | open, [documented](https://btrfs.readthedocs.io/en/latest/btrfs-man5.html#raid56-status-and-recommended-practices) | [several proposals](docs/background.md#proposals-to-close-the-write-hole) | Never put new data next to committed data in the same full stripe. | in progress | nearly full pool: 36 of 54 cases with loss, after `fsync`: 12 of 54 → prototype: 0 of 54 after `fsync`, but not usable yet, it fails when the pool gets full | – |
| 2 | **Stale parity after replace:** free blocks are not copied, but parity still covers them. If another disk dies later, files are lost. | open | [our report](https://ratatoskr.run/linux-btrfs/2026/12/18202954) | Copy everything that parity covers, not only used blocks. | [0003](patches/0003-btrfs-raid56-keep-parity-consistent-during-device-re.patch) | 16 of 112 replaces with loss → 0 of 112 | – |
| 3 | **Two missing disks mixed up** during replace (raid6, raid1c3, raid1c4). Wrong data on the new disk. | open | [our patch](https://ratatoskr.run/linux-btrfs/2026/12/18202955) | Compare the device, not its empty block device pointer. | [0001](patches/0001-btrfs-scrub-do-not-mix-up-missing-devices-during-rep.patch) | without checksums 3 of 12 orders with damaged files, with `CONFIG_BTRFS_ASSERT` 6 of 12 crash → 0 of 12 | – |
| 4 | **"No space" on the second replace** after two disks were missing. | open | none found | Recalculate the available space after a replace. | [0002](patches/0002-btrfs-update-per-profile-available-space-after-devic.patch) | 3 of 12 orders failed → 0 of 12 | – |
| 5 | **Interrupted replace skips data:** after an unmount in the middle, the resumed replace leaves a gap and reports success. | open | none found | Only move the cursor after a completely copied chunk. | [0004](patches/0004-btrfs-dev-replace-only-advance-the-cursor-after-a-co.patch) | 2 of 4 valid runs with loss → 0 of 3 | – |
| 6 | **Not mountable after `replace cancel`** and an unmount. | open | [same message, other cause](https://ratatoskr.run/linux-btrfs/2026/03/7628257/t) | Write the canceled state to disk at once. | [0005](patches/0005-btrfs-dev-replace-write-back-the-canceled-state.patch) | 3 of 3 not mountable → 0 of 3 | – |
| 7 | **False I/O error on good data:** checksums are zeroed before they are deleted, a small write can read them in between. | open | none found | Do not zero them, just delete them. | [0006](patches/0006-btrfs-do-not-zero-csums-before-they-are-deleted.patch) | not seen in 13 unpatched runs (a 14th ran out of space in the VM); with an early version of 0003 alone 4 of 14 → 0 of 13 | – |
| 8 | **Write errors on the new disk are ignored:** replace reports "finished, 0 write errs". All profiles. | open | none found | Count the errors and keep the old disk if there are any. | [0007](patches/0007-btrfs-dev-replace-fail-if-the-target-device-had-writ.patch) | reports success, later loss → replace fails, old disk stays, no loss | – |
| 9 | **Paused replace, mounted degraded without the new disk:** files written meanwhile are missing on it later. | open | none found | Start the replace over in that case. | [0008](patches/0008-btrfs-dev-replace-start-over-if-the-target-device-wa.patch) | loss in the only run → 0 of 6 | – |
| 10 | **Replace can stall**, a memory barrier is missing. | reported, still in the base | [patch by Fan Ye](https://ratatoskr.run/linux-btrfs/2026/08/17448486) | Use the wake-up variant with a barrier. | none, see their patch | not tested | – |
| 11 | **Use after free** when a suspended replace is canceled, and other error paths. | reported, the cancel part is still in the base | [series by Christian Brauner](https://ratatoskr.run/linux-btrfs/2026/06/17138925/t) | Wait for running writes before freeing the disk. | none, see their series | not tested | – |
| 12 | **Full raid6 balance under load** stops with "no space". No data lost. | open | none found | – | none | reproduced, unchanged | – |
| 13 | **Metadata becomes `single`** when the pool is written with fewer than 3 disks left. After the disk is replaced, losing the disk with the only copy makes the pool unmountable. | known behaviour, warning by `btrfs` | not searched yet | Use at least 4 disks. After a replace run `btrfs balance start -f -dconvert=raid5,soft -mconvert=raid1c3,soft -sconvert=raid1c3,soft <mountpoint>`. | none | reproduced, unchanged; no failure after the balance | – |

### Final test series in the VM

100 runs with all eight patches on 21 December 2026, raid5 and raid6 data with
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

More links, fixed problems and the write hole proposals:
[docs/background.md](docs/background.md)

## Patches

The patches apply in order on top of `fbedd949320`:

```sh
git checkout fbedd949320
git am /path/to/patches/*.patch
```

0003 is the actual RAID5/6 change. The others fix separate bugs in normal
btrfs, some of them for all profiles. 0007 needs the draining added by 0003.
0004 and 0005 only need 0003 for the context lines.

## Tests

- `tests/replace-stale.sh`: stale parity after replace (row 2)
- `tests/replace-two-missing.sh`: two missing disks (rows 3 and 4)

Both need root and create their own loop devices. Run them in a VM. All other
numbers come from a VM test runner that is not in this repository yet.

## Next steps

1. Close the write hole (row 1), VM only.
2. Repeat everything on three real spare disks: copy a music collection, add
   many small files, cause the errors above, compare all checksums.

Plan and rules for contributors and coding agents: [AGENTS.md](AGENTS.md)

## License

GPL-2.0-only, like the Linux kernel.
