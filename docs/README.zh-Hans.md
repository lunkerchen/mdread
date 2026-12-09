# MDRead

[繁體中文](../README.md) · [English](../README.en.md) · [简体中文](README.zh-Hans.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Español](README.es.md) · [Français](README.fr.md) · [Deutsch](README.de.md) · [Português (Brasil)](README.pt-BR.md) · [Italiano](README.it.md) · [Русский](README.ru.md) · [Türkçe](README.tr.md) · [Nederlands](README.nl.md) · [Bahasa Indonesia](README.id.md) · [Tiếng Việt](README.vi.md) · [العربية](README.ar.md)

macOS 上的只读 Markdown 阅读器：标题、表格、Mermaid 图表、代码高亮与 KaTeX 数学公式，全部在本地渲染。

## 功能

- GitHub 风格 Markdown：表格、任务列表、脚注
- Mermaid 图表，支持全屏平移与缩放
- 代码高亮（190 多种语言），悬停即可复制
- KaTeX 数学公式，行内与独立公式
- 大纲侧边栏，随滚动同步，显示字数与阅读时间
- 文件更改时自动重新载入
- 导出为单页连续 PDF
- 浅色/深色主题，可调字体、字号、行高与行宽
- 快速查看预览：在 Finder 中按空格键
- 16 种界面语言，即时切换
- 完全离线，不发出任何网络请求

## 截图

![MDRead light](../assets/screens/reader-light.png)

![MDRead dark](../assets/screens/reader-dark.png)

![KaTeX](../assets/screens/math-light.png)

![Settings](../assets/screens/settings-general.png)

![Settings](../assets/screens/settings-reading.png)

![Quick Look](../assets/screens/quicklook-math.png)

![日本語](../assets/screens/lang-ja.png)

![العربية](../assets/screens/lang-ar.png)

## 构建

```bash
brew install xcodegen
./scripts/smoke.sh
```

需要 macOS 14 及以上、Xcode 16 及以上。

## 许可证

以 MIT 许可证发布；内置的 Mermaid、KaTeX 与 highlight.js 保留各自的许可证。 [LICENSE](../LICENSE) · [THIRD_PARTY_NOTICES](../Resources/vendor/THIRD_PARTY_NOTICES.md)

## 完整文档

[繁體中文](../README.md) · [English](../README.en.md)
