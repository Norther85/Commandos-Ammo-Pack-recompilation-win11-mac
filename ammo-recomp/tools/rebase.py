#!/usr/bin/env python3
"""Put every module Commandos: Beyond the Call of Duty runs at its fixed VA, in work/rebased/.

COMAN_MP.EXE (Pyro Studios, GOG 2009 build, MSVC 8.0) is the only lifted module, and it
stays at its linked base, 0x00400000, so nothing is relocated. The step is
kept (and named) as in discworld-recomp and shogo-recomp: it is where byte
patches go, and catalog.py and run_lift.py read MODULES from here.
mss32.dll (Miles Sound System) is not lifted: the 32-bit host loads it
natively from the game folder.

    py -3 tools/rebase.py            # game/ -> work/rebased/
"""
import hashlib
import os
import sys
import pefile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)

# module -> base. Keep in step with src/runtime/host.c.
MODULES = {
    'coman_mp.exe': 0x00400000,   # linked base: unchanged
}
# The exe this project was made with: the GOG release of Beyond the Call of
# Duty (setup_commandos_-_beyond_the_call_of_duty_1.1_(23150).exe), coman_mp.exe
# linked 2009-09-10. Other versions need the addresses in host.c checked.
KNOWN = {'coman_mp.exe': '513df4d9d5e165fd57d295d3c137bacbb00fc344eca472ba4ef627c89b776367'}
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
    out = os.path.join(ROOT, 'work', 'rebased')
    os.makedirs(out, exist_ok=True)
    for name, base in MODULES.items():
        raw = open(find(game, name), 'rb').read()
        digest = hashlib.sha256(raw).hexdigest()
        if KNOWN.get(name) and digest != KNOWN[name]:
            print('warning: %s is not the known retail exe (sha256 %s); addresses may differ' % (name, digest))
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
