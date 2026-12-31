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
  installers' 0.7 GB. With the C optimised (since that evening, "The wide picture on a Mac")
  both games and the server took 19 minutes with other tests beside it: the games unpacked before,
  everything on the network drive.
- **Network games with Macs: work,** so far on one Mac. "Windows" here is the PC's own
  `commandos.exe` and `commandos_mp.exe`, run in CrossOver 26.2 on that Mac. Who saw it
  (2026-12-27):

  | | on the Mac's server | on the original server, in CrossOver |
  |---|---|---|
  | BEL, Mac with Mac | the user, by hand | not tried |
  | BCD, Mac with Mac | the user, by hand | not tried |
  | BEL, Windows with Mac | a script: an order shown on both screens | the user |
  | BCD, Windows with Mac | the user, by hand | the user, by hand |

  All of these at 640x480. At 1280x720 and 1920x1080 a script has seen Macs together, and the
  Windows programs with Macs ("Network missions at a wide size").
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

0. On the PC: build both games again. The Mac's wide picture changed three files the PC shares:
   `src/runtime/wide.c`, `commandos.cmake` and the toolkit's `cmake/pcrecomp_gen.cmake`. They are
   meant to do there what they did before, but no Windows build has been made with them.
1. A PC and a Mac in one game, with the server on either. The PC's firewall has to let
   in TCP 4321, 4322 and 4323.
2. On a Mac, by hand: the wide picture and its menu, save and load, and the sound effects in a
   BCD mission (it starts every one through `_AIL_start_sample_at@8`, new in `mss.c`).
3. BCD by hand: a mission start to finish, and a save loaded after a restart.

What is still open for the Mac is in [mac-todo.md](mac-todo.md).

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
`Commandos Server/`, with a file to double-click, which asks how big the missions are
("Network missions at a wide size", below). How it works:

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

Clicks and keys on the hidden desktop did nothing at first. Windows 11 puts a window of its
own (`UAC_InputIndicatorOverlayWnd`, visible, 0x0) into the program, `find_game_window` took
it for the game's, and all test input went there. It now skips empty windows; tests can click
through the menus and start a mission.

## Wide picture (2026-12-27)

`src/runtime/wide.c`, for both games. The idea is that of the resolution fix from
modelrail.otenko.com (its program was not run, nothing of it is used): the fourth size,
1024x768, becomes another one. Here no game file changes.

| | BEL | BCD |
|---|---|---|
| change of the size (this, w, h, bpp) | `0x0059B260` | `0x0051F400` |
| open of a file (this, path, flags) | `0x0062B060` | `0x00617090` |
| drawing of a view of the map | `0x0061CE20` | `0x00614140` |
| menu text `OVI4`: pointer / flags / bit | `0x7AF484` / `0x7AF4C8` / `0x10000` | `0x7253B8` / `0x725404` / `0x40000` |

`HOST_WRAPS` in `run_lift.py` lets the host wrap these. What it took:

- **The list of display modes.** The game asks DirectDraw first and goes back to 640x480 if
  the size is not there; ours had only 4:3 ones. New in the toolkit: `native32_dd_mode`.
- **Two files**, `<W>X<H>.WAD` (the frame) and `MENU<W>.BMP`, made from the user's own archive
  into `build/<game>_wide`. With an archive the game never looks on the disk for them, except
  for a file it opens to write (flags 1 or 2): the open is answered that way.
- **The frame's pictures lie on their side.** `BARRA01` + `BARRA02` + the eye are the top bar
  (337 + 633 + 54 = 1024), `BARS0000` + `BARS0001` the right one (337 + 386 + 45 = 768). Taken
  the other way round at first: the top bar ended at 1334 of 1920.
- **Past the edge of a narrow map** there were smears: a view is filled with black only when
  its +0x80 is 0, and the game sets it when the map covers the view, always true up to
  1024x768. Now it is always filled with a wide picture. BEL's first map is 1456 wide.
- **The width has to divide by 8:** 1366 came out slanted, so it is 1360.

