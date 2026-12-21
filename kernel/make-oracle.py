#!/usr/bin/env python3
"""make-oracle.py <stock-vmlinux.symvers> <out-dir> <module.ko|dir>...

Reads the stock vendor modules (not published in this repo) and emits:
  vendor-symbol-crcs.txt  CRC of every vmlinux symbol imported by a valid stock vendor module
  vendor-modules.txt      module basename, vermagic and source set

Only symbol names and CRC values are written; no module code. The generated files are
committed under kernel/oracle/ and checked by check-oracle.py in public CI.
"""
import os
import struct
import sys


def sections(data):
    if data[:4] != b"\x7fELF" or data[4] != 2 or data[5] != 1:
        raise ValueError("not a little-endian ELF64 file")
    shoff, = struct.unpack_from("<Q", data, 0x28)
    shentsize, shnum, shstrndx = struct.unpack_from("<HHH", data, 0x3A)
    hdrs = [struct.unpack_from("<IIQQQQIIQQ", data, shoff + i * shentsize) for i in range(shnum)]
    stroff = hdrs[shstrndx][4]
    out = {}
    for h in hdrs:
        name = data[stroff + h[0]:data.index(b"\0", stroff + h[0])].decode()
        out[name] = data[h[4]:h[4] + h[5]]
    return out


def versions(sec):
    for i in range(0, len(sec), 64):
        crc, = struct.unpack_from("<Q", sec, i)
        name = sec[i + 8:i + 64].split(b"\0", 1)[0].decode()
        yield name, crc & 0xFFFFFFFF


def vermagic(modinfo):
    for kv in modinfo.split(b"\0"):
        if kv.startswith(b"vermagic="):
            return kv[9:].decode()
    return "?"


def main():
    if len(sys.argv) < 4:
        sys.exit(__doc__)
    stock_path, outdir = sys.argv[1], sys.argv[2]
    stock = {}
    for line in open(stock_path):
        f = line.rstrip("\n").split("\t")
        stock[f[1]] = int(f[0], 16)
    stale = {"defrag_gc_ko.ko", "dev_gc.ko", "read_ahead.ko"}
    mods = []
    for p in sys.argv[3:]:
        if os.path.isdir(p):
            mods += [os.path.join(r, n) for r, _, ns in os.walk(p) for n in ns if n.endswith(".ko")]
        else:
            mods.append(p)
    mods = sorted(m for m in mods if os.path.basename(m) not in stale)
    crcs, conflicts, rows = {}, [], []
    for m in mods:
        path = m.replace("\\", "/")
        source = "vendor_boot" if "vendor_ramdisk_root" in path else "vendor_dlkm"
        s = sections(open(m, "rb").read())
        mg = vermagic(s.get(".modinfo", b""))
        rows.append((os.path.basename(m), mg, source))
        for name, crc in versions(s.get("__versions", b"")):
            if name not in stock:
                continue
            if name in crcs and crcs[name] != crc:
                conflicts.append((name, crcs[name], crc, m))
            crcs[name] = crc
            if crc != stock[name]:
                conflicts.append((name, stock[name], crc, m))
    os.makedirs(outdir, exist_ok=True)
    with open(os.path.join(outdir, "vendor-symbol-crcs.txt"), "w") as f:
        for name in sorted(crcs):
            f.write(f"0x{crcs[name]:08x}\t{name}\n")
    with open(os.path.join(outdir, "vendor-modules.txt"), "w") as f:
        for name, mg, source in rows:
            f.write(f"{name}\t{mg}\t{source}\n")
    magics = sorted({r[1] for r in rows})
    print(f"modules={len(rows)} vmlinux_symbols={len(crcs)} stock_symbols={len(stock)} conflicts={len(conflicts)}")
    print("vermagic:", " | ".join(magics))
    for c in conflicts[:20]:
        print("CONFLICT", c)
    sys.exit(1 if conflicts else 0)


if __name__ == "__main__":
    main()
