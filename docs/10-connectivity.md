# Master connectivity (Wi-Fi/Bluetooth) implementation

Branch: `master` (vendor-kernel Omarchy).

## Status

Wi-Fi/Bluetooth use the stock MT6631/CONNSYS vendor modules and firmware from
the Android partitions. Current verified behavior is in
`docs/05-wifi-bluetooth.md` and `docs/WORKING-STATE.md`.

## Stack

```text
vendor CONNSYS/WMT modules + firmware
  -> mtk-wmt-init (static musl helper) initialises WMT
  -> mtk-bt-bridge for Bluetooth
  -> NetworkManager / BlueZ
  -> wifi-up/down, bt-up/down scripts
```

The modules are not loaded by the mainline kernel; master loads them through
the Android vendor ramdisk/rootfs module lists.

## Files

| Path | Purpose |
| --- | --- |
| `connectivity/prepare-build.sh` | Fetch/prepare Alpine/musl build environment. |
| `connectivity/build.sh` | Build static `mtk-wmt-init` and `mtk-bt-bridge`. |
| `connectivity/src/mtk-bmt-init.c` | WMT initialisation helper source. |
| `connectivity/src/mtk-bt-bridge.c` | Bluetooth bridge source. |
| `connectivity/scripts/wifi-up.sh`, `wifi-down.sh`, `wifi-up-reload.sh` | Wi-Fi lifecycle. |
| `connectivity/scripts/bt-up.sh`, `bt-down.sh` | Bluetooth lifecycle. |
| `connectivity/networkmanager/setup-network.py` | NetworkManager setup. |
| `connectivity/tests/` | Protocol tests with fake kernel/vendor interfaces. |
| `rootfs/onboard/load-conn-nowifi.list`, `load-extra.list` | Vendor connectivity modules loaded after rootfs. |
| `docs/05-wifi-bluetooth.md` | Authoritative Wi-Fi/BT notes/status. |

## Build/deploy

```sh
connectivity/prepare-build.sh
CLANG_DIR="$PWD/work/kernel/clang/r416183b" connectivity/build.sh
CLANG_DIR="$PWD/work/kernel/clang/r416183b" connectivity/tests/build-test.sh
```

Outputs go to `connectivity/out/` and are copied into the rootfs by
`rootfs/build-rootfs.sh`.

## Debugging

- Check `lsmod`, `dmesg | grep -iE 'wmt|conn|wlan|bt'`.
- `connectivity/scripts/wifi-up.sh` / `bt-up.sh` log their progress.
- Use the documented USB debug link for SSH; do not expose tablet services to
  untrusted networks.

## Limitations

- Firmware/modules are vendor/Android ABI-matched; replacing the kernel breaks
  them.
- CONNSYS/Wi-Fi is disabled and out of scope for mainline milestone 1.
