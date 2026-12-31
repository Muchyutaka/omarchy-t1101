# Mainline connectivity: CONNSYS/Wi-Fi/Bluetooth (deferred)

Status: disabled/out of scope for milestone 1.

## Hardware

- Wi-Fi/BT: MediaTek MT6631 CONNSYS; vendor modules/firmware live in
  `vendor_dlkm`/vendor partitions.
- Vendor DT has `consys`, `wifi@18000000`, `consys_emi` reservations and
  WMT/EMI nodes.
- T1101 live reserved map includes `consys_emi@7d000000` (5 MiB) and
  `wifi@bf000000` (6 MiB), matching the board DTS.

## Current board DTS

- `consys` disabled.
- `wifi@18000000` disabled.
- CONNSYS/Wi-Fi/BT are not enabled; the stock vendor `.ko` modules cannot be
  loaded into mainline (they are ABI-bound to the vendor GKI kernel).

## Next phase

1. Port the MT6631/CONNSYS mainline driver stack or adapt the vendor/out-of-tree
   modules to mainline 7.3.
2. Recover T1101 EMI address/firmware paths and WMT initialization from the
   vendor DT/modules.
3. Keep CONNSYS disabled until USB/SSH milestone 1 is stable; a probe wedge can
   prevent boot/console.

Reference: `mainline/vendor-dt.md`, Q25 `consys`/WMT patches if applicable, and
master `connectivity/` for the vendor userspace bridge design.
