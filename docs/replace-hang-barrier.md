# Replace can hang at the end: status

As of 22 December 2026. This is row 10 of the [error table](../README.md#problems-ideas-and-results).

**The bug:** at the end of a replace btrfs waits until all running I/O is done. The wake-up after
the last I/O can get lost. Then the replace keeps waiting and all other I/O on the pool waits
too, until some later event wakes it up by chance.

| Question | State |
|---|---|
| Reproduced? | yes, but only with an artificial test inside the kernel, not with a normal replace |
| Fixed? | yes, a one-line change by others, 0 lost wake-ups in our test |
| On the mailing list? | [patch by Fan Ye](https://lore.kernel.org/linux-btrfs/20260822-btrfs-dev-replace-bio-counter-barrier-v1-1-e718ae7d25e5@gmail.com), 22 August 2026, no reply found, not in our base |
| Tested on real disks? | **not yet**, [see below](#next-tests) |

## Cause and fix

A task may only skip the wake-up if it is sure that nobody is waiting. This check needs a memory
barrier before it, otherwise the processor may do the check too early. The code uses a
variant without the barrier (`cond_wake_up_nomb()`), and nothing before it provides one. The fix
uses `cond_wake_up()`, which has the barrier.

**There are two proposals, but the code change is the same.**

| | Nikolay Borisov, 2021 | Fan Ye, 2026 |
|---|---|---|
| Form | [suggestion in a reply](https://lore.kernel.org/linux-btrfs/cfceba98-f925-8a95-5b09-caec932efc42@suse.com), never sent as a patch as far as we found | complete patch |
| Change | `cond_wake_up_nomb()` → `cond_wake_up()`, plus a comment | the same without the comment |
| Tests by others | Zygo Blaxell: [37 replaces without a hang](https://lore.kernel.org/linux-btrfs/YdDB0PSBKa2GMAPV@hungrycats.org), where they expected 10 to 30 hangs without it (kernel 5.10). 2 more runs failed because of other bugs | their own: a test of the memory order, and a staged replace, 3 of 3 stall → 0 of 3 |

So one test covers both.

## Our test so far

A loop in the kernel plays the last I/O against the waiting replace, in a VM with 2 CPUs on an AMD
FX-8350. A wake-up counts as lost if the waiting side is not done after 200 ms.

| | Rounds | Lost wake-ups |
|---|---|---|
| Without the fix (5 runs) | 4.32 million | 251 |
| With the fix (4 runs) | 4.76 million | 0 |

**Limits:** both kernels also had our patches 0001 to 0008, and the one with the fix also had the
patches of [row 11](replace-use-after-free.md). The loop shows that wake-ups can get lost, not how often
a real replace hangs.

## Other causes of the same symptom

- [Row 17](../README.md#notes-on-row-17): with a missing disk on raid5, all workers can be blocked. This
  is most likely another bug, and the barrier does not help there.
- A counter that was not reduced after a failed checksum: [patch by Mani
  Tofigh](https://lore.kernel.org/linux-btrfs/20261101-btrfs-async-csum-leak-v1-1-feafe7ae61e9@columbia.edu),
  November 2026, already in our base.

## Next tests

1. The patch by Fan Ye **alone** on the unpatched base, same loop, also on a second processor type.
2. Normal replaces under write load, first in the VM and then on real spare disks. Each replace
   gives only one chance for the bug, so this can hardly show that the bug is gone. It can show
   that the patch does no harm.
3. If the results are good, report them on the list (`Tested-by`).
