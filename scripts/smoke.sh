#!/usr/bin/env bash
# Smoke test: build, render a document headlessly, capture a PNG and a PDF,
# then assert the artefacts look sane. No screen-recording permission needed.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

OUT="${TMPDIR:-/tmp}/mdread-smoke"
rm -rf "$OUT"
mkdir -p "$OUT"

echo "== generate project =="
xcodegen generate >/dev/null

echo "== build =="
if ! xcodebuild -project MDRead.xcodeproj -scheme MDRead -configuration Debug \
  -derivedDataPath ./build build >"$OUT/build.log" 2>&1; then
  grep -E "error:|BUILD" "$OUT/build.log" || tail -20 "$OUT/build.log"
  echo "FAIL: build failed (full log: $OUT/build.log)"
  exit 1
fi
grep -E "BUILD" "$OUT/build.log" || true

APP="./build/Build/Products/Debug/MDRead.app"

# Only one bundle with this identifier may exist, or LaunchServices gets
# confused and the Quick Look extension stops being selected. Test against the
# installed copy and keep the build tree clean.
echo "== install =="
if [ -d /Applications/MDRead.app ]; then
  echo "removing existing /Applications/MDRead.app"
  rm -rf /Applications/MDRead.app
fi
echo "copying $APP -> /Applications/MDRead.app"
cp -R "$APP" /Applications/
rm -rf "$APP"  # a second copy in ./build competes for the bundle id
APP="/Applications/MDRead.app"
BIN="$APP/Contents/MacOS/MDRead"

if [ ! -x "$BIN" ]; then
  echo "FAIL: binary missing at $BIN"
  exit 1
fi

echo "== single installed bundle =="
# Spotlight can lag behind deletions, so count only bundles that still exist.
bundles() { mdfind "kMDItemCFBundleIdentifier == 'com.lunker.mdread'" 2>/dev/null | while read -r p; do if [ -d "$p" ]; then echo "$p"; fi; done; }
count=$(bundles | wc -l | tr -d ' ')
echo "bundles with com.lunker.mdread: $count"
if [ "$count" -gt 1 ]; then
  echo "FAIL: more than one bundle shares the identifier; Quick Look will be unreliable"
  bundles | sed 's/^/  /'
  exit 1
fi

echo "== resources in bundle =="
for asset in web/reader.css web/reader.js vendor/mermaid.min.js vendor/highlight.min.js vendor/katex.min.js; do
  found=$(find "$APP/Contents/Resources" -name "$(basename "$asset")" -print -quit)
  if [ -z "$found" ]; then
    echo "FAIL: missing bundled asset $asset"
    exit 1
  fi
done
echo "ok: assets bundled"

echo "== headless render =="
pkill -9 -f "MDRead.app/Contents/MacOS/MDRead" 2>/dev/null || true
sleep 2

"$BIN" --open "$ROOT/samples/welcome.md" \
       --snapshot "$OUT/page.png" --snapshot-window --snapshot-delay 3 \
       >"$OUT/render.log" 2>&1 || true

if [ ! -s "$OUT/page.png" ]; then
  echo "FAIL: no screenshot produced"
  tail -20 "$OUT/render.log"
  exit 1
fi

python3 - "$OUT/page.png" <<'PY'
import sys, struct, zlib, pathlib
path = pathlib.Path(sys.argv[1])
data = path.read_bytes()
if data[:8] != b"\x89PNG\r\n\x1a\n":
    print("FAIL: not a PNG")
    sys.exit(1)
w, h = struct.unpack(">II", data[16:24])
size = path.stat().st_size
if w < 600 or h < 400:
    print(f"FAIL: screenshot too small ({w}x{h})")
    sys.exit(1)
if size < 20_000:
    print(f"FAIL: screenshot suspiciously small ({size} bytes) — probably blank")
    sys.exit(1)
print(f"ok: screenshot {w}x{h}, {size // 1024} KB")
PY

echo "== pdf export =="
pkill -9 -f "MDRead.app/Contents/MacOS/MDRead" 2>/dev/null || true
sleep 2

"$BIN" --open "$ROOT/samples/welcome.md" --export-pdf "$OUT/doc.pdf" \
       >"$OUT/pdf.log" 2>&1 || true

if [ ! -s "$OUT/doc.pdf" ]; then
  echo "FAIL: no PDF produced"
  tail -20 "$OUT/pdf.log"
  exit 1
fi

swift - "$OUT/doc.pdf" <<'SWIFT'
import Foundation
import PDFKit
let path = CommandLine.arguments[1]
guard let doc = PDFDocument(url: URL(fileURLWithPath: path)) else {
    print("FAIL: PDF unreadable"); exit(1)
}
guard doc.pageCount >= 1 else { print("FAIL: empty PDF"); exit(1) }
let text = doc.page(at: 0)?.string ?? ""
guard text.count > 400 else {
    print("FAIL: PDF text too short (\(text.count) chars)"); exit(1)
}
let box = doc.page(at: 0)!.bounds(for: .mediaBox)
print("ok: PDF \(doc.pageCount) page(s), \(Int(box.width))x\(Int(box.height)), \(text.count) chars")
SWIFT

echo
echo "PASS — artefacts in $OUT"
