# T1101 Linux — current working state (2026-12-23)

This is the known-good state after the first successful hardware boot. It is a
snapshot, not a claim that everything is finished.

## Flash state

Main was selected in Morpheus (`fastboot oem rom list` → `1: Main, active`,
slot `a`) before flashing. In that state the normal names are Main's and ROM 2
is parked as `r2_*`.

Written to Main only:
- `userdata` ← `rootfs.sparse.img` (16 GiB ext4 image, grew to 92 GB used / ~100 GB partition)
- `boot_a` ← `boot-linux.img` (rebuilt GKI 5.10.237, built-in stage0)

Also written: **shared `init_boot_b` (sdc57)** ← rescue cpio during debugging,
then zeroed again. All other partitions, including every `m2_*` / `r2_*`
partition, `super`, `vendor_boot`, `dtbo`, `vbmeta`, `metadata`, LK, preloader
and shared firmware partitions, remain untouched. ROM 2 / HyperOS boots
normally.

## What works

| Item | State |
|---|---|
| Boot chain: kernel → stage0 → stage1 → systemd → Omarchy desktop | ✅ |
| USB debug gadget: `172.16.42.1`, host side `172.16.42.2` | ✅ |
| Display, backlight preset, power + volume buttons | ✅ |
| USB mouse | ✅ after `no_hardware_cursors=true` (MediaTek cursor-plane corruption) and OTG re-plug |
| Touch | ✅ after firmware fix (was dead: `chipone_ts_fw_01.bin` not found) |
| Wi-Fi | ✅ `wlan0` connected to Sibejo5G, internet OK |
| On-screen keyboard | ✅ squeekboard 1.43.1, auto-shows on text-field focus (`fcitx5` masked, US layout + a11y set by `start-osk.sh`); Super+K toggles manually |
| Lock screen | ✅ PAM config created; password set for `hypr` |
| Root SSH (key only) | ✅ |
| Rootfs grew to fill userdata | ✅ |
| 84 vendor modules loaded with no failures | ✅ |
| Sound card detected (`mt6789-mt6366`, 3 PCM devices) | ✅ |
| Bluetooth audio (soundcore R50i) | ✅ pairs and plays correct stereo L/R with no PipeWire filters |
| Speaker output | ✅ works via HPL/HPR `LoudSPK Playback` + `Ext_Speaker_Amp Switch` (Transsion switches refuse writes on this build) |
| Battery percentage | ✅ `fgd-kernel-mode` netlink handshake; in-kernel GM3.0 gauge active |
| Battery icon / design capacity | ✅ patched `upowerd` 1.91.5 reads `charger/status=Full` to report `fully-charged` at termination, corrects 10× small `charge_full_design`, and uses fixed `constant_charge_voltage` (4.4 V) as design voltage so size stays 35.2 Wh (was drifting 33–35 Wh with `voltage_now`); `omarchy-battery-status` skips the 0 Wh `tran-auto-test` supply; udev ignores bogus always-online `mtk-*` supplies so `OnBattery` and the shell icon follow the real charger |
| Rotation | ✅ auto-rotate via `tablet-orientation` (sc7a20_acc / hf_manager); Super+R still flips manually |
| Hall smart cover | ✅ `hall-cover.py` watches `hall_1` (`/dev/input/event5`, 24-byte `<QQHHI` evdev); `0xFD DOWN` (cover closed) → DPMS off, `0xFC DOWN` (cover open) → DPMS on. Physically verified both directions. |
| 3-finger swipe | ✅ `three-finger-workspace.py` watches `mtk-tpd` (`/dev/input/event4`); 3-finger horizontal swipe left → previous workspace (`r-1`), right → next (`r+1`). Rotation-aware via `tablet-transform`. Physically verified both directions. |
| OTG host | ✅ automatic: `otg-auto.service` watches extcon and switches to host on `USB-HOST=1`, back to device when unplugged. `Super+O` still toggles manually. Boots in device mode; USB debug link returns when no OTG adapter is connected. Re-plug the USB device after a switch. |
| Suspend/resume, camera | ❌ not implemented / untested |
| Battery helper | ✅ `fgd-kernel-mode` installed from CI helper artifact, unit enabled |

## Fixes applied on the tablet (must be in future rootfs builds too)

- `/vendor/firmware` bind-mounted read-only at `/lib/firmware/updates` inside
  `hw-up.sh`, so kernel `request_firmware()` finds touch and amp firmware.
  The kernel ignores `firmware_class.path` for direct loads on this device.
- Wi-Fi bring-up runs once; Bluetooth only runs after Wi-Fi succeeds. A second
  WMT `SOC_HW_INIT` panics the kernel in `wmt_drv`'s devapc callback.
- `omarchy-hw.service` no longer orders after `local-fs.target` (ordering cycle
  with zram swap).
- Omarchy lock-screen PAM config created by `omarchy-apply-lock`.
- T1101 audio UCM (this repo's `rootfs/audio/`) installed in
  `/usr/share/alsa/ucm2/MediaTek/mt6789-mt6366/`; PipeWire shows
  `Built-in Audio Tablet speakers`.

All fixes are committed to `master` (commits `cac6912`, `1e51148`, `0edb75e`,
`970f9af`, `2814086`, and later). The rootfs image flashed today is from an
earlier build, so missing fixes were installed live over SSH.

## Rollback if needed

With Main active in fastboot:

```sh
fastboot flash boot_a /home/yutaka/t1101linux/work/preflight-main/m2_boot.img
```

That `m2_boot.img` is Main's live boot captured while ROM 2 was active (it is
Main's, not ROM 2's — `m` = Main). Restore Android data with TECNO recovery's
factory reset on Main; never wipe from ROM 2.

## Open work

3. Verify first boot of a fresh rootfs with all fixes built in (especially
   `fgd-kernel-mode`, GPU payload, hall cover and 3-finger swipe).
