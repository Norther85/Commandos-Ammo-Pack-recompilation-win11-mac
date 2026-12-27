# Commandos Ammo Pack: static recompilation

**Commandos: Behind Enemy Lines** (1998) and its expansion **Commandos: Beyond
the Call of Duty** (1999), by Pyro Studios / Eidos, **statically recompiled to C**
to run as native programs on Windows 10/11, with a Mac port. One repository, one
build script, both games: GOG sells them together as the *Commandos Ammo Pack*.

> **No game files are included, and none are downloaded for you.** You need your
> own copy. The recompiled C is generated on your machine from your copy, and it
> stays there: it is gitignored, like the games themselves.

| Main menu | In game |
|---|---|
| ![Main menu of Behind Enemy Lines](docs/screenshots/bel-menu.png) | ![A mission in Behind Enemy Lines](docs/screenshots/bel-game.png) |

## What works

| | Behind Enemy Lines | Beyond the Call of Duty |
|---|---|---|
| Recompiled to C | 39,780 functions, 0 lift errors | 24,113 functions, 0 lift errors |
| Windows build | Yes | Yes |
| Menus and missions | Yes, played into the first missions | Yes, the first mission played briefly by hand |
| Videos | Yes, in the window | The intro plays; the others not checked |
| Window and full screen | Yes | Yes |
| Saving and loading | Yes | Not checked |
| Network game, Windows to Windows | Yes: two players in a mission, on one PC | Yes: two players in a mission, on one PC |
| Network game with or between Macs | Not tested | Not tested |
| Mac (Apple silicon) | Worked in [the earlier repository](https://github.com/Norther85/Commandos-BEL-recompile-win11-mac); not rebuilt from this one yet | Written, never run |

Neither game has been played from start to finish. Findings and what is next are
in [docs/plan.md](docs/plan.md).

## Which version of the games

GOG's releases, either or both:

| Game | Installer | Exe |
|---|---|---|
| Behind Enemy Lines | `setup_commandos_-_behind_enemy_lines_1.1_(23145).exe` and its `-1.bin` | `comandos.exe` |
| Beyond the Call of Duty | `setup_commandos_-_beyond_the_call_of_duty_1.1_(23150).exe` | `coman_mp.exe` |

## Build on Windows

1. Put the installers in `cd\` (or have the games installed from GOG).
2. Double-click `build.cmd`, or in PowerShell:

```powershell
.\build.ps1
```

It checks what it needs, unpacks the installers without running them, recompiles
and builds each game, checks the programs, and puts shortcuts on the desktop and
in the Start menu. Later runs redo only what has changed. It needs about 4 GB free,
Python 3.10+ with `pefile` and `capstone`, Visual Studio 2022 or its free Build
Tools with C++, and innoextract; `-InstallMissing` gets what is missing.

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

## Build on a Mac

For Apple silicon, with the same two Windows installers in `cd/`:

```bash
./build-mac.sh
```

It says what is missing and offers to install it with Homebrew, then makes an app
for each game in `commandos-recomp/<game>/build-mac/`. `./build-mac.sh --help` lists
the options. This version of the script, for two games, has not been run on a Mac
yet.

## Play

| Key | Effect |
|---|---|
| **F11** or **Alt+Enter** | Borderless full screen / window |
| **F12** | Scaling: sharp or smooth |
| **F10** | Window settings |
| **F9** | Colour |

Saves and settings are where the original keeps them:
`Documents\Pyro Studios\Commandos\OUTPUT`, and
`Documents\Pyro Studios\CommandosMissionPack\OUTPUT` for the expansion.

### Network game

1. On one PC, run `mpserver.exe` from the game's folder
   (`commandos-recomp\bel\game` or `commandos-recomp\btcod\game`). It is the game's
   own server, it is the same for both games, and it shows its address. It listens
   on TCP ports 4321 and 4322: allow it through the firewall for other PCs to join.
2. Each player: **New Game / Multiplayer Game**, a name and the server's address,
   then **Connect to Game Server**. The first to connect is the host and picks the
   mission. Up to six can play; all need the same game.

## Options of the programs

`commandos.exe` and `commandos_mp.exe` with no option play the game.

| Option | Effect |
|---|---|
| `--classic` | The original exclusive full screen (640x480); add `--bpp 16` |
| `--saves DIR` | Keep the profile and saves in this folder, for a second player on one PC |
| `--dry-run` | Only check that the game loads and every import is found |
| `--headless`, `--control FILE`, `--shot S FILE.bmp`, ... | For tests; `--help` lists them |

If a game crashes, a report with the recompiled source line is beside the program.

## Layout

```
build.ps1, build.cmd   everything on Windows
build-mac.sh           everything on a Mac
pcrecomp/              the recompiler toolkit and its runtimes
commandos-recomp/      tools and the Windows host, shared by both games
  bel/, btcod/         what is each game's own, and what is generated for it
docs/                  plan and findings, and a comparison of the two exes
cd/, extract/          your installers and the unpacked games (gitignored)
```

## Credits and licence

- Recompilation toolkit: **sp00nz**
  ([pcrecomp](https://github.com/sp00nznet/pcrecomp)), MIT, kept in `pcrecomp/`
  with local fixes. See `pcrecomp/NOTICE` and `pcrecomp/LICENSES/`.
- The Commandos project and the additions here are under the same MIT licence.
- Commandos is © Pyro Studios / Eidos Interactive. This repository contains none of
  its code or data.
