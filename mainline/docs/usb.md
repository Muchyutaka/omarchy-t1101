# Mainline USB, NCM/ACM and rescue link

Status: USB is enabled for milestone 1; it is the only intended console/network
path.

## Hardware/DTS

- MUSB controller: `usb2@11200000` (`mediatek,mt6789-musb` /
  `mediatek,mtk-musb`), peripheral mode, high speed.
- PHY: `u2phy` enabled; TPHY at `11f40000`.
- USB-C TCPC: Richtek `rt1711h` on I2C0 (`i2c@11e00000`) at `0x4e`, IRQ GPIO69.
  Kept enabled for role detection; MUSB is forced peripheral for the gadget.
- Kernel config: `USB_MUSB_MEDIATEK`, `USB_CONFIGFS`,
  `USB_CONFIGFS_NCM`, `USB_CONFIGFS_ACM`, `USB_F_NCM`, `USB_F_ACM`,
  `USB_LIBCOMPOSITE`, `USB_GADGET` all built in.

## Initramfs rescue

If rootfs mount fails, `t1101-init` creates a configfs NCM gadget:

- VID/PID `1d6b:0104`
- NCM MACs `02:a1:b2:c3:d4:01` (tablet) / `...:02` (host)
- tablet IP `172.16.42.1/24`
- unauthenticated `busybox nc -lk -p 2323 -e busybox sh`
- logs to `/dev/kmsg` and `/dev/pmsg0`; PID1 parks forever.

If rootfs mounts, the rootfs systemd `omarchy-usb-gadget.service` owns the
link and SSH is available instead (master rootfs behavior).

## Expected milestone-1 check

```sh
/home/yutaka/t1101linux/omarchy-t1101/tools/host-usbnet.sh --wait
ssh root@172.16.42.1 'uname -r'
# expect 7.3.3-t1101
```

On the rescue path, use `nc 172.16.42.1 2323` instead.

## Current issue

No NCM/USB appears after `fastboot boot`; mainline fails before initramfs.
USB itself is not proven bad yet. Do not configure or flash USB/partition
changes to work around it.