Checked by script, hidden, in the first mission of both games: 1280x720, 1360x768, 1920x1080,
off (1024x768 as before), and 1600x900 in BCD. Pictures looked at, no fault, zoom works. CPU of
one core, BEL / BCD: 29% / 26% at 1024x768, 67% / 65% at 1920x1080.
1280x720 is the default since the user asked for it (`WIDE_DEFAULT`, `host.c`): with no `wide=`
in the ini and no option both games start with it, checked by script up to the menu. The bigger
ones are marked as experimental in the F10 menu.
The user opened both at 1920x1080 by hand, then at 1280x720, into the
first mission: no fault in the logs. The user finds 1280x720 the better one and keeps 1920x1080
as an experimental choice.
**Network game, one player wide and one not** (BEL, by script, hidden, two copies and the original
server on one PC): 1280x720 and 1024x768 got into one lobby and into mission 1, the same place on
both screens, no fault. The game plays a network mission at 640x480 whatever the setting, so the
wide picture is in the menus only there. Two copies share the made files, so each now makes its
own and swaps it in whole (`make_file`, `wide.c`). `players.py --wide 1280x720,off` starts this.
The user then played it by hand, the two side by side: works, no fault in the logs. The game asks
for 640x480 for the lobby, and the mission stays at it (changed since, below).
Not checked: other missions, a network game of BCD, and the F10 item
itself.

### The wide picture on a Mac (2026-12-27)

The same `wide.c`. What the two systems do differently is in one block at its top: on `win32hle`
the game has a memory and drives of its own, so a text for the game is copied there
(`text_for_game`) and a path is said in its terms (`path_for_game`). On Windows the same calls are
made as before.

- **The two files** go to `wide/` in the folder with the saves: the app is signed. They are byte for
  byte what Windows made, in both games at 1280x720, 1360x768, 1600x900 and 1920x1080 (all but BEL
  at 1600x900, which was never made on Windows).
- **`src/runtime/mac.c`** is the rest, for both games: the sizes and the default of `host.c`,
  `--wide`, and what was chosen (`wide=` in `commandos.window`, `commandos_mp.window`).
- **The settings menu** opens with Cmd+comma, and is in the top bar as Picture: on a Mac F10 is a
  key of the system. It is the toolkit's (scaling, color, full screen); a port adds its own lines.
- **The C is optimised now, on a Mac only** (`PCRECOMP_GEN_OPT`, `commandos.cmake`). It was not, and
  a wide mission was too much for it. Of one core, in the first mission, with no window, both games:

  | | not optimised | optimised |
  |---|---|---|
  | 1024x768 (off) | 35 to 42% | 5% |
  | 1280x720 | 52 to 79% | 6% |
  | 1920x1080 | 99 to 100%, it falls behind | 12% |

  It takes twice as long to compile: on a local disk BEL 135 s for 61, BCD 118 s for 48.
  `build-mac.sh --quick` leaves it out.

Checked by script with no window, in the first mission of both games at 1280x720 and 1920x1080: the
menu's background, both bars to their ends, the four corners of the map and the zoom, saving and
loading. Also every size of the Video menu and back, and off, which is as before. A save the user made
at 1024x768 (BEL, a copy of it) opens at 1280x720 in the same place. In a window, silent, both
games: the settings menu by its keys and from the top bar, the size kept for the next start, and a
start in full screen, which fills the 3440x1440 screen at once.

- After such a start F11 left a window as big as the desktop: a window made full screen takes the
  screen's size for its own. `screen.c` now gives it 1280x960.
- 512x384, in BEL's Video menu, gives 640x480: `win32hle/ddraw.c` does not list it. Older than this,
  and not compared with Windows.
- Not checked: anything by hand, and other missions.

### Network missions at a wide size (2026-12-27)

The user's idea: the server says the size, and everybody has the same. A network mission is a
state of its own in the game's state machine, and nothing sets a size on the way there: it stays
at the lobby's 640x480 (BEL `0x0049E5F8`). Only the loading of a single mission sets the Video
menu's size (BEL `0x0059B980`, state 3; wrapped first, never reached in a network game).

| | BEL | BCD |
|---|---|---|
| a step of the state machine / the state in its object | `0x0059BF40` / `+0x108` | `0x00528290` / `+0x52C` |
| a change of state asked for (this, state) | `0x00593870` | `0x0051EBE0` |
| the lobby's states / a network mission | 11 to 13 / 14 | 13 to 15 / 16 |

