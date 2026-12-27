#!/bin/bash
# build-mac.sh: the Commandos Ammo Pack as Mac apps, built on this Mac from your
# own copy of the games: Behind Enemy Lines (bel) and Beyond the Call of Duty
# (btcod), both or either, and the network server that comes with them. It
# checks what the Mac needs and says how to get anything missing, then recompiles
# each game's exe to C, builds that and makes the app.
#
#   ./build-mac.sh        every game it finds: GOG's offline installers (the
#                         Windows ones, setup_commandos_*.exe with any -1.bin)
#                         in cd/, and games built here before
#   ./build-mac.sh GAME   one game: its GOG installer, or a folder with its exe
#                         (comandos.exe or coman_mp.exe)
#
#   --game bel|btcod   only this one
#   --check            check the Mac and the games; build nothing
#   --install          install what is missing with Homebrew, without asking
#   --language LANG    the language to unpack from GOG's installer: en-US (the
#                      default), de-DE, es-ES, fr-FR or it-IT
#   --relift           recompile the exe to C even if the C is up to date
#   --quick            compile without optimising: quicker to build, slower to run
#   --smoke            then a short test run, with no window
#   -h, --help         this help
#
# Your games, the C made from them and the apps stay on this Mac (git ignores
# them all). The apps are for you, not for sharing.

set -u
set -o pipefail

ROOT=$(cd "$(dirname "$0")" && pwd) || exit 1
CODE=$ROOT/commandos-recomp
VENV=$ROOT/pcrecomp/.venv
VPY=$VENV/bin/python
MACPORT=$ROOT/pcrecomp/tools/macport/macport.py
SERVER=$CODE/server
SRVDIR="$SERVER/build-mac/Commandos Server"
SRV_SHA=c0f09cdd3aa9c6a5f0ca4bc43c1b2696f6fbb6911e26a0ec26de5f3d93416476   # in both of GOG's releases

# What is a game's own: its exe and data, the release this is tested with (by
# sha256), and the 1998 CDs, where saving does not work.
CD_SHAS=''
pick_game() {
  G=$1
  case $G in
    bel) NAME='Behind Enemy Lines' EXENAME=comandos.exe DATNAME=wargame.dir GEN=Comandos TARGET=commandos
         SETUP='setup_commandos_-_behind_enemy_lines_*.exe'
         GOG_SHA=349fab97a81f0e1403adaac410d38a08b0bb92f8399405715e6e0c640a2d0dd7
         CD_SHAS='d4d0c4d62726e80a58607a169423bbb836c19e68b75052c6981824969f02c633
1c175899c022de70710c34bc6300f46097fb60145a96dca89593d2123a3a2b4a' ;;
    btcod) NAME='Beyond the Call of Duty' EXENAME=coman_mp.exe DATNAME=war_mp.dir GEN=coman_mp TARGET=commandos_mp
         SETUP='setup_commandos_-_beyond_the_call_of_duty_*.exe'
         GOG_SHA=513df4d9d5e165fd57d295d3c137bacbb00fc344eca472ba4ef627c89b776367 ;;
    *) echo "--game bel or btcod, not $G" >&2; exit 1 ;;
  esac
  PROJ=$CODE/$G
  REL=commandos-recomp/$G
  GAME=$PROJ/game
  APP="$PROJ/build-mac/Commandos - $NAME.app"
  DATA="$HOME/Library/Application Support/Commandos - $NAME"
}

if [ -t 1 ]; then
  B=$'\033[1m' GRN=$'\033[32m' YEL=$'\033[33m' RED=$'\033[31m' N=$'\033[0m'
else
  B='' GRN='' YEL='' RED='' N=''
