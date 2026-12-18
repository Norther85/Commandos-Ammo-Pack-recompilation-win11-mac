#!/usr/bin/env python3
"""How much of COMAN_MP.EXE (Beyond the Call of Duty) is Behind Enemy Lines' code.

Each catalogued function of both exes is disassembled and reduced to a
fingerprint that does not depend on where things sit: the mnemonics and
operands, with every address inside the image (call and jump targets, globals,
string and vtable pointers) replaced by a placeholder. A BCD function whose
fingerprint also occurs in BEL is "shared" (the same source, moved by the
linker); the rest are new or changed. Imports and strings are compared too.

    py -3 tools/compare_bel.py [--bel ..\\..\\commandos1\\commandos-recomp]
Needs work/coman_mp.exe.functions.json (tools/catalog.py) here and
work/Comandos.exe.functions.json in the BEL project. Writes
work/compare_bel.json (per-function result) and prints the summary that
docs/bel-vs-bcd.md quotes.
"""
import argparse
import collections
import hashlib
import json
import os
import re
import sys

import pefile
from capstone import Cs, CS_ARCH_X86, CS_MODE_32

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
HEX = re.compile(r'0x[0-9a-f]+')


class Image:
    def __init__(self, path, catalog):
        self.pe = pefile.PE(path)
        self.base = self.pe.OPTIONAL_HEADER.ImageBase
        self.size = self.pe.OPTIONAL_HEADER.SizeOfImage
        self.mem = self.pe.get_memory_mapped_image()
        self.funcs = [f for f in json.load(open(catalog))['functions']]
        self.loose = False
        self.iat = {}
        for d in self.pe.DIRECTORY_ENTRY_IMPORT:
            for i in d.imports:
                self.iat[i.address] = '%s!%s' % (d.dll.decode().lower(),
                                                 i.name.decode() if i.name else '#%d' % i.ordinal)

    def norm(self, op):
        def sub(m):
            v = int(m.group(), 16)
            if v in self.iat:
                return self.iat[v]          # an import keeps its name
            if self.base <= v < self.base + self.size:
                return 'A'                  # any address in the image
            return m.group()
        return HEX.sub(sub, op)

    def fingerprint(self, md, f):
        a, n = f['address'], f.get('size') or 0
        code = self.mem[a - self.base:a - self.base + n]
        out = []
        for i in md.disasm(code, a):
            out.append(i.mnemonic if self.loose else i.mnemonic + ' ' + self.norm(i.op_str))
        return hashlib.sha1('\n'.join(out).encode()).hexdigest(), len(out)

    def strings(self):
        s = set()
        for m in re.finditer(rb'[\x20-\x7e]{6,}', self.mem):
            s.add(m.group())
        return s


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--bel', default=os.path.join(ROOT, '..', '..', 'commandos1', 'commandos-recomp'))
    ap.add_argument('--min-size', type=int, default=16, help='skip functions smaller than this (bytes)')
    ap.add_argument('--loose', action='store_true',
                    help='mnemonics only: also matches a function whose registers, offsets or constants changed')
    args = ap.parse_args()
    work = os.path.join(ROOT, 'work')
    bcd = Image(os.path.join(work, 'rebased', 'coman_mp.exe'), os.path.join(work, 'coman_mp.exe.functions.json'))
    bel = Image(os.path.join(args.bel, 'work', 'rebased', 'Comandos.exe'),
                os.path.join(args.bel, 'work', 'Comandos.exe.functions.json'))
    md = Cs(CS_ARCH_X86, CS_MODE_32)
    bcd.loose = bel.loose = args.loose

    def table(img):
        t = {}
        for f in img.funcs:
            if f.get('is_thunk') or f.get('entry_kind') == 'alias' or (f.get('size') or 0) < args.min_size:
                continue
            t[f['address']] = (img.fingerprint(md, f), f['size'])
        return t

    tb, te = table(bcd), table(bel)
    bel_by_fp = collections.defaultdict(list)
    for a, ((fp, _), _) in te.items():
        bel_by_fp[fp].append(a)
    shared = {a: bel_by_fp[fp] for a, ((fp, _), _) in tb.items() if fp in bel_by_fp}
    bcd_fps = {fp for (fp, _), _ in tb.values()}
    bytes_bcd = sum(s for _, s in tb.values())
    bytes_shared = sum(tb[a][1] for a in shared)
    only_bel = [a for a, ((fp, _), _) in te.items() if fp not in bcd_fps]

    sb, se = bcd.strings(), bel.strings()
    res = {
        'bcd_functions': len(bcd.funcs), 'bel_functions': len(bel.funcs),
        'compared_bcd': len(tb), 'compared_bel': len(te), 'min_size': args.min_size,
        'shared_functions': len(shared), 'shared_bytes': bytes_shared, 'compared_bytes_bcd': bytes_bcd,
        'bcd_only_functions': len(tb) - len(shared), 'bel_only_functions': len(only_bel),
        'strings_bcd': len(sb), 'strings_bel': len(se), 'strings_shared': len(sb & se),
        'shared': {'0x%08X' % a: ['0x%08X' % b for b in v] for a, v in sorted(shared.items())},
        'bcd_only': ['0x%08X' % a for a in sorted(set(tb) - set(shared))],
        'bel_only': ['0x%08X' % a for a in sorted(only_bel)],
    }
    json.dump(res, open(os.path.join(work, 'compare_bel%s.json' % ('_loose' if args.loose else '')), 'w'), indent=1)
    pct = lambda a, b: 100.0 * a / b if b else 0.0  # noqa: E731
    print('catalogued functions   BCD %6d   BEL %6d' % (len(bcd.funcs), len(bel.funcs)))
    print('compared (>= %d bytes, no thunks or aliases)  BCD %6d   BEL %6d' % (args.min_size, len(tb), len(te)))
    print('BCD functions identical to a BEL one: %d (%.1f%%), %.1f%% of compared code bytes'
          % (len(shared), pct(len(shared), len(tb)), pct(bytes_shared, bytes_bcd)))
    print('BCD-only (new or changed): %d     BEL-only (dropped or changed): %d' % (len(tb) - len(shared), len(only_bel)))
    print('strings (>= 6 chars)   BCD %d   BEL %d   shared %d (%.1f%% of BCD)'
          % (len(sb), len(se), len(sb & se), pct(len(sb & se), len(sb))))
    # The largest BCD-only functions: where to look first.
    big = sorted(((tb[a][1], a) for a in set(tb) - set(shared)), reverse=True)[:15]
    print('largest BCD-only functions:')
    for size, a in big:
        print('  sub_%08X  %6d bytes' % (a, size))


if __name__ == '__main__':
    sys.exit(main())