- **In:** the first step in the mission's state sets the size (`STEP_SHIM`, `wide.c`). **Back**
  (Esc, the pause screen is the lobby's): 640x480 when the state is asked for (`GO_SHIM`). One
  step later was too late: the lobby had put its parts in the middle of 1280x720 already.
- **`commandos-server.exe`** (`server/win/server.c`) starts the untouched `mpserver.exe` and
  answers on TCP 4323 with one line, `COMMANDOS 1280x720`. The host asks there just before the
  game's `connect` to 4321 (`WSOCK32.dll#4`: imported by number), 1 s at most, and takes only a
  size it knows. No answer, from a plain or a Mac's server: 640x480.
- By script, hidden, two players on one PC, mission 1, in, Esc and back, both screens the same
  and no fault: BEL 1920x1080 through the server, 1280x720 with the size given by hand, and the
  plain `mpserver.exe` (640x480); BCD 1280x720 through the server.
- Then the user by hand, BEL, two windows on a 1280x720 server: works, no fault in the logs.
- Not checked: the end of a mission, two computers, more than two players, BCD at 1920x1080 on
  Windows.

**On a Mac:**

- **The server** (`server/mac/port.c`) has `--size 640x480|1280x720|1920x1080` and a thread that
  answers on 4323. `Commandos Server.command` asks 1, 2 or 3, as on Windows. If one of the three
  ports is taken it ends with 255 and says so.
- **The game** asks (`ask_size`, `mac.c`) when its `connect` to 4321 has worked or is under way
  (`hle_ws_connect_hook`, `wsock32.c`), and not before it as on Windows: at the first connection
  macOS asks the player about the local network and holds it up, and that second would be over
  before the answer. The game's other threads go on meanwhile.
- By script, no window, two copies on one Mac, one with the wide picture and one without: the lobby,
  mission 1, Esc and back, an order to a commando, and the same on both screens. Done for
  both games at 640x480, 1280x720 and 1920x1080: the two screens differ in 0.02 to 0.9% of their
  points (who walks, the water). On a server that says no size both have 640x480.
- **The PC's programs with Macs,** by script, no window: the PC's own `.exe` files of 2026-12-27,
  20:16 and 20:20, in CrossOver 26.2 on the same Mac. BEL at 1280x720 and BCD at 1920x1080, a Mac
  hosting and the PC's program joining, on the Mac's server (BCD's was started with `Commandos
  Server.command` and a 3); BEL at 1280x720, two Macs on the PC's `commandos-server.exe`. All in
  step, through Esc and back.
- **Sizes mix in one mission** (BEL, by script): one player was kept from 4323, as a firewall would,
  and had 640x480 beside the other's 1280x720. The same place on both screens (0.17% of what both
  see differs), and 13 s later the patrol was still in the same place on both. Not looked at for
  longer.
- `players.py --net 1280x720 --wide 1280x720,off` starts such a pair on a Mac too.
- Not checked: by hand, two real computers, more than two players, the end of a mission.

### Full screen at the start, BEL (fixed 2026-12-27)

Found by the user: with full screen saved in the ini, BEL opened wrong until F11 was pressed
twice. BEL's window procedure holds its window at 640x480 in the corner. `active_proc` in
`host.c` keeps those messages from it, but was put in only after the presenter had taken the
window and made it full screen, so that first time was cut to 656x519 at 0,0 (BCD's was right).
Now `keep_active` comes first. By script, hidden: BEL and BCD both 3440x1440 at 0,0 from the
start, and the windowed start is as before. Not from the wide picture; older than that.

### The size kept for the next start (fixed 2026-12-31)

Found by the user on a Mac: BEL started in a low resolution every time. Which of its four sizes it starts
in the game keeps in `COMANDO.CFG` (`.INITSIZE`, 1 to 4), and it tells it by the width there is when it is
quit: 512 is 1, 800 is 3, 1024 is 4, anything else 2. So after a wide picture the next start was at
640x480, whatever `wide=` said, and on Windows it has to be the same. No test had shown it: `quit` in a
`--control` file ends the program before the game writes the file, only its own QUIT GAME does.

| | BEL | BCD |
|---|---|---|
| writes its settings (this, file name) | `0x005BA540` | `0x0055CB40` |
| reads them (this, file name); the size waits in its object | `0x005BAA90`; `+0x260`, `+0x264` | `0x0055D1F0`; `+0x264`, `+0x268` |
| the width there is now | `[0x7B72E4]+0x2C` | `[0x731034]+0x20` |
| what a line of the Options does (this, line); the four sizes | `0x005A1730`; 0x24 to 0x27 | `0x0054BC50`; 0x26 to 0x29 |

- `wide.c` stands in front of all three. While the game writes, it sees the width picked in the Video
  menu, or with none picked the one it had read. Not the one there is: that can be a film's or a network
  lobby's. Nor can the game's state tell them apart: the lobby asks for its 640x480 (BEL `0x0049E5F8`)
  before it changes the state (`0x0049E601`).
- **`start=`**, beside `wide=`. Missing or `wide`: the next start is in the wide picture, whatever
  `COMANDO.CFG` says. Once the game has written its settings it is `game`, and they say it. So a new
  player starts in 1280x720, and so does one whose file still has the 2 of before; a size picked in the
  Video menu stays; and one picked in our menu is there at the next start by itself.
- By script on a Mac, no window or an invisible one, BEL, each ended with QUIT GAME: an old 2, a new
  player, 640x480 picked in the Video menu, 1280x720 and 1920x1080 picked in our menu, and `wide=off`,
  where the fourth size is 1024x768 as before. The old 2 and our menu's sizes through the next start too.
- Not done: BCD, whose addresses were read in the code only, and both games on Windows (`host.c`). They
  have to be lifted, built and tested again. A network game was not played after the change.

### Esc that shows no menu in a mission (2026-12-31)

Seen by the user, BEL on a Mac. It never came in a test of plain play: 379 times Esc, in two missions at
640x480 and 1280x720, after each key alone, the letters with Ctrl and Shift, and random clicks, tools and
orders. (F1, Ctrl+B and P open the help, the notes and the pause: there the first Esc closes that, and the
next one shows the menu. That is the game's own.) Two things give just what the user saw, and which of
them it was is not known:

- **A key whose release got lost.** In a mission the game wants every key with its own modifiers
  (`0x00600A90`, table `0x772438`, 24 bytes a row): with Ctrl or Shift held Esc does nothing. With Option
  held keys come as `WM_SYSKEYDOWN`, which the game leaves alone (`0x0063E8F0`); with Cmd held
  `screen.c` passes none on. The mouse goes on working. While a menu of the Mac's top bar is open, its own
  loop takes the events, the release of a key among them: SDL then believes Ctrl held, and so did the game.
- **Esc held for longer than half a second.** The key repeats, and the menu closes at an Esc once it has
  been there for ten of its frames (`0x0058AD60`).

Both are mended in the toolkit's `screen.c` (below). By script, on the user's screen, in the app started as
from the Finder: in full screen, after another program was in front, after our settings menu, in a window
and in full screen again, Esc shows the menu each time; with a Ctrl lost in a menu it does not as it was,
and does now. SDL's idea of who has the keyboard was right all the time. Not checked: by hand.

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
Fixed here: `native32.c`, the freed stand-in (above), and `native32_dd_mode` (more display
modes, for the wide picture).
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

Made that evening, for the wide picture:

- `win32hle/apphost.*`: a port can add its own lines to the settings menu and the top bar
  (`.menu`, `.menu_n`, `.menu_chosen`), and keep and say what was chosen (`apphost_set`,
  `apphost_setting`, `apphost_note`).
- `win32hle/wsock32.c`: `hle_ws_connect_hook`, called when a `connect` has worked or is under way.
- `win32hle/screen.c`: the window has a size of its own after a start in full screen.

Taken over that evening from Jagged Alliance 2's copy, which was ahead of this one:

- The settings menu itself (`menubar.m`, `apphost.c`, `screen.c`), `--look`, the fsr scaling
  (`screen_fsr.m`, Metal), and `rclick`, `shown`, `press` and `bar` in a `--control` file.
- cmake: the optimised build of the generated C, with one job for every 4 GB of memory.
- `mss.c`: 42 more Miles calls (3D samples, waveOut, named files); streams read with `pread`.
  `smack.c`: Smacker movies on ffmpeg. Neither game here uses them.
- `user32.c`: `WH_MOUSE` and `WH_KEYBOARD` hooks, `ClipCursor`, `FindWindowExA`, `mouse_event`.
  `kernel32.c`: `VirtualLock`, `VirtualUnlock`.
- `kernel32_ext.c`, `hle_path.c`: `OPEN_ALWAYS` opens a file that is there, and a file that is not
  there is answered from the folder's list, read again when it is older than 2 s.

Made on 2026-12-31, for the Mac:

- `win32hle/screen.c`, `keys_check`, and `hle_menubar_keys_lost` in `menubar.m`: after a menu of the top bar,
  and when the keyboard itself says for 200 ms that a modifier SDL believes held is not, SDL lets go of all keys.
- `win32hle/screen.c`: a held Esc acts once, as F9 to F12 do; and a key that was down when our settings menu
  opened is let go of for the game too.
- `win32hle/apphost.c`: `down`, `up`, `held`, `point` and `tap` in a `--control` file, and `press Ctrl+` for a key whose
  release never comes. A test's window leaves the real mouse alone (`hle_screen_tested`, from Commandos 3's copy).

The other projects have the same code in `win32hle`; whether the fault shows in their games is not known.

The toolkit's 18 self-tests pass with all of it. The first three have to go back to Jagged
Alliance 2, and the rest to the other projects.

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
