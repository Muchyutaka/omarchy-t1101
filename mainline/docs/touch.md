# Mainline touch (deferred)

Status: touch is disabled for milestone 1. The T1101 touch controller is not
yet supported in mainline.

## Hardware from the live T1101 DT

- Controller: Jadard, compatible `jadard,jdcommon` + `adaptive-touchscreen`.
- Bus: SPI0 `spi0@1100a000`, CS0, max 8 MHz.
- IRQ: GPIO9; reset: GPIO152.
- Resolution: 1200×1920 (x=1199, y=1919), 32×50 sense, cascade supported.
- The itel FT8057S touch node in the base DTS is a placeholder and must not be
  used for T1101.

## Current DTS state

- `&spi0` disabled.
- `touchscreen@0` (FocalTech FT8057S) disabled.
- Touch pinctrl state remains defined but unused.

## Next phase

1. Find/port a mainline Jadard SPI driver matching the vendor protocol.
2. Add the Jadard node on SPI0 with IRQ GPIO9, reset GPIO152, proper
   pinctrl/regulator states.
3. Verify coordinates/rotation against the 1200×1920 panel and add to the
   userspace input stack.
4. Keep disabled until display or at least USB/SSH milestone 1 works.

Reference: `mainline/vendor-dt.md` (display/touch table) and live DT dumps in
the master-era notes if still available.
