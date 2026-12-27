#!/usr/bin/env python3
"""Disassemble the game's code at a VA, following a leading jmp thunk.

    COMMANDOS_GAME=bel py -3 tools/disasm_at.py 0x0044AEA0 [count]
"""
import os
import sys

import capstone
import pefile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))   # python -I leaves it out
from games import MODULES, WORK  # noqa: E402

pe = pefile.PE(os.path.join(WORK, 'rebased', next(iter(MODULES))))
va, n = int(sys.argv[1], 16), int(sys.argv[2]) if len(sys.argv) > 2 else 80
base = pe.OPTIONAL_HEADER.ImageBase
md = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_32)
code = lambda a: pe.get_data(a - base, 0x4000)
first = next(md.disasm(code(va), va))
if first.mnemonic == 'jmp' and first.op_str.startswith('0x'):
    print('; thunk -> ' + first.op_str)
    va = int(first.op_str, 16)
for i, ins in enumerate(md.disasm(code(va), va)):
    if i >= n:
        break
    print('%08X  %-8s %s' % (ins.address, ins.mnemonic, ins.op_str))
