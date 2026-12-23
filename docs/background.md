# Background

Links marked with † could not be opened automatically and are described from
search results or a mirror only.

## Found while testing, already reported by others

- **Files confirmed by `fsync` are gone after a crash:** one disk has write errors for a moment, then the power fails, then all
  disks are back. btrfs can then use the old superblock of the disturbed disk. Reported by [Zhang
  Boyang](https://lore.kernel.org/linux-btrfs/20260605102607.23786-1-zhangboyang.id@gmail.com/) in June 2026 with a draft
  patch. In our VM tests on the unpatched base 0 of 10 confirmed files were left (raid1 in 2 runs, raid5 in 1), and
  10 of 10 if the disturbed disk was left out.

## Proposals to close the write hole

| Idea | Who | State |
|---|---|---|
| [Journal on a separate log disk](https://lore.kernel.org/linux-btrfs/20170801161439.13426-1-bo.li.liu@oracle.com) | Liu Bo, 2017 | RFC, not in the base |
| Write-intent bitmap ([RFC](https://lore.kernel.org/all/cover.1657004556.git.wqu@suse.com/T/)†, [v2 with recovery](https://lore.kernel.org/linux-btrfs/cover.1658726692.git.wqu@suse.com)): remember open stripes and repair the parity after a crash. Does not help if a disk is missing at that time. | Qu Wenruo, 2022 | not in the base |
| [Journal, RAID56J](https://lore.kernel.org/all/6a2d3909-edb1-96e8-4a29-d954a2ebdaef@gmx.com/T/)† | Qu Wenruo, 2022 | draft, not in the base |
| [RAID5 with raid stripe tree](https://ratatoskr.run/linux-btrfs/2026/06/17154227/t): copy-on-write parity | Johannes Thumshirn, 2026 | RFC |
| [data_io_size](https://ratatoskr.run/linux-btrfs/2026/06/17184152/t): only full-stripe writes | Qu Wenruo, 2026 | RFC, followed by RAID56_VSL from the same author |
| [RAID56_VSL](https://ratatoskr.run/linux-btrfs/2026/09/17502616/t): larger data blocks plus variable stripe length | Qu Wenruo, 2026 | first part posted, variable stripe length not implemented yet |
| Never place new data next to committed data in the same full stripe. No new disk format. | [Zygo Blaxell, 2016](https://lore.kernel.org/linux-btrfs/20160624163929.GE14667@hungrycats.org) | idea, no patch found; our [prototype in the VM](write-hole.md) |

The last idea is not ours. In 2009 Chris Mason already suggested to always write
full stripes ([mail by David Woodhouse](https://lore.kernel.org/linux-btrfs/1247323186.17045.15.camel@macbook.infradead.org)).
Zygo Blaxell described the rule in 2016 and said that it
[only needs a change of the extent allocator](https://lore.kernel.org/linux-btrfs/20161129035355.GQ8685@hungrycats.org).
Qu Wenruo objected that small files take a full stripe each, which leads to "no
space" errors with many disks ([2016](https://lore.kernel.org/linux-btrfs/07d2e8cf-fb23-b2f1-cc69-f329d8347301@cn.fujitsu.com)),
and that such a scheme needs garbage collection and reserved block groups
([2022](https://lore.kernel.org/linux-btrfs/928e46e3-51d2-4d7a-583a-5440f415671e@gmx.com)). The prototype confirms
the first point. Balance now collects the lost space, but nothing is reserved yet.

For comparison, mdadm closes the hole with a journal or a partial parity log.

## Fixed upstream

| Problem | Source |
|---|---|
| Small writes could turn repairable corruption into permanent damage | [RFC by Qu Wenruo, 2022](https://lore.kernel.org/all/20221025134824.GK5824@twin.jikos.cz/T/)†; the base verifies checksums before such a write |
| Parity scrub read nothing and silently left corrupt parity (tagged for 7.1 and later) | [patch by Mykola Lysenko, 2026](https://ratatoskr.run/linux-btrfs/2026/07/17271228/t); corrected in the base |
| Scrub returned success for a RAID56 stripe with errors | [CVE-2026-143380](https://www.cve.org/CVERecord?id=CVE-2026-143380)† |
| Freezing during add, remove or replace could leave the filesystem frozen | [series by Christian Brauner, 2026](https://ratatoskr.run/linux-btrfs/2026/06/17139020/t) |

## Reports from users

- [Crash during replace, not mountable afterwards](https://ratatoskr.run/linux-btrfs/2026/03/7628257/t) (RAID1, 6.19). A check added in 6.19 rejected the mount.
- [Not mountable after replace](https://ratatoskr.run/linux-btrfs/2026/01/7623481/t) (RAID10c3 as reported, 6.12). Replace state left on disk, cause and outcome not shown.

## Older overviews

- Zygo Blaxell, [How to use btrfs raid5 successfully(ish)](https://www.spinics.net/lists/linux-btrfs/msg102645.html)†
- [List of known BTRFS RAID 5/6 bugs?](https://lore.kernel.org/all/2685207.fCDoYgCM7x@t460-skr/T/)†
