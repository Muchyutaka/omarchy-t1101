# Mainline storage / UFS and rootfs mount

Status: UFS is enabled; rootfs mount is the milestone-1 target, but hardware
boot currently fails before initramfs, so UFS has not been exercised.

## DTS

- `ufs@11270000`, `mediatek,mt6789-ufshci` + `mediatek,mt8183-ufshci`.
- `ufsphy` disabled; `phys` property deleted in the board DTS.
- `vcc-supply = &mt6366_vemc_reg`.
- T1101 UFS clocks:
  `CLK_IFRAO_UFS`, `UFS_SAP_BCLK`, `UNIPRO_TICK`, `UNIPRO_SYSCLK`, `UFS_AES`,
  `CLK_TOP_AES_UFSFDE`, `CLK_TOP_UFS`, `CLK_TOP_UFS_SEL`.
- `clock-names`: `ufs`, `ufs_mp`, `unipro_tick`, `unipro_sys`, `ufs_aes`,
  `ufsfde_ck`, `ufs_ck`, `ufs_sel`.
- `mediatek,ufs-disable-mcq` and `mediatek,ufs-broken-vcc` retained from the
  itel reference.

## Initramfs rootfs detection

`mainline/initramfs/t1101-init`:

1. Scans `/sys/class/block/*/uevent` for `PARTNAME=userdata`.
2. Creates `/dev/<node>` from `MAJOR`/`MINOR` if devtmpfs did not.
3. Fallback: `blkid -L omarchy-root`.
4. Waits up to 60 s, mounts ext4 `rw,noatime` on `/newroot`.
5. Moves `/dev /proc /sys`, unmounts tmpfs, `switch_root /newroot /sbin/init`.

The existing rootfs on `userdata` is the ALARM/Omarchy ext4 root; do not flash
or recreate it.

## Current issue

The only observed early failure is before initramfs; UFS logs are not available
yet. Once initramfs is reached, check `ls /sys/class/block`,
`cat /sys/class/block/*/uevent`, and `dmesg | grep -i ufs`.

## Recovery constraints

Rootfs/userdata is not part of the mainline test. Never write `userdata` while
debugging; the stock ROM does not contain the Omarchy rootfs.
