# Commandos Ammo Pack: static recompilation

Goal: run Commandos: Behind Enemy Lines (`bel`) and Commandos: Beyond the Call of
Duty (`btcod`) as native code recompiled from the user's own GOG copies, on
Windows 11 and macOS, single player and network games between any two of them.

**Read `docs/plan.md` first**: findings, current state and next step live there.

## These games

- One project for two games: `commandos-recomp/` holds the shared tools and the
  shared Windows host; `commandos-recomp/bel/` and `btcod/` hold what is a game's
  own (`CMakeLists.txt`, `mac/`, and the generated `game`, `work`, `src/recomp/gen`,
  `build`). `tools/games.py` is the only place for exe names and hashes on the
  Python side; `build.ps1` and `build-mac.sh` each have a table of their own that
  has to match it.
- The tools take the game from the environment: `COMMANDOS_GAME=bel` or `btcod`.
- A change to `src/runtime/host.c` is for both games: build and test both.
- Registry: `SOFTWARE\Pyro\Commandos\1.0` (bel), `...\1.0MP` (btcod). The host
  serves it from a `.reg` file beside the program, never the real registry.
- Saves are in the user's `Documents\Pyro Studios`. Tests must pass `--saves DIR`,
  or use `tools/players.py`, which does.
- Network: plain TCP through WSOCK32 (no DirectPlay). The game's own
  `mpserver.exe` listens on 4321 and 4322; players connect to it. On Windows our
  `commandos-server.exe` starts it and says on 4323 how big the missions are; the Mac's
  server is `mpserver.exe` recompiled, and says it too.

## Pipeline

`.\build.ps1` does everything from the installers in `cd\` and skips what is up to
date; on a Mac, `./build-mac.sh`. One step by hand, from `commandos-recomp\`:

```powershell
$env:COMMANDOS_GAME = 'bel'; py -3 tools\rebase.py; py -3 tools\catalog.py; py -3 run_lift.py; .\build.cmd bel
```

`bel\build\commandos.exe --dry-run` must end with `imports: 0 unresolved`. Tests with
no window: `py -3 tools\players.py`.

# Rules for every recompilation project

This part is not about this game. Copy it to the next project as it is.

## Game files

- Never commit or publish game files or anything generated from them: exe, dll,
  data, videos, installers, rebased images, catalogs, lifted C, saves. No links
  to where to get them either.
- Keep the installer in `cd\` untouched. Unpack it with innoextract into
  `extract\`; do not run it.
- Before a push, read `git ls-files` and check that nothing above is in it.

## Working

- Commit, push, open issues or reply to people only when the user asks.
- Say when a test window will open and for how long.
- Measure before guessing: logs, `--profile`, screenshots, a tracing build.
- Mark something as working only with evidence, and say who checked it: a
  script, or the user playing by hand.
- Write findings in `docs/plan.md` as you go, with addresses, including what
  failed and why.
- Explain in code comments why a host shim or patch exists.
- `pcrecomp/` is a copy of the shared toolkit. Start a new project from the
  newest copy (compare them, do not assume). List every local fix in
  `docs/plan.md`, so it can go to the other projects and upstream
  (https://github.com/sp00nznet/pcrecomp).

## Steps for a new game

1. Check what already exists: source ports, ScummVM, other recompilations.
2. Unpack, hash and analyse the exe and its DLLs: 32-bit PE, packed or not,
   linker, bases, relocations, imports, copy protection.
3. Rebase, catalog, lift. Aim for 0 lift errors, then compare the function
   catalog with Ghidra's (REA): lift errors do not show functions never found.
4. Host: bind every import, dry run, then first boot.
5. Menu, gameplay, sound, video, saves; then windowed mode and scaling.
6. `build.ps1` with check, build, install and restore.
7. Mac port.

## Public repository

People read these repositories and https://recomp.fyi lists them, so what they
say has to be true today.

- `README.md` says what works, what does not, which release is needed, how to
  build, and that no game files are included. Credit pcrecomp.
- `.recomp.json` in the root describes the project
  (spec: https://recomp.fyi/spec). Update it in the same commit that changes the
  status, and keep it in step with the README.
- `status`: `exploring` (feasibility), `in-progress` (actively worked on),
  `playable` (start to finish, rough edges), `released` (public build),
  `complete`, `paused`. The user decides it; propose a change, do not make it
  alone. Reaching the menu or one mission is not `playable`.
- Leave out any field that is not known. Never invent one.