fi
step() { printf '\n%s%s%s\n' "$B" "$1" "$N"; }
ok()   { printf '  %sok%s    %s\n' "$GRN" "$N" "$1"; }
no()   { printf '  %sNO%s    %s\n' "$RED" "$N" "$1"; }
note() { printf '  %snote%s  %s\n' "$YEL" "$N" "$1"; }
# What you have to do, line by line; then the script stops.
todo() {
  printf '\n%sTo do:%s\n' "$B" "$N"
  for line in "$@"; do printf '  %s\n' "$line"; done
  printf '\nThen run %s again.\n' "$0"
  exit 1
}
fail() { printf '\n%s%s%s\n' "$RED" "$*" "$N" >&2; exit 1; }
ask() {
  [ -t 0 ] || return 1
  printf '%s [y/N] ' "$1"
  read -r answer || return 1
  case $answer in [yY]*) return 0 ;; esac
  return 1
}
have() { command -v "$1" >/dev/null 2>&1; }
lower() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }
# The file in folder $1 named $2, in any case.
find_in() {
  local f
  for f in "$1"/*; do
    if [ -e "$f" ] && [ "$(lower "$(basename "$f")")" = "$2" ]; then printf '%s\n' "$f"; return 0; fi
  done
  return 1
}
py_ok() { "$1" -c 'import sys; sys.exit(sys.version_info < (3, 10))' 2>/dev/null; }
py_version() { "$1" -c 'import platform; print(platform.python_version())'; }
venv_ok() {
  [ -x "$VPY" ] && "$VPY" -c 'import sys, pefile, capstone
sys.exit(sys.version_info < (3, 10) or capstone.cs_version()[0] != 5)' 2>/dev/null
}

ARGS=("$@")
CHECK=0 INSTALL=0 RELIFT=0 SMOKE=0 QUICK=0 GOG_LANG=en-US GIVEN='' ONLY=''
while [ $# -gt 0 ]; do
  case $1 in
    --check) CHECK=1 ;;
    --install) INSTALL=1 ;;
    --relift) RELIFT=1 ;;
    --smoke) SMOKE=1 ;;
    --quick) QUICK=1 ;;
    --game)
      [ $# -ge 2 ] || fail "--game needs one: bel or btcod"
      ONLY=$2; shift ;;
    --game=*) ONLY=${1#*=} ;;
    --language)
      [ $# -ge 2 ] || fail "--language needs a language: en-US, de-DE, es-ES, fr-FR or it-IT"
      GOG_LANG=$2; shift ;;
    --language=*) GOG_LANG=${1#*=} ;;
    -h|--help) sed -n '2,/^$/{s/^# \{0,1\}//;p;}' "$0"; exit 0 ;;
    -*) fail "$1: no such option (--help lists them)" ;;
    *) [ -z "$GIVEN" ] || fail "one game only (--help says what to give)"; GIVEN=$1 ;;
  esac
  shift
done
case $GOG_LANG in
  en-US|de-DE|es-ES|fr-FR|it-IT) ;;
  *) fail "--language $GOG_LANG: GOG's installer has en-US, de-DE, es-ES, fr-FR and it-IT" ;;
esac

# With no game named: every one there is, each in a run of its own.
if [ -z "$GIVEN" ]; then
  found=''
  for g in bel btcod; do
    [ -z "$ONLY" ] || [ "$ONLY" = "$g" ] || continue
    pick_game "$g"
    if [ -e "$GAME" ] || [ -L "$GAME" ] || ls "$ROOT/cd/"$SETUP >/dev/null 2>&1; then found="$found $g"; fi
  done
  if [ -n "$ONLY" ]; then
    pick_game "$ONLY"
  elif [ -n "$found" ]; then
    for g in $found; do
      /bin/bash "$0" --game "$g" ${ARGS[@]+"${ARGS[@]}"} || exit 1
    done
    [ "$CHECK" = 0 ] || exit 0
    step "Everything is built"
    for g in $found; do pick_game "$g"; echo "  $APP"; done
    [ ! -d "$SRVDIR" ] || echo "  $SRVDIR"
    exit 0
  else
    fail "No game yet. Put GOG's offline installers (setup_commandos_*.exe, with any -1.bin) in cd/, or name one: $0 --help"
  fi
fi

# What was given: GOG's installer, or the game's folder (or its exe).
KIND=''
if [ -n "$GIVEN" ]; then
  [ -e "$GIVEN" ] || fail "$GIVEN: no such file or folder"
  GIVEN=$(cd "$(dirname "$GIVEN")" && pwd)/$(basename "$GIVEN")
  if [ ! -d "$GIVEN" ]; then
    case $(lower "$(basename "$GIVEN")") in
      comandos.exe|comandos_w10.exe|coman_mp.exe) GIVEN=$(dirname "$GIVEN") ;;
      setup_*beyond_the_call*.exe) KIND=installer WHICH=btcod ;;
      setup_*behind_enemy*.exe) KIND=installer WHICH=bel ;;
      *) fail "$GIVEN: give GOG's installer (setup_commandos_*.exe) or the folder with the game's exe" ;;
    esac
  fi
  if [ -z "$KIND" ]; then
    KIND=folder WHICH=''
    for d in "$GIVEN" "$GIVEN/app"; do
      [ -z "$WHICH" ] && find_in "$d" coman_mp.exe >/dev/null && WHICH=btcod
      [ -z "$WHICH" ] && find_in "$d" comandos.exe >/dev/null && WHICH=bel
    done
    [ -n "$WHICH" ] || fail "$GIVEN: neither comandos.exe nor coman_mp.exe is in it"
  fi
  [ -z "$ONLY" ] || [ "$ONLY" = "$WHICH" ] || fail "$GIVEN is $WHICH, not $ONLY"
  pick_game "$WHICH"
elif [ ! -e "$GAME" ]; then                     # not unpacked yet: the installer in cd/
  for f in "$ROOT/cd/"$SETUP; do
    if [ -e "$f" ]; then GIVEN=$f KIND=installer; break; fi
  done
fi
step "Commandos: $NAME"

# ---------------------------------------------------------------- the Mac
step "This Mac"
[ "$(uname -s)" = Darwin ] || fail "This script is for macOS. On Windows, README.md has the steps."
if [ "$(sysctl -n sysctl.proc_translated 2>/dev/null)" = 1 ]; then
  no "this Terminal runs under Rosetta, as an Intel program"
  todo "Quit Terminal. In Finder, Applications, Utilities, choose Terminal, Get Info," \
       "and untick \"Open using Rosetta\"."
fi
if [ "$(uname -m)" = arm64 ]; then
  ok "macOS $(sw_vers -productVersion) on Apple silicon"
else
  note "macOS $(sw_vers -productVersion) on an Intel Mac: it should build, but it was tested only on Apple silicon"
fi
FREE=$(df -Pk "$ROOT" | awk 'NR == 2 {print int($4 / 1048576)}')
if [ "$FREE" -lt 2 ]; then
  no "free space: $FREE GB, where about 2 GB is needed (the game, the C, the build)"
  todo "Make room on this disk, or move this folder to a disk with more"
fi
ok "free space: $FREE GB (about 2 GB is needed)"

if xcode-select -p >/dev/null 2>&1 && xcrun --find clang >/dev/null 2>&1; then
  ok "Xcode command line tools: $(xcrun clang --version 2>/dev/null | head -1)"
else
  no "Xcode command line tools: the C compiler"
  todo "xcode-select --install" "(a window asks to install them; it takes a few minutes)"
fi

BREW=$(command -v brew 2>/dev/null)
ON_PATH=$BREW
if [ -z "$BREW" ]; then
  for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    if [ -x "$b" ]; then BREW=$b; break; fi
  done
fi
if [ -z "$BREW" ]; then
  no "Homebrew: it installs the tools and libraries the build uses"
  todo "Install Homebrew, as https://brew.sh shows:" \
       '  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"' \
       'and run the "Next steps" commands it prints at its end.'
fi
BREW_PREFIX=$("$BREW" --prefix)
if [ "$(uname -m)" = arm64 ] && [ "$BREW_PREFIX" != /opt/homebrew ]; then
  no "Homebrew in $BREW_PREFIX: that is the Intel one, and this Mac needs the Apple silicon one"
  todo "Install Homebrew again (https://brew.sh) in a Terminal that is not under Rosetta: it goes to /opt/homebrew"
fi
PATH=$BREW_PREFIX/bin:$BREW_PREFIX/sbin:$PATH
ok "Homebrew, in $BREW_PREFIX"
[ -n "$ON_PATH" ] || note "brew is not on your PATH: run the \"Next steps\" Homebrew printed when it installed"

# ---------------------------------------------------------------- tools and libraries
step "Tools and libraries"
MISSING=''
need_cmd() {   # the command, its Homebrew formula, what it is for
  if have "$1"; then ok "$1: $3"; else no "$1: $3"; MISSING="$MISSING $2"; fi
}
need_lib() {   # the pkg-config module, its Homebrew formula, what it is for
  if have pkg-config && pkg-config --exists "$1"; then
    ok "$1 $(pkg-config --modversion "$1"): $3"
  else
    no "$1: $3"; MISSING="$MISSING $2"
  fi
}
need_cmd cmake cmake "runs the build"
need_cmd ninja ninja "runs the build"
need_cmd pkg-config pkgconf "finds the libraries"
need_lib sdl2 sdl2 "the window, the sound, the mouse and the keys"
need_lib SDL2_ttf sdl2_ttf "text drawn with fonts"
need_lib libavformat ffmpeg "the movies"
if [ "$KIND" = installer ]; then need_cmd innoextract innoextract "unpacks GOG's installer"; fi

PY=''
if venv_ok; then
  ok "Python $(py_version "$VPY"), with pefile and capstone (pcrecomp/.venv): runs the recompiler"
elif [ -x "$VPY" ] && py_ok "$VPY"; then
  ok "Python $(py_version "$VPY") (pcrecomp/.venv): pefile and capstone go into it when building"
else
  for p in python3.13 python3.12 python3.14 python3.11 python3.10 python3; do
    c=$(command -v "$p" 2>/dev/null) || continue
    if py_ok "$c"; then PY=$c; break; fi
  done
  if [ -n "$PY" ]; then
    ok "Python $(py_version "$PY"): runs the recompiler (pcrecomp/.venv is made from it when building)"
  else
    no "Python 3.10 or newer: runs the recompiler"; MISSING="$MISSING python"
  fi
fi

if [ -n "$MISSING" ]; then
  echo
  if [ "$INSTALL" = 1 ] || { [ "$CHECK" = 0 ] && ask "Install them now with Homebrew (brew install$MISSING)?"; }; then
    # shellcheck disable=SC2086  # MISSING is a list of formulas
    "$BREW" install $MISSING || fail "brew install failed: see above"
    exec /bin/bash "$0" ${ARGS[@]+"${ARGS[@]}"}
  fi
  todo "brew install$MISSING"
fi

# ---------------------------------------------------------------- the game
step "Your game"
mkdir -p "$PROJ/work" || fail "cannot write in $PROJ"
MARK=$PROJ/work/game-unpacked-from        # which installer and language $REL/game came from
GAMEDIR=$GAME
if [ "$KIND" = installer ]; then
  if [ "$G" = bel ] && ! ls "${GIVEN%.*}"-1.bin >/dev/null 2>&1; then
    no "$(basename "${GIVEN%.*}")-1.bin is not beside the installer"
    todo "Download both files of GOG's offline installer (the .exe and the -1.bin) into one folder"
  fi
  ok "GOG's installer: $(basename "$GIVEN"), $GOG_LANG"
  if [ -e "$GAME" ] && [ ! -L "$GAME" ]; then
    if [ "$(cat "$MARK" 2>/dev/null)" = "$(basename "$GIVEN") $GOG_LANG" ]; then
      ok "unpacked before, into $REL/game"
      KIND=unpacked
    else
      no "$REL/game is there already: a game unpacked or copied there before"
      todo "Remove it (rm -rf $REL/game) to unpack this installer there," \
           "or run $0 with no GAME to build the game that is there"
    fi
  elif [ "$CHECK" = 1 ]; then
    note "it is unpacked into $REL/game when building, and $EXENAME checked then"
  else
    tmp=$PROJ/work/unpack
    rm -rf "$tmp" && mkdir -p "$tmp" || fail "cannot make $tmp"
    echo "  unpacking"
    if ! innoextract --gog --language "$GOG_LANG" --silent -d "$tmp" "$GIVEN" > "$tmp.log" 2>&1; then
      tail -5 "$tmp.log"
      fail "innoextract could not unpack $(basename "$GIVEN") (its whole output: $tmp.log)"
    fi
    exe=$(find "$tmp" -maxdepth 3 -type f -iname "$EXENAME" | head -1)
    [ -n "$exe" ] || fail "the installer had no $EXENAME: is it GOG's Commandos: $NAME?"
    # innoextract puts the installer's own files beside the game's: its setup
    # pictures (tmp), uninstaller (commonappdata), redistributables (__redist)
    # and GOG Galaxy's files (app). The game uses none of them.
    for d in tmp commonappdata __redist app; do rm -rf "${exe%/*}/$d"; done
    rm -f "$GAME"                                  # a link to a folder given before
    mv "${exe%/*}" "$GAME" || fail "cannot move the game to $GAME"
    rm -rf "$tmp" "$tmp.log"
    printf '%s %s\n' "$(basename "$GIVEN")" "$GOG_LANG" > "$MARK"
    ok "unpacked into $REL/game"
    KIND=unpacked
  fi
elif [ "$KIND" = folder ]; then
  GAMEDIR=$GIVEN
  if ! find_in "$GAMEDIR" "$EXENAME" >/dev/null && [ -d "$GAMEDIR/app" ]; then GAMEDIR=$GAMEDIR/app; fi
  if [ -e "$GAME" ] && [ ! -L "$GAME" ]; then
    if [ "$(cd "$GAME" && pwd -P)" != "$(cd "$GAMEDIR" && pwd -P)" ]; then
      no "$REL/game is a folder already, not a link to one"
      todo "Remove it or move it away to build $GIVEN," \
           "or run $0 with no GAME to build the game that is there"
    fi
  elif [ "$CHECK" = 0 ]; then
    rm -f "$GAME" && ln -s "$GAMEDIR" "$GAME" || fail "cannot link $GAME to $GAMEDIR"
  fi
  ok "$GAMEDIR ($REL/game links to it)"
elif [ -L "$GAME" ] && [ ! -e "$GAME" ]; then
  no "$REL/game links to $(readlink "$GAME"), which is not there any more"
  todo "Run $0 with your game's folder or GOG's installer"
elif [ ! -e "$GAME" ]; then
  no "no game given yet"
  todo "Give this script your copy of the game, one of:" \
       "  $0 \"\$HOME/Downloads/setup_commandos_..._1.1_(...).exe\"" \
       "      GOG's offline installer (the Windows one), with its -1.bin in the same folder" \
       "  $0 /path/to/Commandos" \
       "      the folder with $EXENAME, from a PC the game is installed on"
else
  ok "$REL/game$( [ -L "$GAME" ] && printf ' (a link to %s)' "$(readlink "$GAME")")"
fi

SHA=''
if [ "$KIND" != installer ]; then
  EXE=$(find_in "$GAMEDIR" "$EXENAME") || {
    no "no $EXENAME in $GAMEDIR"
    todo "Give the folder the game is installed in: the one with $EXENAME and $DATNAME"
  }
  find_in "$GAMEDIR" "$DATNAME" >/dev/null || {
    no "no $DATNAME beside $EXENAME: that is the game's data"
    todo "Give the whole game folder: $EXENAME, $DATNAME and the DATOS and VIDEO folders"
  }
  SHA=$(shasum -a 256 "$EXE" | awk '{print $1}')
  if [ "$SHA" = "$GOG_SHA" ]; then
    ok "$(basename "$EXE"): GOG's release (the tested one)"
  elif [ -n "$CD_SHAS" ] && printf '%s\n' "$CD_SHAS" | grep -qx "$SHA"; then
    no "$(basename "$EXE"): a 1998 CD version. Saving does not work in it, and it wants its CD"
    todo "Build the 2009 release instead: GOG sells it, in all five languages." \
         "(pcrecomp/docs/MACOS.md has the steps for building a CD version by hand.)"
  else
    note "$(basename "$EXE") is not a version this was tested with (sha256 ${SHA:0:16}...):"
    note "it is built anyway, but may crash where it differs. GOG's release is the tested one."
  fi
fi

if [ "$CHECK" = 1 ]; then
  step "Ready"
  if [ -n "$GIVEN" ]; then echo "  To build the app: $0 \"$GIVEN\""; else echo "  To build the app: $0"; fi
  exit 0
fi

# ---------------------------------------------------------------- Python packages
if ! venv_ok; then
  step "Python packages, in pcrecomp/.venv"
  if [ -e "$VENV" ] && ! py_ok "$VPY"; then
    no "pcrecomp/.venv is there, but not with Python 3.10 or newer"
    todo "rm -rf pcrecomp/.venv"
  fi
  if [ ! -x "$VPY" ]; then "$PY" -m venv "$VENV" || fail "could not make pcrecomp/.venv with $PY"; fi
  "$VPY" -m pip install --disable-pip-version-check --quiet -r "$ROOT/pcrecomp/requirements.txt" ||
    fail "pip could not install pefile and capstone: see above"
  venv_ok || fail "pcrecomp/.venv still has no pefile, or no capstone 5"
  ok "pefile and capstone, in pcrecomp/.venv"
fi

# ---------------------------------------------------------------- the C
# What the C is made with, besides the exe: these tools and the toolkit's.
lifter_sum() {
  {
    cat "$CODE/run_lift.py" "$CODE/extra-entries.json" "$CODE"/tools/{games,rebase,catalog}.py
    find "$ROOT/pcrecomp/tools" -name '*.py' ! -path '*/macport/*' ! -path '*/__pycache__/*' |
      LC_ALL=C sort | while IFS= read -r f; do cat "$f"; done
  } | shasum -a 256 | awk '{print $1}'
}
# Recompile $1 (bel, btcod or server), whose exe is $2 with sha256 $3 and whose C
# goes to gen/$4, unless its C is up to date; $5 says how long it takes. The
# record is this script's own (lift-mac.stamp): build.ps1 keeps lift.stamp, and a
# Mac and a PC can work in one shared folder.
recompile() {
  local dir=$CODE/$1 stamp=$CODE/$1/work/lift-mac.stamp want t0=$SECONDS
  want="$3 $(lifter_sum)"
  if [ "$RELIFT" = 0 ] && [ -d "$dir/src/recomp/gen/$4" ] && [ "$(cat "$stamp" 2>/dev/null)" = "$want" ]; then
    ok "the C is up to date with this $2 (--relift makes it again)"
    return 0
  fi
  echo "  $5"
  mkdir -p "$dir/work" && rm -f "$stamp"
  (cd "$CODE" && export COMMANDOS_GAME="$1" && "$VPY" -I tools/rebase.py && "$VPY" -I tools/catalog.py --force && "$VPY" -I run_lift.py) ||
    fail "recompiling failed: see above"
  printf '%s\n' "$want" > "$stamp"
  ok "the C, in commandos-recomp/$1/src/recomp/gen ($((SECONDS - t0)) s)"
}
step "Recompiling $EXENAME to C"
recompile "$G" "$EXENAME" "$SHA" "$GEN" "about two minutes"

# ---------------------------------------------------------------- the build and the app
if [ "$QUICK" = 1 ]; then OPT=OFF T='about a minute'; else OPT=ON T='two to ten minutes'; fi
step "Building ($T the first time)"
if [ -e "$PROJ/build-mac/build.ninja" ]; then
  grep -q "^PCRECOMP_GEN_OPT:BOOL=$OPT\$" "$PROJ/build-mac/CMakeCache.txt" ||
    cmake -DPCRECOMP_GEN_OPT=$OPT "$PROJ/build-mac" >/dev/null || fail "cmake failed in $PROJ/build-mac"
else
  cmake -S "$PROJ" -B "$PROJ/build-mac" -G Ninja -DCMAKE_BUILD_TYPE=RelWithDebInfo -DPCRECOMP_GEN_OPT=$OPT >/dev/null ||
    fail "cmake failed in $PROJ"
fi
"$VPY" -I "$MACPORT" build "$PROJ" || fail "the build failed: see above"

# The app holds a copy of the game, and copying and signing it takes minutes on a
# network folder: it is made again only for another program, exe or game folder.
# The program counts by its content: on a network folder its date can still move by
# a second or two after the linker is done, and an unchanged app was made again.
step "Making the app"
MADE=$PROJ/build-mac/app.stamp
want="$(cat "$PROJ/work/lift-mac.stamp") $(shasum -a 256 < "$PROJ/build-mac/$TARGET") $(shasum -a 256 "$MACPORT" | awk '{print $1}') $(readlink "$GAME") $(cat "$MARK" 2>/dev/null)"
if [ "$RELIFT" = 0 ] && [ -x "$APP/Contents/MacOS/$TARGET" ] && [ "$(cat "$MADE" 2>/dev/null)" = "$want" ]; then
  ok "the app is up to date (delete it to have it made again)"
else
  rm -f "$MADE"
  "$VPY" -I "$MACPORT" app "$PROJ" || fail "making the app failed: see above"
  printf '%s\n' "$want" > "$MADE"
fi

if [ "$SMOKE" = 1 ]; then
  step "A short test run, no window"
  "$VPY" -I "$MACPORT" smoke "$PROJ" || fail "the test run failed: see above"
fi

# ---------------------------------------------------------------- the network server
# Both games come with the same mpserver.exe, so one is made for both, from the
# first game that has it. It goes into a folder of its own that works anywhere.
step "The network server"
SRVEXE=''
for g in bel btcod; do
  if SRVEXE=$(find_in "$CODE/$g/game" mpserver.exe); then break; fi
done
if [ -z "$SRVEXE" ]; then
  note "there is no mpserver.exe in the game's folder, so no server is made (one on a PC works too)"
else
  if [ -L "$SERVER/game" ] || [ ! -e "$SERVER/game" ]; then
    if [ "$(readlink "$SERVER/game")" != "../$g/game" ]; then
      rm -f "$SERVER/game" && ln -s "../$g/game" "$SERVER/game" || fail "cannot link $SERVER/game to ../$g/game"
    fi
  fi
  sha=$(shasum -a 256 "$SRVEXE" | awk '{print $1}')
  [ "$sha" = "$SRV_SHA" ] || note "mpserver.exe is not the version this was tested with (sha256 ${sha:0:16}...)"
  recompile server mpserver.exe "$sha" mpserver "a few seconds"
  "$VPY" -I "$MACPORT" build "$SERVER" || fail "the server's build failed: see above"
  rm -rf "$SRVDIR" 2>/dev/null
  mkdir -p "$SRVDIR/game" && cp "$SERVER/build-mac/mpserver" "$SRVDIR/" && cp "$SRVEXE" "$SRVDIR/game/mpserver.exe" &&
    cp -R "$SERVER/work/rebased" "$SRVDIR/" && cat > "$SRVDIR/Commandos Server.command" <<'EOF' ||
#!/bin/bash
# The Commandos network server: a double-click opens it in Terminal. Players of
# either game, on Macs and on Windows PCs, connect to this Mac's address.
cd "$(dirname "$0")" || exit 1
LOG="$HOME/Library/Logs/Commandos Server.log"
SIZE=''
while [ -z "$SIZE" ]; do
  cat <<'ASK'
Commandos network server. The size of the missions, for every player:

  1  640x480    the original
  2  1280x720   wide
  3  1920x1080  wide, experimental

ASK
  printf 'Number, or Enter for 1: '
  read -r n || exit 1
  case $n in ''|1) SIZE=640x480 ;; 2) SIZE=1280x720 ;; 3) SIZE=1920x1080 ;; *) echo ;; esac
done
echo
echo "On ports 4321, 4322 and 4323. Ctrl-C or closing this window ends it."
./mpserver --game game --rebased rebased --size "$SIZE" 2>"$LOG"
code=$?
if [ $code = 255 ]; then
  echo "It could not start: something on this Mac uses port 4321, 4322 or 4323. Is a server running already?"
elif [ $code != 0 ]; then
  echo "It ended with code $code. Its log: $LOG"
fi
EOF
    fail "cannot make $SRVDIR: is the server running? Close it and try again"
  chmod +x "$SRVDIR/Commandos Server.command"
  ok "$SRVDIR"
  if [ "$SMOKE" = 1 ]; then
    (cd "$SRVDIR" && exec ./mpserver --game game --rebased rebased --size 1280x720 >/dev/null 2>&1) &
    pid=$! up=0
    for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
      sleep 0.5
      if [ "$(lsof -nP -a -p $pid -iTCP -sTCP:LISTEN 2>/dev/null | grep -c ':432[123] ')" = 3 ]; then up=1; break; fi
    done
    says=$(nc -w 2 127.0.0.1 4323 </dev/null)
    kill $pid 2>/dev/null; wait $pid 2>/dev/null
    [ $up = 1 ] || fail "the server did not open ports 4321, 4322 and 4323 (is another one running?)"
    [ "$says" = "COMMANDOS 1280x720" ] || fail "the server does not say the size of the missions: $says"
    ok "it starts, listens on ports 4321 and 4322, and says the missions' size on 4323"
  fi
fi

step "Done"
cat <<EOF
  The app:  $REL/build-mac/Commandos - $NAME.app
  Play:     open "$APP"
            or drag it to Applications first: the game is inside it.
            It uses Homebrew's SDL2 and ffmpeg, so keep those installed.
  Settings: Cmd+comma, or Picture in the top bar: wide picture, scaling, color, full screen
  Keys:     F11 full screen, F12 scaling, F9 color, Ctrl+Cmd lets go of the mouse
  Saves:    $DATA
EOF
if [ -n "$SRVEXE" ]; then
  cat <<EOF
  Network:  ${SRVDIR#"$ROOT/"}
            has the server: double-click Commandos Server.command, choose the size of the
            missions, and players connect to this Mac's address. A game asks once for the
            local network: Allow.
EOF
fi
