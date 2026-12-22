# Use after free of the new disk: status

As of 22 December 2026. This is row 11 of the [error table](../README.md#problems-ideas-and-results).

**The bug:** a replace is canceled or fails to start while writes to the new disk are still running.
btrfs frees its data about the new disk without waiting for them. The writes then use memory that is
already freed. Possible results are a kernel crash or damaged memory.

| Question | State |
|---|---|
| Reproduced? | yes, in the VM with a memory checker (KASAN) and slowed down disks |
| Fixed? | yes, with patches 3 to 5 of a [series by Christian Brauner](https://lore.kernel.org/linux-btrfs/20260616-work-btrfs-preexisting-fixes-v1-0-c4abe2f6d4f0@kernel.org) |
| On the mailing list? | 16 June 2026, no reply found. Patches 3 to 5 are not in our base |
| Damaged files? | none in our runs |
| Tested on real disks? | **not yet**, [see below](#next-tests) |

Christian Brauner found these bugs by reading the code. A similar bug was [fixed by Qu Wenruo in
2017](https://lore.kernel.org/linux-btrfs/20170330063251.16872-5-quwenruo@cn.fujitsu.com).

## When it happens

- **Canceling a suspended replace while the pool is mounted.** A replace can stay suspended, for
  example because a paused balance has priority after the mount.
- **A replace that fails right after its start**, for example for lack of memory.

Both are rare. A normal cancel of a running replace already waits for the writes.

## The patches

| Patch | What it does | State |
|---|---|---|
| 3 of 7 | wait for running writes if the start fails | had to be adapted: a function has a new argument in our base |
| 4 of 7 | wait for running writes before a suspended replace is canceled | had to be adapted |
| 5 of 7 | a replace that fails at its end is suspended, so it can be canceled | had to be adapted |
| 6 of 7 | free the new disk after another early error | the base already does this |
| 1, 2 and 7 of 7 | other problems (adding a disk, balance during a suspended replace) | not tested |

## Tests in the VM

| Kernel | Cancel of a suspended replace | Failed start (forced error) |
|---|---|---|
| Unpatched base | use after free in **2 of 2** runs | not tested |
| 0001 to 0008 | 2 of 2 | 1 of 1 attempt |
| 0001 to 0008 + patches 3 to 5 | **0 of 2** | 0 of 5 attempts |

- An error at the *end* of a replace was forced once without the patches. The replace then stood
  still at 79.6 % and could not be canceled ("not started"). That is the bug of patch 5. The same test
  with patch 5 is missing.
- An older version of the table said 2 of 3 for the failed start. Only the one attempt above is
  still backed by a log.
- The kernel with the patches also had the one-line fix of [row 10](replace-hang-barrier.md).

## Next tests

1. Patches 3 to 5 **without our own patches** on the base, more runs of all three cases, with KASAN.
2. The cancel test on real spare disks. Real disks are slow enough that writes are still running
   when the replace is canceled.
3. If the results are good, report them on the list. As patches 3 to 5 had to be adapted, the mail
   has to say so.
