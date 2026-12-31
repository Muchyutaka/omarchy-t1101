# Mainline audio (deferred)

Status: audio is disabled for milestone 1. No mainline T1101 audio driver or
routing is enabled.

## Hardware from the live/vendor DT

- PMIC codec: `mt6358codec` (MT6366 PMIC).
- Machine/sound: vendor `mt6789-mt6366-sound`, AFE and accdet.
- Amplifiers: four Awinic `aw87xxx_pa` nodes, on `i2c@11f00000` and
  `i2c@11eb1000`, addresses `0x58`/`0x5b`, reset GPIOs documented in
  `mainline/vendor-dt.md`.
- The T1101 UCM/vendor routing is the reference; do not copy it blindly.
- itel nodes (`foursemi,fs2105s`, sound machine) remain in the board DTS but
  are explicitly `status = "disabled"`.

## Current DTS state

- `&afe_sound` disabled.
- `/sound` machine disabled.
- itel amplifier disabled.
- Audio codec/accdet nodes exist under PMIC but are not wired to a working
  machine driver.

## Next phase

1. Port/verify the MT6789 AFE and MT6366 codec routes needed for speaker and
   mic.
2. Add a mainline Awinic amplifier driver or bind an existing one; verify all
   four amps and reset GPIOs.
3. Build a T1101-specific sound card/UCM and test speaker, mic, headset.
4. Do not enable audio before USB/rootfs/SSH milestone 1 is stable.

Reference: `mainline/vendor-dt.md`, `mainline/dts/mt6789-t1101.dts`, vendor
`mt6789-mt6366` UCM in the master rootfs (`rootfs/audio/`).
