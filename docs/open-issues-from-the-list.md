# Open problems found on the mailing list

As of 23 December 2026, rows 1 and 6 updated on 26 December. Problems reported on linux-btrfs that can hit a pool with **raid5 data and raid1c3
metadata**, converted from raid1, with disks of different sizes. Many of them affect every profile.

- **We have only tested rows 1 and 6 ourselves so far.** For all others "reproduced" means: by the reporter.
- "Code" means that the code was read in `fbedd949320` and the fix is missing there. "Mail" means that it is only known from the mails.
  The newer for-next (`67ba1c63e68b`) has no fix for them either.
- "No patch found" does not mean that there is none. The mails from 2025 and 2026 were searched in depth, 2023 and 2024
  mostly by subject and keywords.
- The levels are our own estimate for this kind of pool.
- Not listed: the problems in the [error table](../README.md#problems-ideas-and-results), zoned, remap tree, pure raid6 problems.

## What helps in daily use

1. **Never mount with `clear_cache`** if the pool uses `space_cache=v2`, not even as a rescue attempt (row 1).
2. Keep a few GiB **unallocated on at least three disks**, raid1c3 needs space on three disks (rows 2, 8, 9).
3. If a disk was gone for a moment: unmount, mount again, full scrub (rows 7 and 10).
4. Delete files with errors that can't be repaired and restore them from a backup. Run a full scrub before every replace (rows 5 and 6).

## High

| # | Problem | Known from | Patch | Workaround |
|---|---|---|---|---|
| 1 | **Mounting with `clear_cache` and `space_cache=v2` can destroy the metadata**, since 6.14. The free space tree is rebuilt in several transactions, new tree blocks can count as free in between and are overwritten. [Report](https://lore.kernel.org/linux-btrfs/OSQwcN1gmKVXtPaSdif2uQ5SMhZXhCr7EH6MktXula8Rlm9ih59PtjSeBRjAyacotcymleVpyPvAhSFTrgwnkGbg14MFmq8D5dGqkzS9crk=@proton.me/), [analysis by Zygo Blaxell](https://lore.kernel.org/linux-btrfs/axPTpBvTjVRtBXoP@hungrycats.org/) | code, reproduced | [our revert](https://lore.kernel.org/linux-btrfs/20261225081547.329734-1-caberliner@gmail.com/), 25 December 2026, reproduced and tested, [row 25](../README.md#problems-ideas-and-results) | never use the option. If needed, `btrfs rescue clear-space-cache v2` on the unmounted pool |
| 2 | **Convert or balance with unevenly filled disks ends with "no space"**, the pool goes read-only, again at every mount. Reports: [2024](https://lore.kernel.org/linux-btrfs/CA+W5K0pYAyHS6K5Oy2h03KKgP9+6Q0stOYBrNY7vSmA+J4SdfA@mail.gmail.com/), [2025](https://lore.kernel.org/linux-btrfs/05308285-7660-4d9c-b1d5-0b59cf4f1986@archworks.co/), [2025, raid5](https://lore.kernel.org/linux-btrfs/99bc3ec8-8251-4530-ab4c-7b427883853e@gmail.com/), [2026](https://lore.kernel.org/linux-btrfs/068e841a-37fd-4fe5-ba2d-0ab93c55830d@gmail.com/) | mail, older kernels, cause unknown and probably not always the same | none found | convert the metadata first while three disks have space, then the data in small steps |
| 3 | **Not mountable after a power cut** (`failed to recover log trees`): last entries of a directory deleted, new file created there, `fsync`, crash before the commit | code | [Boris Burkov, v2](https://lore.kernel.org/linux-btrfs/10a7cc1ecba034768cd65235042512784bf5d6e5.1797873132.git.boris@bur.io/), 21 December 2026 | `btrfs rescue zero-log`, the last changes saved with `fsync` are lost |
| 4 | **A second `fsync` of the same file at the same time reports success too early**, the data can be missing after a power cut | code, small time window | [Leo Martins, v3 1/3](https://lore.kernel.org/linux-btrfs/9a074153ddbf4a5657d639fe3ec7040e38667dac.1796691770.git.loemra.dev@gmail.com/), 7 December 2026 | none known |
| 5 | **One block that can't be repaired makes new writes to the same raid5 stripe fail.** The new data is dropped, only `fsync` reports it. [Report](https://lore.kernel.org/linux-btrfs/ZlqUe+U9hJ87jJiq@hungrycats.org/) and [cause](https://lore.kernel.org/linux-btrfs/ZouGYZWkKM_W4hby@hungrycats.org/) by Zygo Blaxell, 2024 | code, reproduced | only an idea | scrub, delete and restore the damaged files |
| 6 | **Such a block can also abort a scrub and make a replace fail.** [Report by Stefan N, 2023](https://lore.kernel.org/linux-btrfs/CA+W5K0r4Jkhwm2ztJYwKQ1w91Cb0tObcd4PA6bLDOH18xbmYAg@mail.gmail.com/) (raid6) | code, same path for raid5 | scrub: [our series](https://lore.kernel.org/linux-btrfs/20261226161732.40677-1-caberliner@gmail.com/), 26 December 2026, [row 23](../README.md#problems-ideas-and-results). A replace still fails | find and delete the file, start again. Take the scrub status "aborted" seriously |
| 7 | **A disk that was gone for a moment comes back with a new name and is not used** ("File exists"), the pool runs without full redundancy. [2026](https://lore.kernel.org/linux-btrfs/7D53D77C-35BE-43E4-9C0D-B244DD395FF9@eaterofco.de/), [similar, 2025](https://lore.kernel.org/linux-btrfs/94f6f9ea-d65f-49db-9a20-a08cacdee7e7@suse.com/) | code | none found | watch `btrfs device stats`, mount again, full scrub. A scrub can't reliably find old data in `nodatacow` files |

## Medium

| # | Problem | Known from | Patch | Workaround |
|---|---|---|---|---|
| 8 | Space that was just freed is planned too early, the transaction aborts with "no space". Many large files deleted, many `fsync` at the same time | code, reproduced | [Umut Ulas Aydin, v4](https://lore.kernel.org/linux-btrfs/20261217201111.4005072-1-uaydin@amazon.de/), a smaller version is announced | keep space free, `sync` after deleting a lot |
| 9 | Adding a disk while the pool is written to: transaction aborts, read-only | code, seen in production on 6.1 | [Stanislav Zubenko, v1](https://lore.kernel.org/linux-btrfs/20261023-btrfs-device-add-race-v1-1-90cf05e8128f@external.gene.com/) | add disks only without writes and without a balance |
| 10 | Disk gone, `fsync`, crash, disk back: the old superblock can win, data saved with `fsync` is missing without a message. [Zhang Boyang, 2026](https://lore.kernel.org/linux-btrfs/20260714161044.7330-1-zhangboyang.id@gmail.com/) | code, reproduced with raid1 | draft only | leave out the failed disk at the first mount |
| 11 | The cleaner thread and the space reclaim wait for each other, unmount hangs | code, only seen on zoned | [Johannes Thumshirn, v5](https://lore.kernel.org/linux-btrfs/20261218182727.656258-1-johannes.thumshirn@wdc.com/) | keep space free |
| 12 | After an aborted transaction, saved data can be overwritten | code, reproduced with injected errors | Leo Martins, v3 [2/3](https://lore.kernel.org/linux-btrfs/e6101b86abf4462a909abf2d54691f4ba93d3780.1796691770.git.loemra.dev@gmail.com/) and [3/3](https://lore.kernel.org/linux-btrfs/be5b44413ae89cb08271cac3743633b5ca15a8a9.1796691770.git.loemra.dev@gmail.com/) | after "forced readonly" stop virtual machines and databases, reboot |
| 13 | Deleted files come back after a power cut, although the directory was synced with `fsync` | code | [Chris Down, v1](https://lore.kernel.org/linux-btrfs/cover.1796839761.git.chris@chrisdown.name/), v2 announced | `sync` instead of `fsync` |
| 14 | Interrupted snapshot deletion: every writable mount aborts. [Derek Lopes Oliveira, 2026](https://lore.kernel.org/linux-btrfs/DM6PR17MB26023E57C5429252C6D87A9CFE27A@DM6PR17MB2602.namprd17.prod.outlook.com/) | mail, 6.12 to 7.3.8, cause unknown | none found | mount read-only and save the data |
| 15 | I/O errors with virtual machine images, 512 byte direct I/O to `nodatacow` files | code, reproduced on arm64 with 64K pages, x86 unclear | [Breno Leitao, v2](https://lore.kernel.org/linux-btrfs/20261106-btrfs_page_cache-v2-1-f57575d0071d@debian.org/) | virtual disks with 4K blocks |

## Low

| # | Problem | Patch or report |
|---|---|---|
| 16 | `balance limit=N` skips everything if fewer than N chunks match, and reports success. Use `limit=..N` | [patch](https://lore.kernel.org/linux-btrfs/20261223133245.412104-1-27rabbitlt@gmail.com/) |
| 17 | Scrub reports "fixed up" although the write failed. Check `btrfs device stats` | [patch](https://lore.kernel.org/linux-btrfs/273c73599265203d74dda885dec9f5645609dd97.1795905947.git.wqu@suse.com/) |
| 18 | A commit counts as successful if only one disk could write its superblock | [patch, 2025](https://lore.kernel.org/linux-btrfs/3628565fc93b389ab9a68ac39d05ec296858a907.1756353444.git.wqu@suse.com/) |
| 19 | Error at the end of a replace: the replace stays "running", a balance can start anyway | patches by [Qu Wenruo](https://lore.kernel.org/linux-btrfs/7d7a7eb41156ecdde1e895ffeb1e926591045b21.1797832239.git.wqu@suse.com/) and [Christian Brauner](https://lore.kernel.org/linux-btrfs/20260616-work-btrfs-preexisting-fixes-v1-7-c4abe2f6d4f0@kernel.org/) |
| 20 | Memory error if a balance fails while the pool is written to | [patch](https://lore.kernel.org/linux-btrfs/20261222043729.116482-1-26031212468@stu.xidian.edu.cn/) |
| 21 | A paused scrub with `discard=sync` reports false errors, a replace is aborted | [patch](https://lore.kernel.org/linux-btrfs/2a4491b3f6906f32973c185eed20942c586ae403.1796866116.git.boris@bur.io/) |
| 22 | Two power cuts, two states with the same generation. Scrub after every crash | [report](https://lore.kernel.org/linux-btrfs/20260714161044.7330-2-zhangboyang.id@gmail.com/) |
| 23 | Kernel crash on a new balance after an old balance item was left behind, practically only when memory runs out | [patch](https://lore.kernel.org/linux-btrfs/20261105214738.111967-2-smish149@asu.edu/) |

## Test plan

After the work on the patch by Torstein Eide and the [write hole](write-hole.md): row 1, then the patches for rows 3, 4 and 12, then rows 6,
5 and 2, then 9 and 10. Row 2 has to be understood before a real pool is converted.
