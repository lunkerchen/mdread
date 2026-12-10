# MDRead

[繁體中文](README.md) · [English](README.en.md) · [简体中文](docs/README.zh-Hans.md) · [日本語](docs/README.ja.md) · [한국어](docs/README.ko.md) · [Español](docs/README.es.md) · [Français](docs/README.fr.md) · [Deutsch](docs/README.de.md) · [Português (Brasil)](docs/README.pt-BR.md) · [Italiano](docs/README.it.md) · [Русский](docs/README.ru.md) · [Türkçe](docs/README.tr.md) · [Nederlands](docs/README.nl.md) · [Bahasa Indonesia](docs/README.id.md) · [Tiếng Việt](docs/README.vi.md) · [العربية](docs/README.ar.md)

macOS 上的唯讀 Markdown 閱讀器。把檔案拖進視窗、從終端機開啟，或由 AI agent 交給它，標題、表格、Mermaid 圖表、程式碼高亮與 KaTeX 數學公式都會在本機渲染，全程不連網。

原生 AppKit/SwiftUI 外殼，加上一個 `WKWebView`。渲染流程刻意保持單純：cmark-gfm 解析，一個小型 visitor 輸出 HTML，再由嚴格 CSP 的頁面繪製。

## 螢幕截圖

![MDRead light](assets/screens/reader-light.png)

![MDRead dark](assets/screens/reader-dark.png)

![KaTeX](assets/screens/math-light.png)

![Settings](assets/screens/settings-general.png)

![Settings](assets/screens/settings-reading.png)

![Quick Look](assets/screens/quicklook-math.png)

![繁體中文](assets/screens/lang-zh-Hant.png)

![日本語](assets/screens/lang-ja.png)

![العربية](assets/screens/lang-ar.png)

## 為什麼做這個

讀一份 `.md` 檔不該得先打開編輯器。MDRead 負責寫作流程中「讀」的那一半：編輯器還是編輯器，閱讀交給它，有合適的行寬、清楚的字級層次，圖表放大也不糊。

## 功能

| 功能 | 實作 |
| --- | --- |
| GFM 解析 | `swift-markdown`（cmark-gfm）搭配自寫的 HTML visitor |
| 圖表 | Mermaid 12，支援 18 種圖，可全螢幕平移縮放 |
| 程式碼 | highlight.js 11，190 多種語言，滑過顯示複製按鈕 |
| 數學公式 | KaTeX 0.19，支援 `$…$` 與 `$$…$$` |
| 表格 | 寬表格可全螢幕展開 |
| 大綱 | 側邊欄目錄，隨捲動同步，並顯示字數與閱讀時間 |
| 即時重載 | FSEvents 監聽、合併連續事件，原子存檔後仍能持續監看 |
| PDF | 單一連續長頁，沿用目前主題，無浮水印 |
| 主題 | 淺色／深色，預設跟隨系統 |
| URL scheme | `mdread://open?path=/絕對路徑/file.md` |
| 介面語言 | 16 種語言可在設定中即時切換（含阿拉伯文右到左排版），翻譯存於 `Resources/i18n/strings.json` |

所有資源都打包在 app 內。頁面在 `default-src 'none'` 下執行，資源透過私有的 `mdread-res://` scheme 載入，文件內容無法對外發出請求。

## 建置

```bash
brew install xcodegen      # 只需一次
./scripts/smoke.sh         # 產生專案、建置、渲染 PNG 與 PDF 並驗證
```

或手動：

```bash
xcodegen generate
xcodebuild -project MDRead.xcodeproj -scheme MDRead -configuration Debug \
           -derivedDataPath ./build build
open ./build/Build/Products/Debug/MDRead.app
```

需求：macOS 14 以上、Xcode 16 以上。

### 簽署

