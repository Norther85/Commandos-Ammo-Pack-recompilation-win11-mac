# Plan and status

The goal: Commandos: Beyond the Call of Duty (the *Ammo Pack* expansion) as
native code, the way the Behind Enemy Lines (BEL) project did it: pcrecomp
lifts the whole exe to C, and a small Windows host runs that C with the
game's own data. Windows first; a Mac port after, as for BEL.

## First pass (done)

1. **The game.** The GOG installer (`cd/`) is unpacked with innoextract to
   `extract/gog/` (never run). The exe is `coman_mp.exe`, GOG build 1.1,
   linked 2009-09-10. `ammo-recomp/game` is a junction to that folder.
2. **The project.** Laid out like the BEL repo: `pcrecomp/` is a copy of the
   BEL project's toolkit (with its fixes), `ammo-recomp/` is BEL's
   `commandos-recomp/` adapted:
   - `tools/rebase.py`: module `coman_mp.exe`, the GOG build's SHA-256;
   - `src/runtime/host.c`: the exe's name, the registry key
     `SOFTWARE\Pyro\Commandos\1.0MP`, its own `.reg`, `.ini` and crash log
     names, shims for `ScreenToClient` and `MapWindowPoints` (BCD reads the
     pointer through those), the BEL-only tick counter address disabled;
   - `CMakeLists.txt`: target `commandos_mp`;
   - `tools/seeds/coman_mp.exe.manual-seeds.json`: four static initializers
     the catalogue missed (below);
   - `tools/compare_bel.py`: new, the comparison in
     [bel-vs-bcd.md](bel-vs-bcd.md).
3. **The lift.** 24,113 functions catalogued (86.7% of the code range),
   24,115 lifted to C in 61 files, **0 lift errors**; 4 unimplemented
   instructions (`fnstenv`/`fldenv`, 2 each, as in BEL: the CRT's x87
   exception code).
4. **The build.** `build.cmd` (MSVC x86, Ninja) builds
   `build\commandos_mp.exe` (~110 MB, the generated C at `/Od`). The warnings
   are pcrecomp's own (inline assembly), as in BEL.
5. **The first run** (`--run --watchdog 45`, Esc sent at 14 s and 24 s):
   - all 257 imports bound (228 native, 29 shimmed), nothing unresolved;
   - DirectDraw kept in the window at 640x480x16, the presenter shows it
     (Direct3D 11);
   - the **main menu** at 8 s; then a **mission in play** (the river map
     with the mines and the boat; the boat moves between frames), with the
     commandos' portraits and the interface;
   - settings and saves written to
     `Documents\Pyro Studios\CommandosMissionPack\OUTPUT`;
   - still running, in the game's loop, at 45 s when the watchdog stopped it.

   A second run after seeding the four initializers (below), with no keys
   sent at all: no unresolved calls, the menu, then a mission in play by
   itself (the diver selected, the view scrolled), still running at 40 s.

   Screenshots are made with `--shot S FILE.bmp`; they land in
   `ammo-recomp/work/` (gitignored, as they show the game's art).

### The four missed initializers

The CRT's `_initterm` (called from `0x00634519`) runs a table of 47 static
constructors at `0x00683434`-`0x006834EC`. disasm32 found 43 of them; the
other four (`0x00677F20`, `0x00677F70`, `0x00678150`, `0x0067BD00`) are
referenced only from that table, so they were not lifted and the first run
logged `ICALL: unresolved VA` for each (the runtime skips an unresolved call).
BEL has the same gap (three `ICALL`s from its `_initterm`, `0x006CF0D0`,
`0x006CF3C0`, `0x006CF4C0`) and runs anyway, but a skipped constructor leaves
a global unbuilt, so they are seeded in `tools/seeds/`, which `catalog.py`
reads. With them the run logs no `ICALL` at all. (The BEL project could take
the same fix for its three.)

## Not checked yet

- **Mouse and menu input by hand.** The test runs sent no clicks; the game
  goes from the menu into a mission by itself after a few seconds (most
  likely the menu's idle demo, which would explain the save files it writes).
  Clicking through the menus, starting a mission, and the pointer mapping in
  a scaled window (the two new shims) need a person at the keyboard.
- Full-screen (F11), `--classic`, scaling.
- Videos: the intro (`h_intro.avi`) and the mission videos (`1_v`-`4_v.avi`).
  BEL plays them through DirectShow in the window; not yet seen here.
- Loading a save.
- Sound (Miles): the game opened it without complaint; not listened to.
- Multiplayer (DirectPlay / WSOCK32) and `mpserver.exe` (the same file as
  BEL's).

## Next

1. A hand-played session: menus, a mission start to finish, save and load,
   F11. Fix what breaks, as the BEL project did (crash reports name the
   recompiled source line).
2. Videos: check `h_intro.avi` and a mission video play in the window.
3. Find BCD's mission tick counter (BEL: `[[0x0060F444] + 0x118]`) for
   `--profile`, by matching BEL's `sub_0044AEA0` in `work/compare_bel.json`.
4. Map the BCD-only functions (the list in `compare_bel.json`) to features:
   which are the expansion's new missions' logic, which are engine changes.
5. Then the Mac port, following whatever the BEL project does for its own.
