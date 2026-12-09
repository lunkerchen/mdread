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
if defaults read $D >/dev/null 2>&1 && defaults export $D "$PREFS_BAK"; then HAD_PREFS=1; else HAD_PREFS=0; fi
restore_prefs() {
  pkill -9 -f "MDRead.app/Contents/MacOS/MDRead" 2>/dev/null
  defaults delete $D 2>/dev/null
  [ "$HAD_PREFS" = 1 ] && defaults import $D "$PREFS_BAK"
  rm -f "$PREFS_BAK"
}
trap restore_prefs EXIT

# Open samples from a neutral path so the status bar does not show the owner's home directory.
DEMO=/tmp/mdread-demo
rm -rf "$DEMO"; mkdir -p "$DEMO"; cp -R "$ROOT"/samples/. "$DEMO"/

shot() { # name theme lang file [extra args]
  local name=$1 theme=$2 lang=$3 file=$4; shift 4
  defaults write $D mdread.theme -string "$theme"; defaults write $D mdread.language -string "$lang"
  for try in 1 2 3 4 5 6 7 8; do
    pkill -9 -f "MDRead.app/Contents/MacOS/MDRead" 2>/dev/null; sleep 2
    rm -f "$OUT/$name.png"
    timeout 30 "$BIN" --open "$DEMO/$file" --snapshot "$OUT/$name.png" --snapshot-window --snapshot-delay 5 "$@" >/dev/null 2>&1
    # A blank web pane still weighs ~110-125 KB at 2x; a rendered page is ~240 KB.
    [ "$(stat -f%z "$OUT/$name.png" 2>/dev/null || echo 0)" -gt 170000 ] && { echo "ok $name"; return; }
  done
  echo "FAILED $name"
}
settings() { # name theme lang tab
  defaults write $D mdread.theme -string "$2"; defaults write $D mdread.language -string "$3"
  pkill -9 -f "MDRead.app/Contents/MacOS/MDRead" 2>/dev/null; sleep 2
  timeout 30 "$BIN" --open "$DEMO/welcome.md" --snapshot-settings "$OUT/$1.png" "$4" >/dev/null 2>&1
  # Drop the tab strip: cacheDisplay draws the selected tab as an empty pill.
  [ -s "$OUT/$1.png" ] && python3 -c "from PIL import Image;import sys;i=Image.open(sys.argv[1]);i.crop((0,52,i.width,i.height)).save(sys.argv[1])" "$OUT/$1.png" && echo "ok $1" || echo "FAILED $1"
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