預設是 ad-hoc 簽署（`Config/Signing.xcconfig`），不需要 Apple 帳號，主 app 可以直接建置與使用。Quick Look 擴充只有在用真正的開發憑證簽署時才會被 macOS 採用，要啟用空白鍵預覽，請複製 `Config/Local.xcconfig.example` 為 `Config/Local.xcconfig`（已加入 .gitignore），填入自己的 `DEVELOPMENT_TEAM` 後重新建置。

## 使用

```bash
# 開啟文件
open -a MDRead.app --args --open /path/to/file.md

# 無頭渲染成 PNG（smoke 測試使用）
MDRead --open file.md --snapshot /tmp/page.png --snapshot-window --snapshot-delay 3

# 無頭匯出 PDF
MDRead --open file.md --export-pdf /tmp/doc.pdf

# 輸出渲染後的 HTML 內文
MDRead --open file.md --dump-html /tmp/render.html
```

注意：不要直接把檔案路徑當參數傳給 app，AppKit 會把它當成開啟文件的請求，而 app 沒有 `NSDocument`，可能直接退出。請一律用 `--open <路徑>`。

## 快速鍵

| 按鍵 | 動作 |
| --- | --- |
| ⌘O | 開啟 |
| ⌘F | 在文件中尋找 |
| ⌘R | 重新載入 |
| ⌘+ / ⌘− / ⌘0 | 放大／縮小／實際大小 |
| ⇧⌘P | 匯出 PDF |
| ⌥⌘S | 切換大綱 |

## 設為預設閱讀器與空白鍵預覽

1. 把 `MDRead.app` 放進 `/Applications`。
2. 在 Finder 對任一 `.md` 檔按右鍵 → 取得資訊 → 打開方式選 MDRead → 全部更改。
3. 空白鍵預覽由 `MDReadQL.appex` 提供，必須用開發憑證簽署（ad-hoc 簽名不會被系統採用），設定方式見上方「簽署」。
4. 若 Obsidian、WPS 等也註冊了 Markdown 的預覽擴充，可能會搶走預覽，用下列指令停用：

```bash
pluginkit -e ignore -i md.obsidian.quicklook
pluginkit -e ignore -i com.kingsoft.wpsoffice.mac.WPSQuickLook
# 要恢復時把 ignore 改成 use
```

預覽的限制：沒有 Mermaid 圖與程式碼語法上色（需要 JavaScript，預覽環境跑不了）。數學公式則在 Swift 端用 JavaScriptCore 預先轉成 MathML，所以預覽裡看得到；字形由系統提供，與主 app 略有差異。表格、深淺色、行內程式碼、區塊引用都有樣式。

## 專案結構

```
Sources/MDRead/            主 app
  MDReadApp.swift          入口、選單指令、URL／檔案收件
  ContentView.swift        視窗版面、拖放、尋找、匯出
  EmptyStateView.swift     尚未開啟文件時的畫面，兼作拖放目標
  ReaderToolbar.swift      視窗內工具列（非 NSToolbar）
  SidebarView.swift        大綱與捲動同步
  MarkdownWebView.swift    WKWebView 包裝與 JS 橋接
  DocumentModel.swift      載入、渲染、監看、重載
  PDFExporter.swift        離屏渲染 → 單頁 PDF
  AppSettings.swift        主題、縮放、側邊欄的持久化
  SettingsView.swift       設定視窗
  SettingsSnapshot.swift   無頭擷取設定頁（文件截圖用）
  L10n.swift               介面語言與翻譯載入
  LaunchOptions.swift      命令列參數解析
  PendingFile.swift        啟動時的檔案暫存
  Info.plist
Sources/MDReadQL/          Quick Look 預覽擴充
  PreviewProvider.swift    預覽入口
  InlineStyler.swift       把主題寫進每個標籤的 style 屬性
  MDReadQL.entitlements
  Info.plist
Sources/Shared/            app 與擴充共用
  MarkdownRenderer.swift   Markup visitor → HTML
  MathRenderer.swift       以 JavaScriptCore 預先渲染 KaTeX 為 MathML
  HTMLTemplate.swift       文件外殼、CSP nonce、資源標籤
  AssetSchemeHandler.swift mdread-res:// 路由（頁面、vendor、本機圖片）
  MarkdownFile.swift       讀檔並判斷文字編碼
  WebAssets.swift          定位打包進去的網頁資源
  Log.swift                stderr 記錄
Resources/
  i18n/strings.json        16 種語言的介面翻譯
  web/reader.css           閱讀樣式，淺深色兩組色票
  web/reader.js            複製、浮層、scrollspy、Mermaid、KaTeX
  vendor/                  mermaid、highlight.js、katex（含字型）與 THIRD_PARTY_NOTICES.md
Config/                    簽署設定（Signing.xcconfig、Local.xcconfig.example）
samples/                   測試用 Markdown
tests/                     閱讀器測試（xcodebuild test）與惡意樣本
scripts/smoke.sh           端對端冒煙測試
scripts/screenshots.sh     重新產生 assets/screens 的截圖
scripts/check-i18n.py      驗證 16 種語言的翻譯是否完整
scripts/gen-readmes.py     產生 docs/ 下各語言的 README
scripts/gen-icon.py        產生 app 圖示到 Assets.xcassets
```

