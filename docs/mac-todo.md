# To do on the Mac

What was added or fixed on Windows on 2026-12-27, and what it means for the Mac. Nothing here
has been built or run on a Mac yet. Tick a line off only when it was seen to work, and say who
saw it. The background is in [plan.md](plan.md), "Wide picture" and "Network missions at a wide
size".

## 1. First: does it still build and play as before?

The Mac build shares the lifted code and `src/runtime/wide.c`, and both changed.

- [ ] `git pull`, then `./build-mac.sh`. Both games are lifted again (`run_lift.py` changed):
      39,780 and 24,113 functions, 0 lift errors.
- [ ] `wide.c` compiles with clang. Six of the games' functions now go through it
      (`HOST_WRAPS`: size, open, view, step, change of state). With no size set they only pass
      the call on.
- [ ] Both games: menu, first mission, all four sizes of the Video menu, as before.
- [ ] A network game of each, on the Mac's own server: as before, 640x480.
- [ ] Start with full screen saved in the settings: does the window fill the screen at once?
      On Windows, Behind Enemy Lines came up small in the corner until F11 was pressed twice. The
      fix is in the Windows host only (`keep_active` before `present_show`, `host.c`); the Mac
      has another window code (`present_sdl.c`), so look before changing anything.

## 2. The wide picture (single player)

Windows: 1280x720 in the place of 1024x768, others in the F10 menu as experimental. On a Mac it
is off: `g_wide_w` stays 0 and the part that makes the files is inside `#ifdef _WIN32`.

- [ ] `wide.c`: make that part work without Windows. It uses `CreateDirectoryA`, `MoveFileExA`,
      `GetFileAttributesA`, `DeleteFileA`, `GetCurrentProcessId`, `_stricmp`, `_strnicmp` and `\`
      between folders: `mkdir`, `rename` (it replaces already), `access`, `unlink`, `getpid`,
      `strcasecmp`, `strncasecmp`, `/`.
- [ ] Where the two made files go: the folder with the saves, not the app itself (the app is
      signed and may be read-only).
- [ ] `OPEN_SHIM` hands the game a path of the computer. On a Mac the game's files go through
      `hle_path.c`, so it has to be a path the game can see there (`C:\...`), or that folder has
      to be made known to it.
- [ ] `mac/port.c` of both games: set `g_wide_w`, `g_wide_h` from the settings (1280x720 when
      nothing was chosen) and call `wide_start` once the image is mapped, before the game
      starts. The archive is `WARGAME.DIR` (bel) or `WAR_MP.DIR` (btcod).
- [ ] The menu item: `present_title.menu` and `.command`, as `picture_menu` in `host.c`. The
      Mac's F10 menu (`present_sdl.c`) already asks for them.
- [ ] The list of display modes needs nothing: `win32hle/ddraw.c` has all the sizes.
- [ ] Look at: menu background, top and right bars to their ends, mouse, every edge of the map
      (black, no smears), zoom with + and -, save and load, and CPU use.

## 3. Network missions at the server's size

Windows: `commandos-server.exe` says the size on TCP 4323 (one line, `COMMANDOS 1280x720`), the
game asks just before it connects to 4321. A Mac does not ask yet and plays at 640x480 on any server.

- [ ] Needs part 2 first: the mission's frame comes from the same made files.
- [ ] The question: `ask_size` in `host.c` is the model. On a Mac `connect` is `w_connect` in
      `win32hle/wsock32.c`; it needs a hook there that `mac/port.c` can set. Wait 1 s at most,
      without stopping the other guest threads, and take only a size of our own list. Then
      `wide_net(w, h)`.
- [ ] The Mac's server (`server/mac/port.c`): a `--size WxH` and a thread that answers on 4323,
      and `Commandos Server.command` (made in `build-mac.sh`) asks 1, 2 or 3, as the Windows one.
      Its texts and its test name only ports 4321 and 4322.
- [ ] `tools/players.py`: `--wide` and `--net` do nothing on a Mac.
- [ ] Test, both games: 640x480, 1280x720, 1920x1080; into the mission, Esc, back; the pause
      screen in its place; move a commando and see it on the other screen.

## 4. A Mac and a PC together

- [ ] A Windows player at 1280x720 with a Mac player at 640x480 in one mission: do they stay in
      step? Until part 3 is done this is what happens on a wide server, and it was never tried.
      If not, use the 640x480 server until then.
- [ ] The server on the PC and on the Mac, two real computers. The PC's firewall: TCP 4321, 4322
      and 4323.

## 5. Not checked on Windows either

- [ ] Saving and loading with a wide picture.
- [ ] The F10 item itself, pressed by hand.
- [ ] Later missions, and the end of a mission in a network game.
- [ ] The expansion's network game by hand, and at 1920x1080.
- [ ] The Start menu shortcut of the server (`build.ps1`).

## For the other projects

- The toolkit's new `native32_dd_mode` is Windows only (`native32.c`).
- Jagged Alliance 2's Windows host has the same order of calls as the full screen fault above:
  start it with full screen saved, and look.
