#!/usr/bin/env python3
"""Runs players of a game with no window, for tests: single and network games.

    py -3 tools/players.py bel up 2 [--server]    start players 1 and 2 (and the game's
                                                  own mpserver.exe), and wait: quit ends it
                                                  --window: in windows, to play by hand
    py -3 tools/players.py bel do 1 "click 320 240" "wait 2" "shot"
    py -3 tools/players.py bel quit

Each player is the recompiled program on a hidden desktop, muted, with its own
saves folder (the user's own are not touched). `do` adds the lines to the file
the program follows (--control): click X Y, key VK, type TEXT; `wait S` waits
here, and `shot` saves the picture as a PNG and prints its path. Everything is
in <game>/work/players/. Windows only.
"""
import os
import shutil
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))   # python -I leaves it out
os.environ['COMMANDOS_GAME'] = sys.argv[1] if len(sys.argv) > 1 else 'bel'
from games import GAME, PROJECT, WORK  # noqa: E402

HOST = os.environ.get('PLAYER_EXE') or {'bel': 'commandos.exe', 'btcod': 'commandos_mp.exe'}[GAME]   # another build in <game>/build
BASE = os.path.join(PROJECT, GAME)
DIR = os.path.join(WORK, 'players')


def place(n, name):
    return os.path.join(DIR, str(n), name)


def up(count, server, window):
    shutil.rmtree(DIR, ignore_errors=True)
    procs = []
    os.makedirs(DIR)
    if server:
        log = open(os.path.join(DIR, 'server.log'), 'wb')
        procs.append(subprocess.Popen([os.path.join(BASE, 'game', 'mpserver.exe')], cwd=DIR, stdout=log,
                                      stderr=log, creationflags=subprocess.CREATE_NO_WINDOW))
        time.sleep(1)
    for n in range(1, count + 1):
        os.makedirs(place(n, 'saves'))
        open(place(n, 'control.txt'), 'w').close()
        log = open(place(n, 'log.txt'), 'wb')
        procs.append(subprocess.Popen(
            [os.path.join(BASE, 'build', HOST), '--run', '--windowed' if window else '--headless', '--saves', place(n, 'saves'),
             '--control', place(n, 'control.txt')], stdout=log, stderr=log))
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
