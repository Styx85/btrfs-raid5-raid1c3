# Background

Links marked with † could not be opened automatically and are described from
search results or a mirror only.

## Proposals to close the write hole

| Idea | Who | State |
|---|---|---|
| [Write-intent bitmap](https://lore.kernel.org/all/cover.1657004556.git.wqu@suse.com/T/)†: remember open stripes and repair the parity after a crash. Does not help if a disk is missing at that time. | Qu Wenruo, 2022 | not in the base |
| [Journal, RAID56J](https://lore.kernel.org/all/6a2d3909-edb1-96e8-4a29-d954a2ebdaef@gmx.com/T/)† | Qu Wenruo, 2022 | draft, not in the base |
| [RAID5 with raid stripe tree](https://ratatoskr.run/linux-btrfs/2026/06/17154227/t): copy-on-write parity | Johannes Thumshirn, 2026 | RFC |
| [data_io_size](https://ratatoskr.run/linux-btrfs/2026/06/17184152/t): only full-stripe writes | Qu Wenruo, 2026 | RFC, followed by RAID56_VSL from the same author |
| [RAID56_VSL](https://ratatoskr.run/linux-btrfs/2026/09/17502616/t): larger data blocks plus variable stripe length | Qu Wenruo, 2026 | first part posted, variable stripe length not implemented yet |
| Never place new data next to committed data in the same full stripe. No new disk format. | this project | [prototype in the VM](../README.md#write-hole-prototype) |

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
