# MDRead

[繁體中文](README.md) · [English](README.en.md) · [简体中文](docs/README.zh-Hans.md) · [日本語](docs/README.ja.md) · [한국어](docs/README.ko.md) · [Español](docs/README.es.md) · [Français](docs/README.fr.md) · [Deutsch](docs/README.de.md) · [Português (Brasil)](docs/README.pt-BR.md) · [Italiano](docs/README.it.md) · [Русский](docs/README.ru.md) · [Türkçe](docs/README.tr.md) · [Nederlands](docs/README.nl.md) · [Bahasa Indonesia](docs/README.id.md) · [Tiếng Việt](docs/README.vi.md) · [العربية](docs/README.ar.md)

A read-only Markdown surface for macOS. Drop a file, open it from the shell, or
hand it over from an agent — headings, tables, Mermaid diagrams, highlighted
code and KaTeX math all render locally, with no network access.

Built as a native AppKit/SwiftUI shell around one `WKWebView`. The rendering
pipeline is deliberately boring: cmark-gfm parses, a small visitor emits HTML,
and a strict-CSP page paints it.

## Screenshots

![MDRead light](assets/screens/reader-light.png)

![MDRead dark](assets/screens/reader-dark.png)

![KaTeX](assets/screens/math-light.png)

![Settings](assets/screens/settings-general.png)

![Settings](assets/screens/settings-reading.png)

![Quick Look](assets/screens/quicklook-math.png)

![繁體中文](assets/screens/lang-zh-Hant.png)

![日本語](assets/screens/lang-ja.png)

![العربية](assets/screens/lang-ar.png)

## Why

Reading a `.md` file should not mean opening an editor. MDRead is the read side
of a writing workflow: the editor stays the editor, and this handles the reading
— measured line length, real typographic hierarchy, diagrams that stay sharp.

## What it does

| Capability | Implementation |
| --- | --- |
| GFM parsing | `swift-markdown` (cmark-gfm) with a hand-written HTML visitor |
| Diagrams | Mermaid 12, 18 diagram types, full-screen pan/zoom |
| Code | highlight.js 11, 190+ languages, hover-to-copy |
| Math | KaTeX 0.19, `$…$` and `$$…$$` |
| Tables | Full-screen expand for wide ones |
| Outline | Sidebar TOC with scroll-sync and word/reading-time counts |
| Live reload | FSEvents watcher, coalesced, survives atomic saves |
| PDF | Single continuous page, keeps the active theme, no watermark |
| Themes | Light / dark token sets, follows the system by default |
| URL scheme | `mdread://open?path=/absolute/file.md` |

Everything ships in the bundle. The page runs under
`default-src 'none'` and loads assets from a private `mdread-res://` scheme, so
a document cannot phone home.

## Build

```bash
brew install xcodegen      # once
./scripts/smoke.sh         # generate, build, render a PNG and a PDF, assert both
```

Or by hand:

```bash
xcodegen generate
xcodebuild -project MDRead.xcodeproj -scheme MDRead -configuration Debug \
           -derivedDataPath ./build build
open ./build/Build/Products/Debug/MDRead.app
```

Requires macOS 14+ and Xcode 16+.

### Signing

The default is ad-hoc signing (`Config/Signing.xcconfig`): no Apple account needed, and the main app builds and runs. macOS only adopts the Quick Look extension when it is signed with a real Apple development identity (a free personal team works; ad-hoc and unsigned builds are ignored). To enable Space-to-preview, copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig` (gitignored), set your own `DEVELOPMENT_TEAM`, and rebuild.

## Run

```bash
# open a document
open -a MDRead.app --args --open /path/to/file.md

# headless render (used by the smoke test)
MDRead --open file.md --snapshot /tmp/page.png --snapshot-window --snapshot-delay 3

# headless PDF
MDRead --open file.md --export-pdf /tmp/doc.pdf

