#!/usr/bin/env python3
"""abicmp.py <stock-vmlinux.symvers> <built-vmlinux.symvers> [allowed-missing.txt]

Compares symbol CRCs. Exit 1 if any stock symbol is missing (except those listed in the
optional allowed-missing file) or changed. Extra symbols in the built kernel do not break
existing vendor modules and are reported only.
"""
import sys


def load(p):
    d = {}
    for line in open(p):
        f = line.rstrip("\n").split("\t")
        if len(f) >= 2:
            d[f[1]] = (f[0], f[2] if len(f) > 2 else "", f[3] if len(f) > 3 else "")
    return d


def main():
    if len(sys.argv) not in (3, 4):
        sys.exit(__doc__)
    s = load(sys.argv[1])
    m = load(sys.argv[2])
    allowed = set()
    if len(sys.argv) == 4:
        for line in open(sys.argv[3]):
            line = line.split("#", 1)[0].strip()
            if line:
                allowed.add(line)
    ident = [k for k in s if k in m and s[k] == m[k]]
    changed = [k for k in s if k in m and s[k] != m[k]]
    missing_all = [k for k in s if k not in m]
    missing = [k for k in missing_all if k not in allowed]
    allowed_missing = [k for k in missing_all if k in allowed]
    added = [k for k in m if k not in s]
    print(f"stock={len(s)} mine={len(m)} identical={len(ident)} changed={len(changed)} missing={len(missing)} "
          f"allowed_missing={len(allowed_missing)} added={len(added)}")
    for k in changed[:50]:
        print("CHANGED", k, s[k], m[k])
    for k in missing[:50]:
        print("MISSING", k)
    for k in allowed_missing:
        print("ALLOWED_MISSING", k)
    for k in added[:50]:
        print("ADDED", k)
    sys.exit(1 if changed or missing else 0)


if __name__ == "__main__":
    main()
