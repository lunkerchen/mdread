#!/usr/bin/env bash
# Regenerates assets/screens/*.png from the installed app. Window captures of a
# WKWebView are occasionally blank, so each shot retries until it has content.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BIN=/Applications/MDRead.app/Contents/MacOS/MDRead
OUT="$ROOT/assets/screens"; mkdir -p "$OUT"

command -v timeout >/dev/null || { echo "missing 'timeout': brew install coreutils" >&2; exit 1; }
python3 -c 'import PIL' 2>/dev/null || { echo "missing Pillow: pip install pillow" >&2; exit 1; }

# Theme and language are passed as launch arguments (NSArgumentDomain), which
# override the saved settings for that run only. The script never writes the
# user's com.lunker.mdread settings, so there is nothing to back up or restore.

DEMO=""
FAILURES=0
cleanup() {
  pkill -9 -f "MDRead.app/Contents/MacOS/MDRead" 2>/dev/null
  if [ -n "$DEMO" ]; then rm -rf "$DEMO"; fi
}
trap cleanup EXIT
trap 'exit 130' INT TERM HUP

# Open samples from a fresh private dir so the status bar does not show the
# owner's home directory, and no fixed path is ever deleted.
DEMO="$(mktemp -d /tmp/mdread-demo.XXXXXX)" || { echo "FAIL: mktemp -d failed" >&2; exit 1; }
cp -R "$ROOT"/samples/. "$DEMO"/ || { echo "FAIL: could not copy samples" >&2; exit 1; }
TMPSHOT="$DEMO/shot.png"

# Each shot goes to a temp file and replaces the committed PNG only on success.
shot() { # name theme lang file [extra args]
  local name=$1 theme=$2 lang=$3 file=$4; shift 4
  for try in 1 2 3 4 5 6 7 8; do
    pkill -9 -f "MDRead.app/Contents/MacOS/MDRead" 2>/dev/null; sleep 2
    rm -f "$TMPSHOT"
    timeout 30 "$BIN" --open "$DEMO/$file" --snapshot "$TMPSHOT" --snapshot-window --snapshot-delay 5 "$@" \
      -mdread.theme "$theme" -mdread.language "$lang" >/dev/null 2>&1
    # A blank web pane still weighs ~110-125 KB at 2x; a rendered page is ~240 KB.
    if [ "$(stat -f%z "$TMPSHOT" 2>/dev/null || echo 0)" -gt 170000 ] && mv "$TMPSHOT" "$OUT/$name.png"; then
      echo "ok $name"; return 0
    fi
  done
  echo "FAILED $name (kept the existing PNG)"; FAILURES=$((FAILURES + 1))
}
settings() { # name theme lang tab
  pkill -9 -f "MDRead.app/Contents/MacOS/MDRead" 2>/dev/null; sleep 2
  rm -f "$TMPSHOT"
  timeout 30 "$BIN" --open "$DEMO/welcome.md" --snapshot-settings "$TMPSHOT" "$4" \
    -mdread.theme "$2" -mdread.language "$3" >/dev/null 2>&1
  # Drop the tab strip: cacheDisplay draws the selected tab as an empty pill.
  if [ -s "$TMPSHOT" ] &&
     python3 -c "from PIL import Image;import sys;i=Image.open(sys.argv[1]);i.crop((0,52,i.width,i.height)).save(sys.argv[1])" "$TMPSHOT" &&
     mv "$TMPSHOT" "$OUT/$1.png"; then
    echo "ok $1"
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
