#!/usr/bin/env python3
"""check-oracle.py <built-vmlinux.symvers> <vendor-symbol-crcs.txt>

Every stock vendor module's vmlinux import must exist in the newly built kernel with the
same CRC (CONFIG_MODVERSIONS). Exit 1 on any missing or changed symbol.
"""
import sys


def load(p):
    d = {}
    for line in open(p):
        f = line.rstrip("\n").split("\t")
        if len(f) >= 2:
            d[f[1]] = int(f[0], 16)
    return d


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    built = load(sys.argv[1])
    oracle = load(sys.argv[2])
    missing = sorted(s for s in oracle if s not in built)
    changed = sorted((s, oracle[s], built[s]) for s in oracle if s in built and oracle[s] != built[s])
    print(f"oracle symbols={len(oracle)} built symbols={len(built)} missing={len(missing)} changed={len(changed)}")
    for s in missing[:50]:
        print("MISSING", s)
    for s, a, b in changed[:50]:
        print("CHANGED", s, f"oracle=0x{a:08x}", f"built=0x{b:08x}")
    sys.exit(1 if missing or changed else 0)


if __name__ == "__main__":
    main()