# dump the rendered HTML body
MDRead --open file.md --dump-html /tmp/render.html
```

## Shortcuts

| Keys | Action |
| --- | --- |
| ⌘O | Open |
| ⌘F | Find in document |
| ⌘R | Reload |
| ⌘+ / ⌘− / ⌘0 | Zoom in / out / actual size |
| ⇧⌘P | Export as PDF |
| ⌥⌘S | Toggle outline |

## Layout

```
Sources/MDRead/            Main app
  MDReadApp.swift          App entry, menu commands, URL/file intake
  ContentView.swift        Window layout, drop target, find, export
  EmptyStateView.swift     Shown before a document is open; also the drop target
  ReaderToolbar.swift      In-window chrome (not an NSToolbar)
  SidebarView.swift        Outline with scroll-sync
  MarkdownWebView.swift    WKWebView wrapper + JS bridge
  DocumentModel.swift      Load, render, watch, reload
  PDFExporter.swift        Off-screen render → single-page PDF
  AppSettings.swift        Theme, zoom, sidebar persistence
  SettingsView.swift       Settings window
  SettingsSnapshot.swift   Headless capture of the Settings tabs (docs screenshots)
  L10n.swift               Interface language + translation loading
  LaunchOptions.swift      Command-line option parsing
  PendingFile.swift        Launch-time file hand-off slot
  Info.plist
Sources/MDReadQL/          Quick Look preview extension
  PreviewProvider.swift    Preview entry point
  InlineStyler.swift       Writes the theme into each tag's style attribute
  MDReadQL.entitlements
  Info.plist
Sources/Shared/            Shared by app and extension
  MarkdownRenderer.swift   Markup visitor → HTML body
  MathRenderer.swift       Pre-renders KaTeX to MathML via JavaScriptCore
  HTMLTemplate.swift       Document shell, CSP nonce, asset tags
  AssetSchemeHandler.swift mdread-res:// page / vendor / local-image routes
  MarkdownFile.swift       Reads a file, detecting its text encoding
  WebAssets.swift          Locates the bundled web assets
  Log.swift                stderr logger
Resources/
  i18n/strings.json        Interface translations (16 languages)
  web/reader.css           Reading surface, light + dark token sets
  web/reader.js            Copy, overlays, scrollspy, Mermaid, KaTeX
  vendor/                  mermaid, highlight.js, katex (+ fonts), THIRD_PARTY_NOTICES.md
Config/                    Signing settings (Signing.xcconfig, Local.xcconfig.example)
samples/                   Test Markdown
tests/                     Reader tests (xcodebuild test) and the hostile sample
scripts/smoke.sh           End-to-end smoke test
scripts/screenshots.sh     Regenerates assets/screens
scripts/check-i18n.py      Verifies translations are complete
scripts/gen-readmes.py     Generates the per-language READMEs in docs/
scripts/gen-icon.py        Generates the app icon into Assets.xcassets
```

## Differences from MacMD Viewer

- Math renders (KaTeX). MacMD does not.
- PDF export is one continuous page by design.
- Open source; the render pipeline is readable end to end.

## Pitfalls

- **Never keep two builds of the same bundle identifier on disk.** LaunchServices
  treats them as competing registrations and the Quick Look extension stops being
  selected at random. `scripts/smoke.sh` asserts there is exactly one.
- Quick Look runs the preview in a sandboxed `WKWebView` **with JavaScript
  disabled**. Anything script-driven (KaTeX, Mermaid, highlight.js) has to be
  resolved before the page is handed over — see `Sources/Shared/MathRenderer.swift`.

- **`QLIsDataBasedPreview = true` means Finder renders `providePreview`'s HTML
  reply and never uses the extension's web view.** That reply must be fully
  self-contained: no stylesheet links, no scripts. `InlineStyler` writes the
  theme into each tag's `style` attribute for this reason. Debugging the web
  view path (CSS probes, longer waits) changes nothing.
- Quick Look builds must set `ENABLE_DEBUG_DYLIB: NO` (already set in `project.yml`)
  and be signed with a real development identity (see Signing). Other markdown
  Quick Look extensions (Obsidian, WPS) may need `pluginkit -e ignore -i <id>`
  to stop them winning.

## Languages

16 interface languages plus Match System, switchable live in Settings (⌘,) → General → Language. Translations live in `Resources/i18n/strings.json`; run `python3 scripts/check-i18n.py` after editing. System menus keep the system language; document content is never translated.

## Known limits

- No editing, by design.
- Quick Look preview has no Mermaid or code syntax colouring (needs JS). Math is pre-rendered to MathML via JavaScriptCore.
- The Quick Look extension (`MDReadQL.appex`) is only adopted by macOS when the
  build is signed with a real development identity; under ad-hoc signing the
  system falls back to its own plain-text preview. See Signing above.
- Footnotes are parsed but rendered inline without back-references.

## License

MDRead is released under the [MIT License](LICENSE). The bundled Mermaid, KaTeX and highlight.js keep their own licenses; versions and full texts are in [`Resources/vendor/THIRD_PARTY_NOTICES.md`](Resources/vendor/THIRD_PARTY_NOTICES.md).
