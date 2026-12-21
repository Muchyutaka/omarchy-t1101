# T1101 Wi-Fi and Bluetooth bring-up

The T1101 stock vendor stack uses MediaTek connsys modules and firmware. The project keeps the proprietary firmware and `.ko` files on the device; public sources contain only module-name lists and userspace helper code.

## Build/boot integration

- `rootfs/onboard/load-conn-nowifi.list` loads the T1101 connsys dependency closure but intentionally does not preload `wmt_chrdev_wifi` or `wlan_drv_gen4m_6789`.
- `connectivity/prepare-build.sh` fetches pinned Android clang and authenticated Alpine musl development files; `connectivity/build.sh` produces static aarch64 `mtk-wmt-init` and `mtk-bt-bridge` binaries.
- `wifi-up.sh` runs the loader stage before inserting the Wi-Fi driver modules because the driver latches the connsys EMI base during module initialization.
- Firmware lookup is pointed at `/vendor/firmware` before connsys modules load. `nvdata` is mounted read-only when used.
- `hw-up.sh` calls Wi-Fi and Bluetooth helpers after the vendor module lists load. Failures are logged but do not prevent the rest of the Linux boot.

## Status and limits

The T1101 stock firmware and module names were inspected and dependencies were audited against the extracted vendor ramdisk/dlkm. The static helper binaries are compiled by the rootfs workflow, but are not yet shipped in a verified rootfs artifact and have not been tested on T1101 hardware. Do not describe Wi-Fi association, Bluetooth pairing/audio, P2P/AP, suspend/resume, or USB behavior as verified for this port until the device is connected and tested.

No vendor firmware, NVRAM/NVDATA, Android system image, or proprietary module is included in the repository or rootfs artifact.
