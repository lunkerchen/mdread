# MDRead

[繁體中文](../README.md) · [English](../README.en.md) · [简体中文](README.zh-Hans.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Español](README.es.md) · [Français](README.fr.md) · [Deutsch](README.de.md) · [Português (Brasil)](README.pt-BR.md) · [Italiano](README.it.md) · [Русский](README.ru.md) · [Türkçe](README.tr.md) · [Nederlands](README.nl.md) · [Bahasa Indonesia](README.id.md) · [Tiếng Việt](README.vi.md) · [العربية](README.ar.md)

macOS용 읽기 전용 Markdown 뷰어. 제목, 표, Mermaid 다이어그램, 코드 하이라이트, KaTeX 수식을 모두 로컬에서 렌더링합니다.

## 기능

- GitHub 스타일 Markdown: 표, 작업 목록, 각주
- Mermaid 다이어그램, 전체 화면 이동 및 확대/축소
- 코드 하이라이트(190개 이상 언어), 마우스를 올리면 복사
- KaTeX 수식(인라인 및 디스플레이)
- 스크롤과 동기화되는 개요 사이드바, 단어 수와 읽는 시간 표시
- 파일이 바뀌면 자동으로 다시 불러오기
- 한 페이지로 이어지는 PDF로 내보내기
- 라이트/다크 테마, 글꼴·크기·줄 높이·줄 길이 설정
- 퀵 룩 미리보기: Finder에서 스페이스바 누르기
- 16개 인터페이스 언어, 즉시 전환
- 완전 오프라인, 네트워크 요청 없음

## 스크린샷

![MDRead light](../assets/screens/reader-light.png)

![MDRead dark](../assets/screens/reader-dark.png)

![KaTeX](../assets/screens/math-light.png)

![Settings](../assets/screens/settings-general.png)

![Settings](../assets/screens/settings-reading.png)

![Quick Look](../assets/screens/quicklook-math.png)

![日本語](../assets/screens/lang-ja.png)

![العربية](../assets/screens/lang-ar.png)

## 빌드

```bash
brew install xcodegen
./scripts/smoke.sh
```

macOS 14 이상과 Xcode 16 이상이 필요합니다.

## 라이선스

MIT 라이선스로 배포됩니다. 포함된 Mermaid, KaTeX, highlight.js는 각자의 라이선스를 따릅니다. [LICENSE](../LICENSE) · [THIRD_PARTY_NOTICES](../Resources/vendor/THIRD_PARTY_NOTICES.md)

## 전체 문서

[繁體中文](../README.md) · [English](../README.en.md)
