# Write hole, next version: UNTESTED

> **Do not use this on data you care about.** This is a draft. The last fixes are not reviewed, and most tests were
> only run with slightly older versions of these patches.

- 12 patches on btrfs for-next `9d98a7d1e527` (28 December 2026), without the other patches of this repository.
- The disk format does not change. Only data is protected, metadata belongs on raid1c3.
- Every patch compiles on its own without warnings.
- Tested with exactly this code: only some replaces at different fill levels with raid5 (together with
  [on-for-next/0011](../../patches/on-for-next/0011-btrfs-allocate-a-system-chunk-for-replace-if-there-i.patch)).
- **Not tested with exactly this code:** power cuts, a full pool, fstests, the memory checker, speed and real disks.
- Not sent to the mailing list, and there is no plan to do so.

Results of the older versions, what is missing and the limits: [write hole status](../../docs/write-hole.md#state-on-28-december-2026).

Why this version is needed: [problems of the first prototype](../../docs/write-hole.md#why-the-first-prototype-is-not-enough).
What is missing: [issue 8](https://github.com/Styx85/btrfs-raid5-raid1c3/issues/8).

To see the bug: [tests/write-hole.sh](../../tests/write-hole.sh), or [fstest 440](../../tests/fstests/440) (the number is a placeholder).

```
git checkout 9d98a7d1e527
git am /path/to/experimental/write-hole-next/*.patch
```
