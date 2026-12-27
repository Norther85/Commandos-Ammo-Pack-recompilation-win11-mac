# Behind Enemy Lines vs. Beyond the Call of Duty: the two exes

What the expansion's exe shares with Behind Enemy Lines (BEL), and what
differs, as far as the recompilation is concerned. Both are the 2009 digital
re-releases (the ones GOG sells as the *Commandos Ammo Pack*).

| | BEL | Beyond the Call of Duty (BCD) |
|---|---|---|
| Exe | `comandos.exe`, 3,715,072 bytes | `coman_mp.exe`, 3,133,440 bytes |
| SHA-256 | `349fab97a81f0e1403adaac410d38a08b0bb92f8399405715e6e0c640a2d0dd7` | `513df4d9d5e165fd57d295d3c137bacbb00fc344eca472ba4ef627c89b776367` |
| Linked | 2009-09-03 13:38 UTC | 2009-09-10 14:00 UTC |
| Linker | MSVC 8.0 (VS 2005) | MSVC 8.0 (VS 2005) |
| Base, relocations | 0x00400000, none | 0x00400000, none |
| Sections | `.text .rdata .data .idata .rsrc` | `.text .rdata .data .rsrc` (imports in `.rdata`) |
| `.text` size | 0x2D9040 | 0x281FCD |
| Image | 0x00400000-0x007E9000 | 0x00400000-0x00739000 |
| PDB path | `c:\WARGAME\COMANDO\FUENTES\Comandos\Final\Comando.pdb` | `c:\CommandosMP\COMAN_MP\FUENTES\Coman_mp\Final\coman_mp.pdb` |
| Archive | `WARGAME.DIR` | `WAR_MP.DIR` |
| Registry key | `HKLM\SOFTWARE\Pyro\Commandos\1.0` | `HKLM\SOFTWARE\Pyro\Commandos\1.0MP` |
| Saves | `Documents\Pyro Studios\Commandos\OUTPUT` | `Documents\Pyro Studios\CommandosMissionPack\OUTPUT` |
| Sound | Miles (`mss32.dll`, 41 imports) | Miles (`mss32.dll`, 40 imports; a newer `MSS32.DLL`) |
| Video | DirectShow AVIs in `VIDEO\` | the same; `h_intro.avi` and `1_v`-`4_v.avi` |
| CD check strings | `d:\TBTP.AFP` ... `BTBW.AFP` | the same four |
| Dedicated server | `mpserver.exe` | **the same file** (MD5 `e40c7281...`) |

The PDB paths say it: the expansion is a **fork of BEL's source tree**
(`c:\CommandosMP\COMAN_MP\...` beside `c:\WARGAME\COMANDO\...`), built with the
same compiler a week later. Same engine, same DirectDraw/Miles/WSOCK32
stack, same kind of data (`.MIS` missions, `.WAD` maps, `.RLE`
sprites, `.ROL` tutorials). That is why the BEL host was reused nearly as is.

## Imports

Both import from the same 11 DLLs, almost the same functions. The
differences, and what they meant for the host:

| Only in BCD | Only in BEL |
|---|---|
| `user32!ScreenToClient`, `user32!MapWindowPoints` | `user32!ClientToScreen`, `SetCursorPos`, `GetForegroundWindow` |
| `comctl32!#17` (InitCommonControls) | `gdi32!` text drawing: `CreateFontA`, `TextOutA`, `ExtTextOutA`, ... |
| `mss32!AIL_set_sample_loop_block`, `AIL_start_sample_at` | `mss32!AIL_lock`, `AIL_unlock`, `AIL_start_sample` |
| | `shell32!DragAcceptFiles`/`DragQueryFileA`/`DragFinish`, `winmm!timeGetTime` |

