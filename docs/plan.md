# Plan and status

The goal: Commandos: Behind Enemy Lines (BEL, `bel`) and Beyond the Call of Duty
(BCD, `btcod`) as native code on Windows and Mac, with network games between any
two of them.

## State, 2026-12-27

- **Both games are in this repository.** BEL had one of its own before
  (Commandos-BEL-recompile-win11-mac, last commit `10b87f8`), which this one replaces.
- **Both lift and build with `build.ps1`.** BEL 39,780 functions, BCD 24,113; 0 lift
  errors. Unimplemented: `fnstenv`/`fldenv` 2 each in both, `iretd` 1 in BEL. Dry runs
  bind every import. (Checked by script, on games already unpacked; the unpacking
  step of the script has not been run.)
- **BEL network game, Windows to Windows: works.** Two copies and `mpserver.exe` on one
  PC, played by the user by hand. Both logs show mission `MAPA0001` loaded and a
  normal exit.
- **BCD network game, Windows to Windows: works.** Same setup, played by the user by hand.
  The first test crashed (below); after the fix, no crash.
- **The Mac build: works,** for both games and the network server, with one
  `./build-mac.sh` (a script, 2026-12-27, M4, macOS 26.5.1): the same number of functions
  as on Windows, 0 lift errors, every import bound. Its test runs, with no window, go from
  the menu into the first mission of both games. Both apps were started as well: BEL's to
  its first mission, BCD's to its menus. From nothing, a fresh clone and the two installers
  on a network drive, it took 20 minutes with those test runs, and 2.9 GB besides the
  installers' 0.7 GB.
- **Network games with Macs: work,** so far on one Mac. "Windows" here is the PC's own
  `commandos.exe` and `commandos_mp.exe`, run in CrossOver 26.2 on that Mac. Who saw it
  (2026-12-27):

  | | on the Mac's server | on the original server, in CrossOver |
  |---|---|---|
  | BEL, Mac with Mac | the user, by hand | not tried |
  | BCD, Mac with Mac | the user, by hand | not tried |
  | BEL, Windows with Mac | a script: an order shown on both screens | the user |
  | BCD, Windows with Mac | the user, by hand | the user, by hand |

  In the script's own run of BEL on the original server both screens showed the same lobby
  and mission, but 7 s after the order the Windows player's commando had not set off; on the
  Mac's server it had. Seen once and not looked into.
- **In the menus** a first click selects an entry and a second one opens it; Enter opens the
  selected one. It looked like a fault of the Mac's mouse, but the Windows program does the
  same, click for click (BEL, the two side by side).

- **BCD single player:** the user played it by hand for about two minutes and says the game and its videos work.
  The log shows mission `MAPA0001`, full screen and window, the scalings, no fault, a normal
  exit. In a second session the user saved and loaded a game: both work, and the log shows
  the save written and the mission loaded again. Loading it after a restart is not checked.
- At exit BCD logs `ICALL: unresolved VA 0x00682EC0` (from `0x006345AB`): a static array's
  destructor (it calls the vector destructor `0x0062B12B` on 0x00727D48) that the catalog
  missed. It takes no arguments and the process is ending, so skipping it is harmless.

## Next

1. A PC and a Mac in one game, with the server on either. The PC's firewall has to let
   in TCP 4321 and 4322.
2. On a Mac, by hand: save and load, and the sound effects in a BCD mission (it starts
   every one through `_AIL_start_sample_at@8`, new in `mss.c`).
3. BCD by hand: a mission start to finish, and a save loaded after a restart.

Not checked: two computers (so far one, over its own address), more than two players,
`--classic`, CD music.

## Network

Both exes import 18 plain WSOCK32 functions and nothing of DirectPlay or IPX (an
earlier version of this file said DirectPlay; GOG's `directplay.cmd` is not needed
for it). They also look for `MPLAYER.DLL`, the closed Mplayer internet service.