## 與 MacMD Viewer 的差異

- 支援數學公式（KaTeX），MacMD 沒有。
- PDF 預設是單一連續長頁。
- 開放原始碼，渲染流程從頭到尾看得到。

## 踩過的坑

- **同一個 bundle identifier 在磁碟上只能有一份。** build 目錄與 `/Applications` 各放一份時，LaunchServices 會視為互相競爭的註冊，Quick Look 擴充會隨機地不被選用。`scripts/smoke.sh` 會檢查只有一份。
- Quick Look 的預覽環境**不執行 JavaScript**。任何依賴腳本的東西（KaTeX、Mermaid、highlight.js）都得在交出頁面前處理好，見 `Sources/Shared/MathRenderer.swift`。
- **`QLIsDataBasedPreview = true` 時，Finder 只渲染 `providePreview` 回傳的 HTML，不會使用擴充自己的 WebView。** 這份回傳內容必須自給自足：不能有樣式表連結，也不能有腳本。`InlineStyler` 因此把主題寫進每個標籤的 `style` 屬性。去調 WebView 那條路（CSS 探針、拉長等待）完全不會有效果。
- Quick Look 的建置必須設 `ENABLE_DEBUG_DYLIB: NO`（已在 `project.yml` 設定），並用開發憑證簽署（見「簽署」）。

## 多語系

支援：English、繁體中文、简体中文、日本語、한국어、Español、Français、Deutsch、Português (Brasil)、Italiano、Русский、Türkçe、Nederlands、Bahasa Indonesia、Tiếng Việt、العربية，另有「跟隨系統」。

- 設定（⌘,）→ 一般 → 語言，切換後立即生效。
- 新增或修改翻譯：編輯 `Resources/i18n/strings.json`，再執行 `python3 scripts/check-i18n.py` 檢查每種語言是否齊全、佔位符是否一致。
- 系統自己的選單（編輯、視窗等）與 app 名稱仍跟隨系統語言；文件內容不會被翻譯。

## 已知限制

- 刻意不提供編輯功能。
- Quick Look 預覽沒有 Mermaid 與程式碼上色。
- 腳註會解析，但只內嵌顯示，沒有回連。
- 重簽或重新註冊擴充後，`pluginkit` 狀態有時會亂掉，登出重登或重開機可讓它穩定。

## 授權

MDRead 以 [MIT 授權](LICENSE) 釋出。內附的 Mermaid、KaTeX、highlight.js 各自的版本與授權條款見 [`Resources/vendor/THIRD_PARTY_NOTICES.md`](Resources/vendor/THIRD_PARTY_NOTICES.md)。