The BEL host translates the pointer and the window between screen and
640x480 frame pixels with shims on the user32 calls the game makes. BCD reads
the pointer through `ScreenToClient`/`MapWindowPoints` instead of
`ClientToScreen`, so `commandos-recomp/src/runtime/host.c` adds shims for those two
(identity for the game's window: to the game it is the whole screen at 0,0).
The BEL shims for functions BCD does not import are simply never bound.

## Code: how much is shared

`commandos-recomp/tools/compare_bel.py` disassembles every catalogued function of
both exes and fingerprints it with every in-image address (call targets,
globals, strings, vtables) blanked out, so the same source compiled into a
different layout still matches. Functions of 16 bytes or more, no thunks, no
alias entries:

| | BCD | BEL |
|---|---|---|
| Functions catalogued (pcrecomp disasm32) | 24,113 (25 thunks) | 39,776 (5,942 thunks) |
| Compared | 11,434 | 12,755 |
| **Identical to a function of the other exe** | **5,679 (49.7%)**, 26.0% of BCD's compared code bytes | |
| Same instruction sequence, operands aside (`--loose`) | 7,292 (63.8%), 36.6% of the bytes | |
| Only in this exe (new or changed) | 5,755 | 6,278 |
| Strings of 6+ characters | 6,604, of which 4,001 (60.6%) also in BEL | 6,559 |

Reading it:
- **Small functions are mostly identical, big ones mostly are not.** Half the
  functions match exactly, but only a quarter of the code bytes: the large
  functions (mission logic, the interface, the AI) were edited, or the
  compiler inlined and scheduled them differently. The engine's leaf code
  (containers, maths, file and archive access, the drawing primitives) is the
  shared part.
- BEL's 5,942 thunks are incremental-linking jump stubs; BCD has 25. The 2009
  BEL exe was linked incrementally, BCD's was not. It changes nothing for the
  lift.
- Mission content is not in the exe: BCD's strings name its own maps
  (`MAPA0021`-`MAPA0026.MIS`, `FASE%04d.WAD` in `DATOS\RECURSOS\BMPS\MAP_MP\`),
  briefings (`DATOS\BRIEF_MP\`), tutorials (`TUT01`-`TUT06.ROL` in
  `DATOS\ROLLING\`) and in-game help pages (`...\SYSTEM\MISC\HELP\`). BEL's
  strings name `DATOS\BRIEFING\`, `DATOS\CREDITOS\*.pcx` and its own videos.
- The largest BCD-only functions, the first places to read when something
  behaves differently from BEL: `sub_0067C360` (14.8 KB), `sub_006781A0`
  (14.0 KB), `sub_005BFEE0` (10.9 KB), `sub_006804E0` (9.9 KB),
  `sub_0054C5A0` (9.8 KB), `sub_00519FA0` (9.2 KB), `sub_004A3190` (6.2 KB).
  The full lists are in `commandos-recomp/work/compare_bel.json` after a run.

**Consequence for the project:** BEL's *addresses* do not carry over (nothing
in BCD sits where it does in BEL), but its *approach and host* do. Anything
the BEL host knows by address has to be found again in BCD; anything it
knows by import name works as is.

## What the BEL host knew by address

Only one thing: the profiler's mission tick counter, `[[0x0060F444] + 0x118]`
(BEL `sub_0044AEA0`). It is disabled in the BCD host (`TICK_OBJ 0`) until it is
found; it only affects the `--profile` report. The BEL comments that cite
addresses (the activation flag at the window object's `+0x380`,
`sub_005B5100`) describe behaviour the host handles through `WM_ACTIVATEAPP`,
not by address, so they work unchanged; their BCD addresses are still to be
found for the notes.

## The data

GOG's BCD is a standalone game: its folder does not need BEL's. It has its own
`WAR_MP.DIR` (62 MB; BEL's `WARGAME.DIR` is 56 MB), its own music
(`DATOS\MUSICA`), multiplayer/briefing maps (`DATOS\RECURSOS\BMPS\MAP_MP`,
`FASE0000`-`FASE0008.WAD`) and videos. The installer's `directplay.cmd`
enables Windows' DirectPlay feature; the single-player game does not need it.
