"""The two games of the Commandos Ammo Pack: the one table the tools read.

One host (src/runtime/host.c) and one set of tools serve both; what is a
game's own is here and in its folder: bel/ (Behind Enemy Lines) and btcod/
(Beyond the Call of Duty). Everything generated stays in that folder too:
game (a link to the game), work/, src/recomp/gen/, build/, build-mac/.

The game is chosen with COMMANDOS_GAME=bel|btcod.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.dirname(HERE)                       # commandos-recomp/

GAMES = {
    'bel': {
        'title': 'Commandos: Behind Enemy Lines',
        # module -> base: the linked one, unchanged. Keep in step with
        # EXE_NAME in bel/CMakeLists.txt.
        'modules': {'Comandos.exe': 0x00400000},
        # the exes this project has been run with, by sha256
        'known': {'Comandos.exe': {
            '349fab97a81f0e1403adaac410d38a08b0bb92f8399405715e6e0c640a2d0dd7':
                'the 2009 release, as GOG sells it (installer 1.1, build 23145)',
            'd4d0c4d62726e80a58607a169423bbb836c19e68b75052c6981824969f02c633':
                'the 1998 Win95 retail CD (EIDOS), COMANDOS\\Comandos.exe, linked 1998-07-31',
            '1c175899c022de70710c34bc6300f46097fb60145a96dca89593d2123a3a2b4a': 'the 1998 European CD',
        }},
    },
    'btcod': {
        'title': 'Commandos: Beyond the Call of Duty',
        'modules': {'coman_mp.exe': 0x00400000},
        'known': {'coman_mp.exe': {
            '513df4d9d5e165fd57d295d3c137bacbb00fc344eca472ba4ef627c89b776367':
                'the GOG release (installer 1.1, build 23150), linked 2009-09-10',
        }},
    },
}


def current():
    g = os.environ.get('COMMANDOS_GAME', '').lower()
    if g not in GAMES:
        sys.exit('set COMMANDOS_GAME to one of: ' + ', '.join(GAMES))
    return g


GAME = current()
MODULES = GAMES[GAME]['modules']
KNOWN = GAMES[GAME]['known']
ROOT = os.path.join(PROJECT, GAME)
WORK = os.path.join(ROOT, 'work')
GEN = os.path.join(ROOT, 'src', 'recomp', 'gen')
TOOLS = os.path.join(os.environ.get('PCRECOMP', os.path.join(PROJECT, '..', 'pcrecomp')), 'tools')
