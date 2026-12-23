# T1101 Wi-Fi and Bluetooth bring-up

The T1101 stock vendor stack uses MediaTek connsys modules and firmware. The project keeps the proprietary firmware and `.ko` files on the device; public sources contain only module-name lists and userspace helper code.

## Build/boot integration

- `rootfs/onboard/load-conn-nowifi.list` loads the T1101 connsys dependency closure but intentionally does not preload `wmt_chrdev_wifi` or `wlan_drv_gen4m_6789`.
- `connectivity/prepare-build.sh` fetches pinned Android clang and authenticated Alpine musl development files; `connectivity/build.sh` produces static aarch64 `mtk-wmt-init` and `mtk-bt-bridge` binaries.
- `wifi-up.sh` runs the loader stage before inserting the Wi-Fi driver modules because the driver latches the connsys EMI base during module initialization.
- `/vendor/firmware` is bind-mounted read-only at `/lib/firmware/updates` in `hw-up.sh` before the driver modules load; the kernel loader ignores `firmware_class.path` for direct loads on this device. `nvdata` is mounted read-only when used.
- `hw-up.sh` calls Wi-Fi and Bluetooth helpers after the vendor module lists load. Failures are logged but do not prevent the rest of the Linux boot.

## Status and limits

Wi-Fi and Bluetooth work on the T1101: `wlan0` connects and routes traffic, and a soundcore R50i headset pairs and plays stereo. The helpers are built by the rootfs workflow and shipped in the rootfs artifact. P2P/AP modes, suspend/resume, and USB role changes remain unverified.

No vendor firmware, NVRAM/NVDATA, Android system image, or proprietary module is included in the repository or rootfs artifact.
