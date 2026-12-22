# Not mountable after `replace cancel`: status

As of 22 December 2026. This is row 6 of the [error table](../README.md#problems-ideas-and-results).

**The bug:** a running replace is canceled and the pool is unmounted soon after. The next mount
fails:

```
cannot mount because device replace operation is ongoing and
tgtdev (devid 0) is missing, need to run 'btrfs dev scan'?
```

No data is lost. According to Qu Wenruo's patch, mounting with `-o degraded` and canceling the
replace again gets out of it. We have not tested that.

| Question | State |
|---|---|
| Reproduced? | yes, in the VM: 3 of 3 cancels on the unpatched base |
| Fixed? | two patches exist, [Qu Wenruo's](https://lore.kernel.org/linux-btrfs/cover.1797832239.git.wqu@suse.com) and [ours](../patches/0005-btrfs-dev-replace-write-back-the-canceled-state.patch). From reading the code, Qu's is more complete |
| Sent to the mailing list? | Qu's series on 21 December 2026, no reply found so far. Ours was **not sent** |
| Which one will stay here? | if Qu's series passes the tests below, ours will be **withdrawn** |
| Tested on real disks? | **not yet**, [planned](#test-plan-for-the-series-by-qu-wenruo) |

## Cause

The cancel wipes the new disk, but the state "canceled" is only set in memory. If nothing else
is written before the unmount, the old state "running" is still on disk and the new disk is gone.

## The two patches

| | Ours (0005) | Series by Qu Wenruo (3 patches) |
|---|---|---|
| Order | wipe the new disk, then write the state | write the state, then wipe the new disk |
| Power cut in between | the bug is still there | covered: a leftover new disk is removed at the next mount |
| Writing the state fails | ignored | new disk is not wiped, the replace can resume |
| Tested by us | 0 of 3 not mountable, VM, raid5 | not yet |

The rows about the power cut and the failed write are read from the code and the patch
descriptions, not tested.

The third patch of the series does not fit together with our patch 0003 as it is: its commit
would wait for a lock that 0003 already holds. This is also only read from the code.

## Tests so far

raid5 data, 3 disks, in the VM: start a replace, cancel it after about 2 seconds, unmount, mount
again. Unpatched 3 of 3 not mountable, with all patches of this repository 0 of 3, and all files
were intact, also with each disk missing in turn.

## Test plan for the series by Qu Wenruo

The base, the series and our patch are compared, first in the VM and then on real spare disks:

1. cancel, unmount, mount again
2. a replace that fails
3. a power cut during the cancel
4. a paused replace, also with the new disk missing at the next mount
