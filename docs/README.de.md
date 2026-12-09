# MDRead

[繁體中文](../README.md) · [English](../README.en.md) · [简体中文](README.zh-Hans.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Español](README.es.md) · [Français](README.fr.md) · [Deutsch](README.de.md) · [Português (Brasil)](README.pt-BR.md) · [Italiano](README.it.md) · [Русский](README.ru.md) · [Türkçe](README.tr.md) · [Nederlands](README.nl.md) · [Bahasa Indonesia](README.id.md) · [Tiếng Việt](README.vi.md) · [العربية](README.ar.md)

Schreibgeschützter Markdown-Viewer für macOS: Überschriften, Tabellen, Mermaid-Diagramme, Code-Hervorhebung und KaTeX-Formeln, alles lokal dargestellt.

## Funktionen

- GitHub-Markdown: Tabellen, Aufgabenlisten, Fußnoten
- Mermaid-Diagramme mit Vollbild, Verschieben und Zoomen
- Code-Hervorhebung (190+ Sprachen) mit Kopieren per Mouseover
- KaTeX-Formeln, im Text und abgesetzt
- Gliederungs-Seitenleiste mit Scroll-Sync, Wortanzahl und Lesezeit
- Automatisches Neuladen bei Dateiänderungen
- Export als einseitiges, durchgehendes PDF
- Helles und dunkles Design; Schrift, Größe, Zeilenhöhe und Zeilenlänge einstellbar
- Übersicht: Leertaste im Finder drücken
- 16 Oberflächensprachen, sofort umschaltbar
- Komplett offline: keine Netzwerkanfragen

## Screenshots

![MDRead light](../assets/screens/reader-light.png)

![MDRead dark](../assets/screens/reader-dark.png)

![KaTeX](../assets/screens/math-light.png)

![Settings](../assets/screens/settings-general.png)

![Settings](../assets/screens/settings-reading.png)

![Quick Look](../assets/screens/quicklook-math.png)

![日本語](../assets/screens/lang-ja.png)

![العربية](../assets/screens/lang-ar.png)

## Build

```bash
brew install xcodegen
./scripts/smoke.sh
```

Erfordert macOS 14+ und Xcode 16+.

## Lizenz

Veröffentlicht unter der MIT-Lizenz. Die mitgelieferten Bibliotheken Mermaid, KaTeX und highlight.js behalten ihre eigenen Lizenzen. [LICENSE](../LICENSE) · [THIRD_PARTY_NOTICES](../Resources/vendor/THIRD_PARTY_NOTICES.md)

## Vollständige Dokumentation

[繁體中文](../README.md) · [English](../README.en.md)
