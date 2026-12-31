# Mainline graphics/display and GPU (deferred)

Status: display and panel are disabled for milestone 1. GPU/Panfrost is
present in the DTS/patch series but not part of the milestone-1 test; it has not
been validated on T1101.

## Display hardware

- DSI: `dsi@14013000`, compatible `mediatek,dsi0`, `mediatek,mt6789-dsi`.
- Live panels: `icnl9951r` and `jd9366ts` entries in the vendor DT; the live
  boot marker selected `icnl9951r_fhd_dsi_vdo_hjr_hkc_90hz_x1101...`.
- The live `atag,videolfb-lcmname` reported `nt36672e_fhdp...`, so panel
  identity/timing must be confirmed before porting.
- Reset GPIO85, `tpreset` GPIO152, bias GPIO55/54; backlight via
  `soc/mtk_leds/backlight` (`lcd-backlight`, max 255).
- Framebuffer reservation: `0xfe41a000`, size `0x1bdd000`, live
  `vramSize=0x1be0000`. Touch/panel resolution is 1200×1920.

## Current DTS state

Disabled: `dsi0` + panel placeholder, `disp_pwm0`, `mutex`, `mipi_tx0`, `ovl0`,
`rdma0`, plus SMI/MMSYS consumers. No `simple-framebuffer` node. GPU
(`gpu@13000000`, Panfrost/MT6789) remains enabled in the source DTS but was
neutralized only in one binary test image; it is not milestone-1 validated.

## Framebuffer debug markers

The temporary `0002-t1101-fb-boot-markers.patch` writes colored bars to
`0xfe41a000` (stride 4800, width 1200) to localize early boot. Row/color map is
in `HANDOFF-T1101-MAINLINE.md` and `debugging-qemu.md`. This is diagnostics, not
a display driver.

## Next phase

1. Identify the real T1101 panel (icnl9951r vs nt36672e) from the live DT/stock
   modules and recover its init sequence/timing.
2. Port the DSI panel driver and enable `dsi0`/display pipeline.
3. Add backlight/PWM and a simple-framebuffer or DRM path for early console.
4. Validate Panfrost separately; GPU power domains/clocks may differ from
   Q25/itel. Keep it disabled until display/first-light is stable.

Do not use the master vendor DRM/Mali modules in mainline; they are ABI-bound
to GKI 5.10.
