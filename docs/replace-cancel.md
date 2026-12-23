# Not mountable after `replace cancel`: status

As of 23 December 2026. The VM tests of the series are finished, the tests on real disks are running. This is row 6 of the [error table](../README.md#problems-ideas-and-results).

**The bug:** a running replace is canceled and the pool is unmounted soon after. The next mount
fails:

```
cannot mount because device replace operation is ongoing and
tgtdev (devid 0) is missing, need to run 'btrfs dev scan'?
```

No data is lost. Mounting with `-o degraded` and canceling the replace again gets out of it, as Qu Wenruo
describes. It worked in all 6 cases we tried.

| Question | State |
|---|---|
| Reproduced? | yes, in the VM: 24 of 24 cancels on the unpatched base |
| Fixed? | two patches exist, [Qu Wenruo's](https://lore.kernel.org/linux-btrfs/cover.1797832239.git.wqu@suse.com) and [ours](../patches/0005-btrfs-dev-replace-write-back-the-canceled-state.patch). Qu's is more complete, [see the results](#results-for-the-series-by-qu-wenruo) |
| Sent to the mailing list? | Qu's series on 21 December 2026, no reply found so far. Ours was **not sent** |
| Which one will stay here? | most likely Qu's series, ours will then be **withdrawn** |
| Tested on real disks? | running since 23 December 2026, base against the series |

## Cause

The cancel wipes the new disk, but the state "canceled" is only set in memory. If nothing else
is written before the unmount, the old state "running" is still on disk and the new disk is gone.

## The two patches

| | Ours (0005) | Series by Qu Wenruo (3 patches) |
|---|---|---|
| Order | wipe the new disk, then write the state | write the state, then wipe the new disk |
| Power cut in between | the bug is still there | covered: a leftover new disk is removed at the next mount |
| Writing the state fails | ignored | new disk is not wiped, the replace can resume |
| Cancel, unmount, mount | 24 of 24 mountable | 24 of 24 mountable |

The third patch of the series does not fit together with our patch 0003 as it is: its commit
waits for a lock that 0003 already holds, and the replace hangs. Seen in the VM. With the lock released
before the commit it works.

## Results for the series by Qu Wenruo

VM, each kernel alone on the unpatched base:

| Test | Base | Series | Ours (0005) |
|---|---|---|---|
| Cancel, unmount, mount again: mountable | 0 of 24 | **24 of 24** | 24 of 24 |
| Replace fails with a read error, then unmount: mountable | 0 of 6 | **6 of 6** | 6 of 6 |
| Power cut during the cancel, new disk present: moments after which the pool is not mountable, raid5 / raid6 / raid1 | 3 of 55 / 3 of 64 / 3 of 50 | **0 of 77 / 0 of 86 / 0 of 60** | 17 of 77 / 19 of 72 / 12 of 64 |

A second series on 23 December 2026, with raid1c3 and paused replaces:

| Test | Base | Series | Ours (0005) |
|---|---|---|---|
| Cancel, unmount at once, read errors (raid5, raid1, raid1c3): mountable | 0 of 30 | **30 of 30** | 30 of 30 |
| Paused replace, mounted without the new disk, then canceled: mountable | 0 of 3 | **3 of 3** | 0 of 3 |
| New disk fails, canceled at once | 3 of 3 mountable, but the replace goes on at the next mount | **3 of 3**, canceled | 0 of 3 |

- Ours only covers the simple case, the series is the better fix.
- The power cut numbers come from one cancel per profile, so they are not rates. They show that ours makes the
  dangerous moment longer and the series removes it.
- If two old replace targets are still around, the series removes only one. A [newer patch by Qu
  Wenruo](https://lore.kernel.org/linux-btrfs/d038bf226ad8a14f1c44764c8b3e86d63bf0398d.1797997901.git.wqu@suse.com/) rejects such a mount with a clear message, which worked in our tests.
- A few side effects remain. The details go to the author first.

## Earlier tests

raid5 data, 3 disks, in the VM: start a replace, cancel it after about 2 seconds, unmount, mount
again. Unpatched 3 of 3 not mountable, with all patches of this repository 0 of 3, and all files
were intact, also with each disk missing in turn.

## Test plan for the series by Qu Wenruo

The base, the series and our patch are compared, first in the VM and then on real spare disks:

1. cancel, unmount, mount again
2. a replace that fails
3. a power cut during the cancel
4. a paused replace, also with the new disk missing at the next mount
