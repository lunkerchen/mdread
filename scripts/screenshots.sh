#!/usr/bin/env bash
# Regenerates assets/screens/*.png from the installed app. Window captures of a
# WKWebView are occasionally blank, so each shot retries until it has content.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BIN=/Applications/MDRead.app/Contents/MacOS/MDRead
OUT="$ROOT/assets/screens"; mkdir -p "$OUT"
D=com.lunker.mdread

command -v timeout >/dev/null || { echo "missing 'timeout': brew install coreutils" >&2; exit 1; }
python3 -c 'import PIL' 2>/dev/null || { echo "missing Pillow: pip install pillow" >&2; exit 1; }

# Shots change the app's settings; save the user's own and put them back at exit.
PREFS_BAK="$(mktemp "${TMPDIR:-/tmp}/mdread-prefs.XXXXXX")"
# `defaults export` of a missing domain still writes an empty plist, so test existence first.
# If the domain exists but cannot be backed up, stop before touching anything.
if defaults read $D >/dev/null 2>&1; then
  if ! defaults export $D "$PREFS_BAK" || ! plutil -lint -s "$PREFS_BAK"; then
    echo "FAIL: cannot back up existing $D settings; nothing was changed" >&2
    rm -f "$PREFS_BAK"; exit 1
  fi
  HAD_PREFS=1
else
  HAD_PREFS=0
fi

DEMO=""
FAILURES=0
cleanup() {
  local status=$?
  pkill -9 -f "MDRead.app/Contents/MacOS/MDRead" 2>/dev/null
  [ -n "$DEMO" ] && rm -rf "$DEMO"
  if [ "$HAD_PREFS" = 1 ]; then
    # import merges, so clear the shot settings first; the backup was linted above
    # and is kept unless the import succeeds.
    defaults delete $D 2>/dev/null
    if defaults import $D "$PREFS_BAK"; then rm -f "$PREFS_BAK"
    else echo "FAIL: could not restore settings; restore with: defaults import $D $PREFS_BAK" >&2; status=1; fi
  else
    defaults delete $D 2>/dev/null
    rm -f "$PREFS_BAK"
  fi
  exit $status
}
trap cleanup EXIT
trap 'exit 130' INT TERM HUP

# Open samples from a fresh private dir so the status bar does not show the
# owner's home directory, and no fixed path is ever deleted.
DEMO="$(mktemp -d /tmp/mdread-demo.XXXXXX)"
cp -R "$ROOT"/samples/. "$DEMO"/
TMPSHOT="$DEMO/shot.png"

# Each shot goes to a temp file and replaces the committed PNG only on success.
shot() { # name theme lang file [extra args]
  local name=$1 theme=$2 lang=$3 file=$4; shift 4
  defaults write $D mdread.theme -string "$theme"; defaults write $D mdread.language -string "$lang"
  for try in 1 2 3 4 5 6 7 8; do
    pkill -9 -f "MDRead.app/Contents/MacOS/MDRead" 2>/dev/null; sleep 2
    rm -f "$TMPSHOT"
    timeout 30 "$BIN" --open "$DEMO/$file" --snapshot "$TMPSHOT" --snapshot-window --snapshot-delay 5 "$@" >/dev/null 2>&1
    # A blank web pane still weighs ~110-125 KB at 2x; a rendered page is ~240 KB.
    if [ "$(stat -f%z "$TMPSHOT" 2>/dev/null || echo 0)" -gt 170000 ]; then
      mv "$TMPSHOT" "$OUT/$name.png"; echo "ok $name"; return 0
    fi
  done
  echo "FAILED $name (kept the existing PNG)"; FAILURES=$((FAILURES + 1))
}
settings() { # name theme lang tab
  defaults write $D mdread.theme -string "$2"; defaults write $D mdread.language -string "$3"
  pkill -9 -f "MDRead.app/Contents/MacOS/MDRead" 2>/dev/null; sleep 2
  rm -f "$TMPSHOT"
  timeout 30 "$BIN" --open "$DEMO/welcome.md" --snapshot-settings "$TMPSHOT" "$4" >/dev/null 2>&1
  # Drop the tab strip: cacheDisplay draws the selected tab as an empty pill.
  if [ -s "$TMPSHOT" ] && python3 -c "from PIL import Image;import sys;i=Image.open(sys.argv[1]);i.crop((0,52,i.width,i.height)).save(sys.argv[1])" "$TMPSHOT"; then
    mv "$TMPSHOT" "$OUT/$1.png"; echo "ok $1"
  else
    echo "FAILED $1 (kept the existing PNG)"; FAILURES=$((FAILURES + 1))
  fi
}

shot reader-light light en welcome.md
shot reader-dark dark en welcome.md
shot math-light light en math-test.md
shot lang-zh-Hant light zh-Hant welcome.md
shot lang-ja dark ja welcome.md
shot lang-ar dark ar welcome.md
settings settings-general light en 0
settings settings-reading light en 1
settings settings-language-zh dark zh-Hant 0

[ "$FAILURES" -eq 0 ]
