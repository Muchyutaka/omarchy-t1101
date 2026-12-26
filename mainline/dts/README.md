# Board devicetree

No T1101 board DTS is committed yet. This directory is reserved for
`mt6789-t1101.dts` and any panel/touch/audio include files.

Starting points:

- `refs/zinwa-q25-linux/devicetree/mt8781-zinwa-q25.dts`
- `refs/itel-rs4-linux/devicetree/mt6789-itel-s666ln.dts`
- `refs/itel-rs4-linux/devicetree/mt6789.dtsi`
- `refs/zinwa-q25-linux/devicetree/vendor-q20_v12_factory.dts`

Do not copy the Q25 or RS4 board layer verbatim. Keep their SoC plumbing and
replace the board nodes using the T1101 vendor DT. The hardware checklist is in
`../hardware.md`.

The first milestone is a DTS that compiles and reaches a console, not a
fully featured tablet.
