#!/usr/bin/env bash
# Opens tests/security/hostile.md headlessly and asserts the page neither
# navigated away nor ran the hostile script. Exit 0 = hardened.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

OUT="$(mktemp -d "${TMPDIR:-/tmp}/mdread-sec.XXXXXX")"
trap 'rm -rf "$OUT"' EXIT

xcodegen generate >/dev/null
xcodebuild -project MDRead.xcodeproj -scheme MDRead -configuration Debug \
  -derivedDataPath ./build build >"$OUT/build.log" 2>&1 \
  || { tail -20 "$OUT/build.log"; echo "FAIL: build"; exit 1; }

BIN="./build/Build/Products/Debug/MDRead.app/Contents/MacOS/MDRead"

# Hostile script: if it ever runs, it stamps the page title and the root element.
JS="$OUT/evil.js"
echo "document.body.insertAdjacentHTML('afterbegin','<p>PWNED</p>');" >"$JS"
B64="$(printf '%s' "$JS" | base64 | tr '+/' '-_' | tr -d '=\n')"
sed "s|__HOSTILE_JS_B64__|$B64|g" tests/security/hostile.md >"$OUT/hostile.md"

pkill -9 -f "build/Build/Products/Debug/MDRead.app/Contents/MacOS/MDRead" 2>/dev/null || true
"$BIN" --open "$OUT/hostile.md" --snapshot "$OUT/page.png" --snapshot-window --snapshot-delay 3 \
  >"$OUT/run.log" 2>&1 || true

fail=0
check() { # description, grep-pattern, expect(present|absent)
  if grep -q -- "$2" "$OUT/run.log"; then found=present; else found=absent; fi
  if [ "$found" = "$3" ]; then echo "ok: $1"; else echo "FAIL: $1"; fail=1; fi
}

check "page finished loading" "didFinish" present
check "snapshot taken" "snapshot written" present
check "page content rendered (h1 present)" '"h1":1' present
# The hostile script prepends PWNED to <body>; the dom dump logs the body start.
check "hostile script did not run" "PWNED" absent
check "hostile meta refresh was cancelled" "navigation cancelled: https://example.invalid" present
# A navigation away from the page would produce a second didFinish.
count=$(grep -c "didFinish" "$OUT/run.log" || true)
if [ "$count" = "1" ]; then echo "ok: exactly one page load"; else echo "FAIL: $count page loads (navigated away?)"; fail=1; fi

if [ "$fail" -ne 0 ]; then echo "---- run.log ----"; tail -30 "$OUT/run.log"; echo "SECURITY CHECK FAILED"; exit 1; fi
echo "SECURITY CHECK PASSED"
