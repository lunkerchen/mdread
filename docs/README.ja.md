# MDRead

[繁體中文](../README.md) · [English](../README.en.md) · [简体中文](README.zh-Hans.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Español](README.es.md) · [Français](README.fr.md) · [Deutsch](README.de.md) · [Português (Brasil)](README.pt-BR.md) · [Italiano](README.it.md) · [Русский](README.ru.md) · [Türkçe](README.tr.md) · [Nederlands](README.nl.md) · [Bahasa Indonesia](README.id.md) · [Tiếng Việt](README.vi.md) · [العربية](README.ar.md)

macOS 用の読み取り専用 Markdown ビューア。見出し、表、Mermaid 図、コードのハイライト、KaTeX 数式をすべてローカルで表示します。

## 機能

- GitHub 風 Markdown：表、タスクリスト、脚注
- Mermaid 図を全画面でパン・ズーム
- コードのハイライト（190 以上の言語）、ホバーでコピー
- KaTeX 数式（インラインとディスプレイ）
- スクロール連動のアウトラインサイドバー、文字数と読了時間の表示
- ファイルの変更を自動で再読み込み
- 1 ページ連続の PDF に書き出し
- ライト／ダークテーマ、フォント・サイズ・行の高さ・行の長さを調整可能
- クイックルック：Finder でスペースキーを押してプレビュー
- 16 の表示言語を即時に切り替え
- 完全オフライン。ネットワーク通信は一切なし

## スクリーンショット

![MDRead light](../assets/screens/reader-light.png)

![MDRead dark](../assets/screens/reader-dark.png)

![KaTeX](../assets/screens/math-light.png)

![Settings](../assets/screens/settings-general.png)

![Settings](../assets/screens/settings-reading.png)

![Quick Look](../assets/screens/quicklook-math.png)

![日本語](../assets/screens/lang-ja.png)

![العربية](../assets/screens/lang-ar.png)

## ビルド

```bash
brew install xcodegen
./scripts/smoke.sh
```

macOS 14 以降と Xcode 16 以降が必要です。

## ライセンス

MIT ライセンスで公開しています。同梱の Mermaid、KaTeX、highlight.js はそれぞれ独自のライセンスに従います。 [LICENSE](../LICENSE) · [THIRD_PARTY_NOTICES](../Resources/vendor/THIRD_PARTY_NOTICES.md)

## 詳細ドキュメント

[繁體中文](../README.md) · [English](../README.en.md)
