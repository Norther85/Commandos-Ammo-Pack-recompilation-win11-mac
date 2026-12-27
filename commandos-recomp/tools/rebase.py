#!/usr/bin/env python3
"""Put every module the game runs at its fixed VA, in <game>/work/rebased/.

One lifted module a game (tools/games.py), and it stays at its linked base,
0x00400000, so nothing is relocated. The step is kept (and named) as in the
other recompilations: it is where byte patches go. mss32.dll (Miles Sound
System) is not lifted: the 32-bit host loads it from the game folder.

    COMMANDOS_GAME=bel py -3 tools/rebase.py     # bel/game/ -> bel/work/rebased/
"""
import hashlib
import os
import sys
import pefile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))   # python -I leaves it out
from games import KNOWN, MODULES, ROOT, WORK  # noqa: E402

# Byte patches applied to the images, before lifting: (module, VA, the
# original bytes, the new ones). Each is checked against the original.
PATCHES = []


def rebase(raw, base):
    """The file's bytes with every HIGHLOW fixup applied for `base`."""
    pe = pefile.PE(data=raw)
    data = bytearray(pe.__data__)
    delta = (base - pe.OPTIONAL_HEADER.ImageBase) & 0xFFFFFFFF
    if delta:
        if not hasattr(pe, 'DIRECTORY_ENTRY_BASERELOC'):
            sys.exit('no relocations, cannot move to 0x%08X' % base)
        for blk in pe.DIRECTORY_ENTRY_BASERELOC:
            for e in blk.entries:
                if e.type == 3:                         # IMAGE_REL_BASED_HIGHLOW
                    off = pe.get_offset_from_rva(e.rva)
                    v = int.from_bytes(data[off:off + 4], 'little')
                    data[off:off + 4] = ((v + delta) & 0xFFFFFFFF).to_bytes(4, 'little')
                elif e.type != 0:
                    sys.exit('relocation type %d not handled' % e.type)
        off = pe.OPTIONAL_HEADER.get_file_offset() + 28  # ImageBase
        data[off:off + 4] = base.to_bytes(4, 'little')
    return bytes(data)


def find(game, name):
    for f in os.listdir(game):
        if f.lower() == name.lower():
            return os.path.join(game, f)
    sys.exit('%s not found in %s' % (name, game))


def main():
    game = os.path.join(ROOT, 'game')
    out = os.path.join(WORK, 'rebased')
    os.makedirs(out, exist_ok=True)
    for name, base in MODULES.items():
        raw = open(find(game, name), 'rb').read()
        digest = hashlib.sha256(raw).hexdigest()
        known = KNOWN.get(name, {})
        if known and digest not in known:
            print('warning: %s is not an exe this project knows (sha256 %s); addresses may differ' % (name, digest))
        elif known:
            print('%s: %s' % (name, known[digest]))
        img = bytearray(rebase(raw, base))
        pe = pefile.PE(data=bytes(img))
        for mod, va, old, new in PATCHES:
            if mod != name:
                continue
            off = pe.get_offset_from_rva(va - base)
            if img[off:off + len(old)] != old:
                sys.exit('%s 0x%08X: expected %s, found %s' % (mod, va, old.hex(), img[off:off + len(old)].hex()))
            img[off:off + len(new)] = new
        open(os.path.join(out, name), 'wb').write(img)
        size = pefile.PE(data=bytes(img)).OPTIONAL_HEADER.SizeOfImage
        print('%-14s 0x%08X-0x%08X' % (name, base, base + size))


if __name__ == '__main__':
    main()