- `mpserver.exe` (sha256 `c0f09cdd...`, "tcpserver.exe") is the same file in both
  games. It listens on TCP **4321 and 4322**, on every address, and relays between
  the players. On Windows it runs as it is. For Macs it is lifted like the games (below).
- A routine that connects to port 139 is in both games and the server (BEL
  `0x0049D4E0`, server `0x004024E0`). Nothing calls it or points to it: dead code.
- The player's log had `Algo Raro ha pasado en llredcskt en LLRecive...` ("something
  odd happened") once, for player 2. It is the game's own message, and the game went on.
- The Mac's `win32hle/wsock32.c` has a shim for each of the 18. `HLE_NETTRACE` traces.
- The games connect at BEL `0x0049D1A6`, `0x0049D577`, `0x0049D8EB` and BCD `0x004C3EA6`,
  `0x004C41D7`, `0x004C448B`, and `select` at BEL `0x0049B975`, `0x0049C0A6` and BCD
  `0x004C2B25`, `0x004C3106`. Neither calls `WSAGetLastError`.

### The server on a Mac (`server/`)

`COMMANDOS_GAME=server` lifts `mpserver.exe` (577 functions, 0 lift errors) and
`server/mac/port.c` hosts it as a console program. `build-mac.sh` puts it in
`Commandos Server/`, with a file to double-click. How it works:

- `0x00401020` is main. `0x00405940` starts three threads with `_beginthread` (`0x004076F0`):
  joining (`0x00406820`: `accept` in `0x00402D10`, a player added in `0x00406620`), messages
  (`0x004068F0`: `select`, 5 s at most; it suspends itself while nobody is there), and pings
  and time-outs (`0x00406BF0`, every 3 s).
- A packet begins with its length, 4 bytes; `0x00401950` reads it (`FIONREAD`, then `recv`).
  Both sockets have `TCP_NODELAY`. A second server on the same ports ends with -1.
- Three faults of `wsock32.c` showed with it, all fixed: a thread waiting in `accept` kept
  every other thread from running, so nobody who joined was answered; it printed 127.0.0.1 or
  a VPN's address for the players to type; and stopped, it could not start again for 30 s.

## Fixed: a crash when the game makes its screen again (2026-12-27)

In the user's network test of BCD both copies crashed in `take_present` (host.c), called
from `native32_dd_flush`: the second player's while playing, the host's 20 s later while
quitting. `native32.c` keeps the stand-in for the screen (`g_ddw_fake`) as a bare pointer.
The game frees that surface and makes a new one between menu, mission and exit, and a frame
still pending was then read from freed memory. An older check (vtable NULL) caught only
some cases. Now `Release` of the surfaces and of DirectDraw is hooked, and what is freed is
forgotten. It is not a network fault and can happen in either game; it depends on timing.

Confirmed by the user playing again: no crash, and the logs show the screen made again 13
and 15 times in the two copies, no fault, and a normal exit. BEL, rebuilt with
the fix, was played over the network again too: no crash, a normal exit in both copies. The crash was never made to happen on purpose. The old
programs are `<game>/build/before-fix.exe`, the logs `btcod/work/crash-2026-12-27/`.

Still open in the tests' tooling: on the hidden desktop `players.py`'s pointer reaches the
menu (the entry lights up), but its clicks do nothing and keys do not skip videos. (One
click only selects an entry, see above: a second one was not tried there.)

## The merge

- `ammo-recomp/` became `commandos-recomp/`: shared tools and host, with `bel/` and
  `btcod/` for what is a game's own. `tools/games.py` is the table of the two.
- **Static initializers.** `catalog.py` runs the toolkit's `initterm.py`, which reads the
  CRT's `_initterm` tables (BEL 3 tables, 77 functions; BCD 2, 53). It finds the ones
  disasm32 misses, so BCD's hand-made seeds are gone.
- `src/runtime/host.c` is one source; `commandos.cmake` gives it each game's names.
  New: `--saves` (`SHGetFolderPathA`), `--headless`, `--control`, `--click`, `--type`,
  and playing with no option.
