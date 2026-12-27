#!/usr/bin/env python3
"""Runs players of a game with no window, for tests: single and network games.

    py -3 tools/players.py bel up 2 [--server]    start players 1 and 2 (and the game's
                                                  own mpserver.exe), and wait: quit ends it
                                                  --window: in windows, to play by hand
                                                  --wide 1920x1080: that picture for 1024x768;
                                                  1280x720,off: player 1 with it, the others without
                                                  --net 1280x720: a server that wants the missions at that size
    py -3 tools/players.py bel do 1 "click 320 240" "wait 2" "shot"
    py -3 tools/players.py bel quit

Each player is the recompiled program with no window (on Windows, on a hidden
desktop), muted, with its own saves folder (the user's own are not touched).
`do` adds the lines to the file the program follows (--control): click X Y,
key VK, type TEXT (on a Mac also move X Y); `wait S` waits here, and `shot`
saves the picture as a PNG and prints its path. Everything is in
<game>/work/players/, or players-mac/.

On a Mac it is python3 for py -3, the programs are the ones build-mac.sh makes,
and the server is mpserver.exe recompiled like the games (server/).
"""
import os
import shutil
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))   # python -I leaves it out
os.environ['COMMANDOS_GAME'] = sys.argv[1] if len(sys.argv) > 1 else 'bel'
from games import GAME, PROJECT, WORK  # noqa: E402

MAC = sys.platform == 'darwin'
BUILD, EXE = ('build-mac', '') if MAC else ('build', '.exe')
HOST = os.environ.get('PLAYER_EXE') or {'bel': 'commandos', 'btcod': 'commandos_mp'}[GAME] + EXE   # another build in <game>/build
SERVER = os.environ.get('SERVER_EXE') or 'mpserver'    # the Mac's, the same way
BASE = os.path.join(PROJECT, GAME)
DIR = os.environ.get('PLAYERS_DIR') or os.path.join(WORK, 'players-mac' if MAC else 'players')
WIDE = (sys.argv[sys.argv.index('--wide'):][1] if '--wide' in sys.argv else 'off').split(',')
NET = sys.argv[sys.argv.index('--net'):][1] if '--net' in sys.argv else None
QUIET = {} if MAC else {'creationflags': 0x08000000}   # CREATE_NO_WINDOW


def wide(n):                                    # the last one given is for the players after it too
    return WIDE[min(n, len(WIDE)) - 1]


def place(n, name):
    return os.path.join(DIR, str(n), name)


def server_command():
    if not MAC:
        return [os.path.join(BASE, BUILD, 'commandos-server.exe'), NET] if NET else [os.path.join(BASE, 'game', 'mpserver.exe')]
    own = os.path.join(PROJECT, 'server')
    return [os.path.join(own, BUILD, SERVER), '--game', os.path.join(BASE, 'game'),
            '--rebased', os.path.join(own, 'work', 'rebased'), '--data', os.path.join(DIR, 'server'), '--size', NET or '640x480']


def player_command(n, window):
    program = os.path.join(BASE, BUILD, HOST)
    if not MAC:
        return [program, '--run', '--windowed' if window else '--headless', '--saves', place(n, 'saves'),
                '--control', place(n, 'control.txt'), '--wide', wide(n)]
    return [program, '--game', os.path.join(BASE, 'game'), '--rebased', os.path.join(WORK, 'rebased'),
            '--data', place(n, 'saves'), '--control', place(n, 'control.txt'), '--wide', wide(n)] + ([] if window else ['--headless'])


def up(count, server, window):
    shutil.rmtree(DIR, ignore_errors=True)
    procs = []
    os.makedirs(DIR)
    if server:
        log = open(os.path.join(DIR, 'server.log'), 'wb')
        procs.append(subprocess.Popen(server_command(), cwd=DIR, stdout=log, stderr=log, **QUIET))
        time.sleep(1)
    for n in range(1, count + 1):
        os.makedirs(place(n, 'saves'))
        open(place(n, 'control.txt'), 'w').close()
        if WIDE != ['off']:                     # the last size of the Video menu: 1024x768, or the wide one
            cfg = os.path.join(place(n, 'saves'), *(['User', 'Documents'] if MAC else []), 'Pyro Studios',
                               {'bel': 'Commandos', 'btcod': 'CommandosMissionPack'}[GAME], 'OUTPUT')
            os.makedirs(cfg)
            with open(os.path.join(cfg, 'COMANDO.CFG'), 'w', newline='\r\n') as f:
                f.write('SAVA\n.SIZE [ .INITSIZE 4 ]\n.PROFILE [ .USER 0 ]\n')
        log = open(place(n, 'log.txt'), 'wb')
        env = os.environ if window or not MAC else {**os.environ, 'SDL_AUDIODRIVER': 'dummy'}
        procs.append(subprocess.Popen(player_command(n, window), stdout=log, stderr=log, env=env))
    print('up:', ' '.join(str(p.pid) for p in procs), flush=True)
    stop = os.path.join(DIR, 'quit')
    t0 = time.time()
    ended = set()
    while not os.path.exists(stop) and time.time() - t0 < 4 * 3600:
        for p in procs:
            if p.poll() is not None and p.pid not in ended:
                ended.add(p.pid)
                print(f'{p.pid} ended, {p.returncode}', flush=True)
        if len(ended) == len(procs):
            break
        time.sleep(0.5)
    for p in procs:
        if p.poll() is None:
            p.kill()


def shot(n):
    k = 0
    while os.path.exists(place(n, f'shot{k}.png')):
        k += 1
    bmp, png = place(n, f'shot{k}.bmp'), place(n, f'shot{k}.png')
    if MAC:                                     # the Mac program writes PNG itself
        send(n, 'shot ' + png)
        size = 0
        for _ in range(100):
            time.sleep(0.1)
            now = os.path.getsize(png) if os.path.exists(png) else 0
            if now and now == size:
                print(png)
                return
            size = now
        print(f'player {n}: no picture')
        return
    send(n, 'shot ' + bmp)
    from PIL import Image
    for _ in range(100):
        time.sleep(0.1)
        try:
            Image.open(bmp).convert('RGB').save(png)
            os.remove(bmp)
            print(png)
            return
        except (OSError, SyntaxError):
            pass
    print(f'player {n}: no picture')


def send(n, line):
    with open(place(n, 'control.txt'), 'a', newline='\n') as f:
        f.write(line + '\n')


def main():
    what = sys.argv[2] if len(sys.argv) > 2 else ''
    if what == 'up':
        up(int(sys.argv[3]), '--server' in sys.argv, '--window' in sys.argv)
    elif what == 'do':
        for line in sys.argv[4:]:
            if line.startswith('wait '):
                time.sleep(float(line[5:]))
            elif line == 'shot':
                shot(sys.argv[3])
            else:
                send(sys.argv[3], line)
    elif what == 'quit':
        open(os.path.join(DIR, 'quit'), 'w').close()
    else:
        sys.exit(__doc__)


if __name__ == '__main__':
    main()
