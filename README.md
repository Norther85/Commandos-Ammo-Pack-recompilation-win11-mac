# Commandos: Beyond the Call of Duty (Ammo Pack) — static recompilation

Commandos: Beyond the Call of Duty (Pyro Studios / Eidos, 1999), the
expansion to Commandos: Behind Enemy Lines, **statically recompiled to C** to
run natively on modern Windows. GOG sells it, with Behind Enemy Lines, as the
*Commandos Ammo Pack*; this repository is the expansion's half.

It is the sister project of
[Norther85/Commandos-BEL-recompile-win11-mac](https://github.com/Norther85/Commandos-BEL-recompile-win11-mac)
and is built the same way: the same toolkit
([sp00nznet/pcrecomp](https://github.com/sp00nznet/pcrecomp), MIT, kept in
`pcrecomp/` with the BEL project's fixes) and the same Windows host, adapted
to the expansion's exe. Native Windows first; the Mac port comes later.

> **No game files are included, and none are downloaded for you.** You need
> your own copy. The recompiled C is generated on your machine from your copy,
> and it stays on your machine: it is gitignored, like the game itself.

## Status

| | Status |
|---|---|
| Game exe identified | `coman_mp.exe`, GOG build 1.1 (linked 2009-09-10) |
| Compared with BEL's exe | Same engine and toolchain; see [docs/bel-vs-bcd.md](docs/bel-vs-bcd.md) |
| Recompiled to C | 24,115 functions, 0 lift errors |
| Host builds | Yes: `ammo-recomp\build\commandos_mp.exe` |
| Runs | Main menu and a mission in play, in a scalable window; hand-played input, videos and saves not checked yet ([docs/plan.md](docs/plan.md)) |
| Mac port | Not started |

## Which version of the game

The **GOG release**, installer `setup_commandos_-_beyond_the_call_of_duty_1.1_(23150).exe`
(game id 1207662203). Its exe is `coman_mp.exe`, with `WAR_MP.DIR`,
`MSS32.DLL`, `mpserver.exe` and the `DATOS`, `VIDEO` and `MANUAL` folders.
Saves and settings go to `Documents\Pyro Studios\CommandosMissionPack\OUTPUT`.

## Layout

```
pcrecomp/       the recompiler toolkit and the native32 runtime (from the BEL project)
ammo-recomp/    the expansion's project: lifting scripts, the Windows host
docs/           findings: BEL vs. the expansion, the plan
cd/             your installer (gitignored)
extract/        the unpacked installer (gitignored)
```

## 1. Build

You need Windows 10/11 and about 3 GB of free space:
- **Python 3.10+** with `pefile` and `capstone`;
- **Visual Studio 2022** or its free *Build Tools*, with the
  *Desktop development with C++* workload (it includes CMake and Ninja);
- **innoextract** (`winget install dscharrer.innoextract`), to unpack the GOG
  installer without running it.

Unpack the installer and link the game folder as `ammo-recomp\game`:

```powershell
innoextract --language en-US -d extract\gog "cd\setup_commandos_-_beyond_the_call_of_duty_1.1_(23150).exe"
```

```powershell
cmd /c mklink /J ammo-recomp\game extract\gog
```

(An installed copy works too: link its folder, the one with `coman_mp.exe`.)

From `ammo-recomp\`, recompile it to C (a few minutes):

```powershell
py -3 -m pip install --user pefile capstone
```

```powershell
py -3 tools\rebase.py; py -3 tools\catalog.py; py -3 run_lift.py
```

Build `build\commandos_mp.exe` (several minutes; the generated C is large):

```powershell
.\build.cmd
```

## 2. Play

From `ammo-recomp\`:

```powershell
.\build\commandos_mp.exe --run
```

The keys and options are the BEL project's: **F11** / **Alt+Enter** full
screen, **F12** sharp or smooth scaling, **F10** window settings,
`--classic` for the original exclusive full screen, `--watchdog S`,
`--shot S FILE.bmp`, `--key S VK`, `--profile S N`, `--cd DIR`. Settings are
kept in `build\commandos_mp.ini`; a crash report goes to
`build\commandos_mp_crash.log`.

## Tools

| | |
|---|---|
| `ammo-recomp/tools/rebase.py` | copies the exe to `work/rebased/`, checks it is the known GOG build |
| `ammo-recomp/tools/catalog.py` | finds every function (pcrecomp's disasm32 + RTTI) |
| `ammo-recomp/run_lift.py` | lifts the catalogue to C in `src/recomp/gen/` |
| `ammo-recomp/tools/compare_bel.py` | how much of the exe is BEL's code (needs the BEL project lifted beside this one) |

## Credits and licence

- Recompilation toolkit: **sp00nz**
  ([pcrecomp](https://github.com/sp00nznet/pcrecomp)), MIT. See
  `pcrecomp/NOTICE` and `pcrecomp/LICENSES/`.
- The host and scripts come from the Commandos: Behind Enemy Lines
  recompilation, under the same MIT licence.
- Commandos: Beyond the Call of Duty is © Pyro Studios / Eidos Interactive.
  This repository contains none of its code or data.