- `tools/players.py` runs a server and players for tests, with saves of their own.

## Toolkit (`pcrecomp/`)

A three-way merge of this repository's old copy with BEL's and The Longest
Journey's: 48 files changed, 5 conflicts, in `win32hle/gdidc.c`, `kernel32_crt.c` and
`user32.c`. Kept from BEL: the double-click code, `accept` in `wsock32.c`, the Mac app
host and `tools/macport/`. From The Longest Journey: wide text and code page 1250.
Fixed here: `native32.c`, the freed stand-in (above).
The Windows runtime and the merged `win32hle` are both compiled and used here. The merge
also has to go back to the other projects, and so do these, made on the Mac on 2026-12-27:

- `win32hle/wsock32.c`: `accept`, `connect` and a full `send` give the machine to the other
  guest threads while they wait; `connect` gives up after 21 s, as Windows does, and says
  refused or would block; a listening port can be used again at once; the computer's own name
  gives its local address before a VPN's; `select` reports a closed socket.
- `win32hle/mss.c`: `_AIL_start_sample_at@8` and `_AIL_set_sample_loop_block@12`. BCD starts
  every sound effect through the first (`0x0059F522`).
- `win32hle/apphost.c`: console programs (`.console`); `--control FILE`, which a test uses to
  click, type and take pictures in a running game; and the bare program, double-clicked,
  opens the app beside it (the user did that, and it only said that the game was not there).
- `tools/macport/macport.py`: an app with network play says why it asks for the local network.

`run_lift.py` is this project's own, but the idea is for all: it now replaces only the C files
that differ, so a Mac and a PC can share one folder without each lift recompiling everything
on the other. `build-mac.sh` keeps its record in `work/lift-mac.stamp`, not in `lift.stamp`.

`build-mac.sh` makes an app again only for another program, exe or game folder
(`build-mac/app.stamp`). It first went by the program's date and made BCD's app again for
nothing: on a network drive that date can still move after the linker is done (measured in
four links: by 0, 0.07, 0.13 and 1.9 s, the content the same). Now it goes by the content.

## Behind Enemy Lines, from its earlier repository

Its README's findings, checked against today's `host.c`, which both games share now.

**How the Windows host shows the game**

- It is an exclusive full-screen 640x480x16 game. Its DirectDraw calls are served in a
  window: the display-mode change is only recorded, the primary surface is an offscreen
  stand-in, and its surfaces get the 16-bit format it expects.
- Each frame is converted through a table of 65,536 entries, and pcrecomp's presenter shows
  it, scaled, from a thread of its own. Shown on the game's thread it waited for the display
  and slowed the game almost to a stop.
- The game believes that it owns a 640x480 screen: the pointer, the screen's size and its own
  window's size and moves are translated.
- When it lost focus it paused and made every surface again, right for exclusive full screen
  but not for a window. So it is kept active (`WM_ACTIVATEAPP` never says otherwise).
- Its install key comes from a `.reg` file. `--cd DIR` makes a folder stand in for the CD
  drive, for versions that look for the disc. The window's place and settings are in
  `commandos.ini` or `commandos_mp.ini` beside the program.

**The 1998 CD**

The project began with a 1998 CD. Its `Comandos.exe` is a pre-release build: its own text
says that multiplayer is "available in the final version", and saving is disabled in it, in
the original full-screen mode too. It holds each frame for 40 ms (25 a second) and the 2009
release for 50 ms (20 a second), so it plays a quarter faster. Its copy protection reads four
decoy `.AFP` files, which `tools/make_afp.py` makes again from the disc image as sparse
files. It ran in the earlier repository and has not been tried in this one. The 2009 release
has the full-length videos, and saving works in it.

## History: the expansion's first pass

Paths are the old ones: `ammo-recomp/` is `commandos-recomp/` now, and the generated
folders are in `btcod/`.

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
read then. With them the run logs no `ICALL` at all. (The BEL project could take
the same fix for its three.)
