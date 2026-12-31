# Commandos Ammo Pack: static recompilation

**Commandos: Behind Enemy Lines** (1998) and its expansion **Commandos: Beyond
the Call of Duty** (1999), by Pyro Studios / Eidos, **statically recompiled to C**
to run as native programs on Windows 10/11 and on Macs with Apple silicon. One
repository, one build script for each system, both games: GOG sells them together
as the *Commandos Ammo Pack*.

> **No game files are included, and none are downloaded for you.** You need your
> own copy. The recompiled C is generated on your machine from your copy, and it
> stays there: it is gitignored, like the games themselves.

**Status: ready for testing, single player and multiplayer.** Neither game has been played
from start to finish yet; [what works](#what-works) says what was checked.

**To play:** [build and play on Windows](#build-and-play-on-windows), or
[on a Mac](#build-and-play-on-a-mac). One script does the work.
Then: [widescreen](#widescreen) and [multiplayer](#multiplayer).

| Behind Enemy Lines | Beyond the Call of Duty |
|---|---|
| ![Main menu of Behind Enemy Lines](docs/screenshots/bel-menu.png) | ![Main menu of Beyond the Call of Duty](docs/screenshots/bcd-menu.png) |
| ![A mission in Behind Enemy Lines](docs/screenshots/bel-game.png) | ![The commandos in their dinghy beside a line of sea mines](docs/screenshots/bcd-game.png) |
| ![The relay station in the first mission](docs/screenshots/bel-game-2.png) | ![A guarded beach in the first mission](docs/screenshots/bcd-game-2.png) |

## What works

| | Behind Enemy Lines | Beyond the Call of Duty |
|---|---|---|
| Recompiled to C | 39,780 functions, 0 lift errors | 24,113 functions, 0 lift errors |
| Windows build | Yes | Yes |
| Menus and missions | Yes, played into the first missions | Yes, the first mission played briefly by hand |
| Videos | Yes, in the window | Yes, in the window |
| Window and full screen | Yes | Yes |
| Wide picture, 1280x720 and up to 1920x1080 | New: first mission, on Windows briefly by hand, on a Mac by script | New: first mission, on Windows briefly by hand, on a Mac by script |
| Network missions at 1280x720 or 1920x1080 | New: two players on one computer. On a PC 1280x720 by hand, 1920x1080 by script; on a Mac both by script | New: two players on one computer, by script. On a PC 1280x720, on a Mac both |
| Saving and loading | Yes | Yes |
| Network game, Windows to Windows | Yes: two players in a mission, on one PC | Yes: two players in a mission, on one PC |
| Mac build (Apple silicon) | Yes | Yes |
| Network game, Mac to Mac | Yes: two players in a mission, on one Mac | Yes: two players in a mission, on one Mac |
| Network game, Windows with Mac | Yes, with the Windows program in CrossOver on the same Mac | Yes, with the Windows program in CrossOver on the same Mac |

Menus, videos, windows and saves were checked on Windows. On a Mac both games start
their first mission and have been played in network missions; saving and loading there
was checked by a script. No network game has been tried between two computers yet, and
neither game has been played from start to finish. Findings and what is next are in
[docs/plan.md](docs/plan.md).

## What you need

Your own copy of either game, or both, from GOG. In your GOG library open the game and
download its offline backup installer: the one for Windows, on a Mac too, and every
file of it.

| Game | Installer | Exe |
|---|---|---|
| Behind Enemy Lines | `setup_commandos_-_behind_enemy_lines_1.1_(23145).exe` and its `-1.bin` | `comandos.exe` |
| Beyond the Call of Duty | `setup_commandos_-_beyond_the_call_of_duty_1.1_(23150).exe` | `coman_mp.exe` |

## Build and play on Windows

For Windows 10 or 11, with about 4 GB free.

1. **Get this project.** On its GitHub page choose **Code**, then **Download ZIP**, and
   unpack it. Or, with git:

   ```powershell
   git clone https://github.com/Norther85/Commandos-Ammo-Pack-recompilation-win11-mac.git
   ```

2. **Give it your games.** In the project's folder make a folder named `cd` and put the
   installers in it. If the games are already installed from GOG on this PC, you can
   skip this step.
3. **Build.** Double-click `build.cmd`. If something is missing, it says what. To have
   it installed for you, open PowerShell in the project's folder and run:

   ```powershell
   .\build.cmd -InstallMissing
   ```

4. **Play.** Start **Commandos - Behind Enemy Lines (recompiled)** or **Commandos -
   Beyond the Call of Duty (recompiled)** from the desktop or the Start menu. The games
   run from the project's folder, so keep it.

The script unpacks the installers without running them, recompiles and builds each
game, and checks the programs. It needs Python 3.10+ with `pefile` and `capstone`,
Visual Studio 2022 or its free Build Tools with C++, and innoextract. Later runs redo
only what has changed. Options go after `.\build.cmd`:

| Option | Effect |
|---|---|
| `-CheckOnly` | Only check the requirements |
| `-InstallMissing` | Install what is missing with winget and pip |
| `-Game bel` or `-Game btcod` | One game only |
| `-GameDir DIR` | Use the game in this folder |
| `-Language de-DE` | The language to unpack: `en-US` (default), `de-DE`, `es-ES`, `fr-FR`, `it-IT` |
| `-NoInstall` | No shortcuts |
| `-Restore` | Remove the shortcuts |
| `-Force` | Redo everything |

Your GOG installs are not changed.

## Build and play on a Mac

For Macs with Apple silicon, with about 4 GB free. Tested on an M4 with macOS 26.

1. **Get this project.** In Terminal:

   ```bash
   git clone https://github.com/Norther85/Commandos-Ammo-Pack-recompilation-win11-mac.git
   cd Commandos-Ammo-Pack-recompilation-win11-mac
   ```

   If macOS asks to install the command line developer tools first, let it, then run
   these again.
2. **Give it your games.** Make a folder named `cd`, and put the installers (the Windows
   ones) in the window that opens:

   ```bash
   mkdir cd
   open cd
   ```

3. **Build.** The first time takes 15 to 20 minutes; later runs redo only what has changed.

   ```bash
   ./build-mac.sh
   ```

   It needs [Homebrew](https://brew.sh), and offers to install the rest of what is
   missing with it.
4. **Play.** In Finder, double-click the app, the one with the game's icon:
   - **Commandos - Behind Enemy Lines** in `commandos-recomp/bel/build-mac/`
   - **Commandos - Beyond the Call of Duty** in `commandos-recomp/btcod/build-mac/`

   The game is inside the app, so you can move it to Applications. It uses Homebrew's
   SDL2 and ffmpeg: keep those installed.

The script also makes the server for network games (below). `./build-mac.sh --help`
lists its options.

## Keys, menus and saves

In the menus the first click selects an entry and the second opens it; Enter opens the
selected one. Esc skips a video.

| | Windows | Mac |
|---|---|---|
| Settings: scaling, colour, full screen, wide picture | **F10** | **Cmd+comma**, or **Picture** in the top bar |
| Borderless full screen / window | **F11** or **Alt+Enter** | **F11** or **Option+Return** |
| Scaling | **F12** | **F12** |
| Colour | **F9** | **F9** |
| Let go of the mouse | | **Ctrl+Cmd** |

On a Mac hold **fn** for the F keys if your keyboard needs it.

### Saves

Saves and settings are where the original keeps them:
`Documents\Pyro Studios\Commandos\OUTPUT`, and
`Documents\Pyro Studios\CommandosMissionPack\OUTPUT` for the expansion. On a Mac they
are in `~/Library/Application Support/Commandos - Behind Enemy Lines` and
`~/Library/Application Support/Commandos - Beyond the Call of Duty`.

## Widescreen

The original goes up to 1024x768. Here 1280x720 takes the place of 1024x768 and shows more of
the map, on Windows and on a Mac. The game starts in it and stays in it. (That it stays is new:
checked with Behind Enemy Lines on a Mac, by script.)

**Another size:**

1. Press **F10**, on a Mac **Cmd+comma**, and open **Wide picture, in place of 1024x768**.
2. Pick a size (below).
3. Close the game and start it again.

**One of the original's sizes:** choose it in the game, under **Options / Video Options**. It counts
from the next mission or menu, and the game keeps it. The last size in that list is the wide picture.

| Size | |
|---|---|
| 1280x720 | The default, recommended |
| 1360x768, 1600x900, 1920x1080 | Experimental |
| Off | 1024x768, as in the original |

Some maps are narrower than 1600 or 1920: what lies past their edge is black, and **+** on the
number pad zooms in until the map fills the picture. Nothing in the game's folder is changed:
the wider frame and menu background are made from your own files, beside the program or, on a
Mac, with the saves.

This is for single player. In a multiplayer game the server sets the size (below).

## Multiplayer

Up to six players, on Windows and on Macs together. All need the same game: Behind Enemy Lines
and Beyond the Call of Duty cannot join each other. So far tested with two players on one
computer; between two computers it is still to be tried.

**1. Start the server**, on one computer. That computer can play too. The server is the games'
own, one for both, and it shows its address.

- On a PC: **Commandos - network server** in the Start menu, or `commandos-server.exe` in
  `commandos-recomp\bel\build` or `commandos-recomp\btcod\build`.
- On a Mac: `Commandos Server.command` in
  `commandos-recomp/server/build-mac/Commandos Server/`. The folder can be moved.

It asks how big the missions are, for every player:

| Number | Missions | |
|---|---|---|
| 1 | 640x480 | The original, and the default |
| 2 | 1280x720 | Widescreen |
| 3 | 1920x1080 | Widescreen, experimental |

Leave its window open: closing it ends the game for everybody.

**2. Join**, each player: **New Game / Multiplayer Game**, type a name and the server's address,
then **Connect to Game Server**. On the server's own computer the address is `127.0.0.1`. If
macOS asks whether the game may use the local network, choose Allow.

**3. Play.** The first to connect is the host and picks the mission. The players share out the
commandos, every one of them has to be taken, and the host presses **Continue**.

**If another computer cannot join:** let TCP ports 4321, 4322 and 4323 through the firewall of
the server's computer. Without 4323 that player's missions are 640x480 while the others have
the bigger size. That worked the one time a script tried it.

![Two players in one mission, each on their own screen](docs/screenshots/network-game.png)

One mission, two players, the same moment: the Windows version on the left, the Mac's on
the right.

## Options of the programs

`commandos.exe` and `commandos_mp.exe` with no option play the game.

| Option | Effect |
|---|---|
| `--classic` | The original exclusive full screen (640x480); add `--bpp 16` |
| `--saves DIR` | Keep the profile and saves in this folder, for a second player on one PC |
| `--wide WxH`, `--wide off` | The wide picture for this start only |
| `--dry-run` | Only check that the game loads and every import is found |
| `--headless`, `--control FILE`, `--shot S FILE.bmp`, ... | For tests; `--help` lists them |

On a Mac the program is in the app, `Contents/MacOS/commandos` or `commandos_mp`. It has
`--wide` too, and `--help` lists the rest.

If a game crashes on Windows, a report with the recompiled source line is beside the
program. On a Mac the log is in the folder with the saves.

## Layout

```
build.ps1, build.cmd   everything on Windows
build-mac.sh           everything on a Mac
pcrecomp/              the recompiler toolkit and its runtimes
commandos-recomp/      tools and the Windows host, shared by both games
  bel/, btcod/         what is each game's own, and what is generated for it
  server/              the network server: recompiled for Macs; win/ starts the original with a mission size
docs/                  plan and findings (how it works too), a comparison of the exes
cd/, extract/          your installers and the unpacked games (gitignored)
```

## Credits and licence

- Recompilation toolkit: **sp00nz**
  ([pcrecomp](https://github.com/sp00nznet/pcrecomp)), MIT, kept in `pcrecomp/`
  with local fixes. See `pcrecomp/NOTICE` and `pcrecomp/LICENSES/`.
- Wide picture: that the fourth size can be replaced, and which files it needs, was found
  by the makers of the
  [Commandos resolution fix](https://modelrail.otenko.com/electronics/commandos-behind-enemy-lines-resolution-fix).
  None of its code or files is used here.
- The Commandos project and the additions here are under the same MIT licence.
- Commandos is © Pyro Studios / Eidos Interactive. This repository contains none of
  its code or data.
