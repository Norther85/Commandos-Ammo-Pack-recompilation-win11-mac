# To do on the Mac

What was added or fixed on Windows on 2026-12-27, and what it meant for the Mac. The Mac has all of
it since that evening; how is in [plan.md](plan.md), "The wide picture on a Mac" and "Network
missions at a wide size". Tick a line off only when it was seen to work, and say who saw it.

"Script" is a test run on 2026-12-27, M4, macOS 26.5.1, with no window unless it says so. **Nothing
here has been played by hand yet.**

## 1. Does it still build and play as before?

- [x] `./build-mac.sh`: both games are lifted again, 39,780 and 24,113 functions, 0 lift errors, and
      built with no warnings (script).
- [x] `wide.c` compiles with clang. Six of the games' functions go through it (`HOST_WRAPS`: size,
      open, view, step, change of state). With `--wide off` they only pass the call on (script).
- [x] Both games: menu, first mission, every size of the Video menu (script).
- [x] A network game of each, on the Mac's own server: 640x480, as before (script).
- [x] Start with full screen saved: both fill the 3440x1440 screen at once (script, in a window).
      F11 then left a window as big as the desktop; fixed in `screen.c`.

## 2. The wide picture (single player)

1280x720 in the place of 1024x768 when nothing was chosen; the others are in the settings menu
(Cmd+comma, or Picture in the top bar), marked experimental.

- [x] The two made files: in `wide/`, in the folder with the saves. Byte for byte as on Windows.
- [x] Menu background, top and right bars to their ends, the four corners of the map, zoom, at
      1280x720 and 1920x1080 (script). At 1920x1080 a narrow map leaves black beside it, as on Windows.
- [x] Save and load (script). A copy of the user's own save, made at 1024x768, opens at 1280x720.
- [x] CPU, of one core: 6% at 1280x720, 12% at 1920x1080 (script), since the C is optimised.
- [x] The settings menu: opened and used with keys and from the top bar, kept for the next start
      (script, in a window).
- [ ] By hand: the menu with the mouse, a mission, the edges of the map.

## 3. Network missions at the server's size

- [x] The game asks the server, and the Mac's server says it: `--size`, and
      `Commandos Server.command` asks 1, 2 or 3 (script).
- [x] Both games at 640x480, 1280x720 and 1920x1080: into the mission, Esc, the pause screen in its
      place, back, and an order to a commando seen on the other screen (script).
- [x] A server that says no size: 640x480 (script, BEL).
- [ ] By hand.

## 4. A Mac and a PC together

- [x] On one Mac, the PC's own programs of 2026-12-27 in CrossOver (script, no window): BEL at
      1280x720 and BCD at 1920x1080, a Mac hosting, on the Mac's server; BEL at 1280x720, two Macs
      on the PC's `commandos-server.exe`. In step, through Esc and back.
- [x] Different sizes in one mission, 1280x720 beside 640x480 (script, BEL, 15 s of it).
- [ ] The server on the PC and on the Mac, two real computers. The PC's firewall: TCP 4321, 4322
      and 4323.

## 5. Not checked on either system

- [ ] The F10 item itself, pressed by hand (Windows).
- [x] The size kept for the next start: after a wide picture it was 640x480 every time (found by the user on a Mac,
      2026-12-31). Fixed, how is in [plan.md](plan.md): BEL on a Mac, all cases (script).
- [ ] The same for BCD, and for both games **on Windows**. `wide.c`, `host.c`, `run_lift.py` and `commandos.cmake`
      changed: lift, build, then QUIT GAME at 1280x720 and start again; the same with a size of the Video menu, with one
      picked in the F10 menu, and after a network game.
- [x] Esc that shows no menu in a mission (the user, BEL on a Mac, 2026-12-31): two causes found and mended
      (script, in full screen and in a window; [plan.md](plan.md)).
- [ ] Esc in a mission on a Mac, by hand, for longer than a minute's test.
- [ ] Later missions, and the end of a mission in a network game.
- [ ] The expansion's network game by hand at a wide size.
- [ ] The Start menu shortcut of the server (`build.ps1`).
- [ ] The Windows build with the changed `wide.c`, `commandos.cmake` and `pcrecomp_gen.cmake`.

## For the other projects

- The toolkit's new `native32_dd_mode` is Windows only (`native32.c`).
- Jagged Alliance 2's Windows host has the same order of calls as the full screen fault that
  Behind Enemy Lines had on Windows (plan.md): start it with full screen saved, and look.
- `screen.c` (the window after a start in full screen), the port's own lines in the settings menu
  and `hle_ws_connect_hook`: Jagged Alliance 2's copy of the toolkit has none of them yet.
