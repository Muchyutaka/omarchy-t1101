#!/usr/bin/python3
"""Dump an FDT (or an Android DTB table containing one) as a node tree."""
import struct
import sys

FDT_BEGIN_NODE = 1
FDT_END_NODE = 2
FDT_PROP = 3
FDT_NOP = 4
FDT_END = 9


def be32(data, off):
    return struct.unpack_from(">I", data, off)[0]


def find_fdt(data):
    if data[:4] == b"\xd0\x0d\xfe\xed":
        return 0
    # Android DTB table: find the first valid FDT magic inside the blob.
    pos = data.find(b"\xd0\x0d\xfe\xed")
    return pos if pos >= 0 else None


def dump(data, base):
    off_struct = base + be32(data, base + 8)
    off_strings = base + be32(data, base + 12)
    total = be32(data, base + 4)
    end = min(len(data), base + total)
    path = []
    pos = off_struct
    while pos < end:
        token = be32(data, pos)
        pos += 4
        if token == FDT_BEGIN_NODE:
            endname = data.index(0, pos)
            name = data[pos:endname].decode("utf-8", "replace")
            pos = (endname + 4) & ~3
            path.append(name or "/")
            print("NODE " + "/".join(path))
        elif token == FDT_END_NODE:
            if path:
                path.pop()
        elif token == FDT_PROP:
            length = be32(data, pos)
            nameoff = be32(data, pos + 4)
            pos += 8
            value = data[pos:pos + length]
            pos = (pos + length + 3) & ~3
            endname = data.index(0, off_strings + nameoff)
            name = data[off_strings + nameoff:endname].decode("utf-8", "replace")
            rendered = value.rstrip(b"\0").decode("utf-8", "replace")
            printable = all(32 <= b < 127 or b in (9, 10, 13, 0) for b in value)
            if printable and value:
                text = rendered.replace("\n", "\\n")
                print(f"PROP {'/'.join(path)} {name} = {text!r}")
            else:
                print(f"PROP {'/'.join(path)} {name} = <{value.hex()}>")
        elif token == FDT_NOP:
            continue
        elif token == FDT_END:
            break
        else:
            raise SystemExit(f"bad token {token:#x} at {pos - 4:#x}")


def main():
    if len(sys.argv) != 2:
        raise SystemExit(f"usage: {sys.argv[0]} FILE")
    data = open(sys.argv[1], "rb").read()
    base = find_fdt(data)
    if base is None:
        raise SystemExit("no FDT magic found")
    dump(data, base)


if __name__ == "__main__":
    main()
