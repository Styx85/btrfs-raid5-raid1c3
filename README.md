# btrfs: raid5 data + raid1c3 metadata

**The goal:** a btrfs pool that uses raid5 for the data and raid1c3 for the metadata, and does not lose files if the power
fails, a disk dies or a disk is replaced.

**The state: not reached yet.** btrfs itself calls raid5/6 [unstable](https://btrfs.readthedocs.io/en/latest/Status.html). This repository
collects the errors, patches for them and the test results.

> [!WARNING]
> These patches are experimental. Do not use them on data you care about. Most of them are not reviewed by the btrfs developers.
> The code and the tests were written with the help of an AI assistant (Claude).

## In short

| What can go wrong | Without patches | With our patches |
|---|---|---|
| ⚡ **Power cut**, then a disk dies ([write hole](docs/write-hole.md)) | damage after 11 of 30 power cuts | **0 of 30**, but slower and with known gaps |
| 💾 **Disk replaced**, then another disk dies ([details](docs/errors.md#row-2)) | files lost after 4 of 4 replaces | **0 of 8** |
| 📦 **Replace on a nearly full pool** ([details](docs/errors.md#row-27)) | "no space" in 9 of 9 first replaces | **0 of 9**, later replaces still often fail |

Measured on three old hard disks with raid5, few runs. Not all patches of these test kernels are published yet. Most other tests ran in virtual machines.

**31 errors so far:** ✅ 5 fixed in btrfs for-next · 📨 13 with a patch on the mailing list · 🔧 11 with a patch that is not sent · ❌ 2 without a patch

➡️ **[See all errors](docs/errors.md)**, which profiles they affect and what helps. More than half of them can also hit raid1 or other profiles.

## If you already use such a pool

- **Have a backup.** Nothing here replaces it.
- **Use raid1c3 for the metadata**, never raid5 or raid6.
- **Run a scrub after every crash and after every replace.** It repairs wrong parity while all disks are still there.
- **Never mount with `clear_cache`** ([why](docs/errors.md#row-25)).
- **Use at least 4 disks**, or run a balance after replacing a missing disk ([why and how](docs/metadata-single.md#what-you-can-do-now)).
- **Keep a few GiB unallocated** on at least three disks.
- **After a conversion to raid5**, unmount and mount again before you replace a disk ([why](docs/torstein-series.md)).
- **Do not use `nodatacow`.** Without checksums nobody can tell which copy is right.

## What happens next

Sending patches to the mailing list is **paused until at least mid-January 2027**. The btrfs developers plan new formats for raid5/6 and do
not want to rework the current one. After that, small fixes that help all profiles come first. Patches that are only for raid5/6 will
most likely stay here, and the work on the write hole is on hold.

## Read more

| Page | What is in it |
|---|---|
| [All errors](docs/errors.md) | list with profiles, state, patches and results |
| [Write hole](docs/write-hole.md) | results, costs, gaps, and why a [next version](experimental/write-hole-next/README.md) (untested) is needed |
| [Test results](docs/test-results.md) | long test series, real disks, open hangs |
| [Patches and tests](docs/patches-and-tests.md) | how to apply the patches, scripts, test cases for fstests |
| [Speed-ups](docs/speed-ups.md) | faster reads with a missing disk (accepted), more ideas |
| [Patches by Torstein Eide](docs/torstein-series.md) | comparison for the disk replacement |
| [Background](docs/background.md) | reports and older proposals |
| [Problems reported by others](docs/open-issues-from-the-list.md) | 23 more, mostly not tested here |

Do you know one of the errors or have an idea? Please open an [issue](https://github.com/Styx85/btrfs-raid5-raid1c3/issues). Rules for contributors and coding agents: [AGENTS.md](AGENTS.md)

License: GPL-2.0-only, like the Linux kernel.
