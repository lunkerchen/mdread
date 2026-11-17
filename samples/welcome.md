# MDRead

A read-only Markdown surface for macOS. Drop a file, press Space in Finder, or
open it from the command line — headings, tables, diagrams and math all render
locally, with no network access.

> Built for the read side of AI workflows: the agents write Markdown, MDRead
> makes it legible.

## Why it exists

Reading a `.md` file should not mean opening an editor. MDRead renders the
document the way it was meant to be read — measured line length, real
typographic hierarchy, and diagrams that stay sharp at any size.

### What renders

| Element | Support | Notes |
| :--- | :---: | :--- |
| Headings | Yes | Stable anchors, `{#custom-id}` ready |
| Tables | Yes | Full-screen expand for wide ones |
| Mermaid | Yes | 18 diagram types |
| Code fences | Yes | highlight.js, 190+ languages |
| Math | Yes | KaTeX, inline and display |
| Task lists | Yes | GFM checkboxes |
| Footnotes | Yes | — |

## Diagrams

```mermaid
flowchart LR
    A[Markdown file] --> B{cmark-gfm}
    B --> C[HTML body]
    C --> D[WKWebView]
    D --> E[Mermaid]
    D --> F[KaTeX]
    D --> G[highlight.js]
    E --> H[Rendered page]
    F --> H
    G --> H
```

```mermaid
sequenceDiagram
    participant U as Reader
    participant A as MDRead
    participant W as WKWebView
    U->>A: Open document
    A->>A: Render Markdown
    A->>W: Load private-scheme page
    W-->>A: ready
    A-->>U: Outline + word count
    U->>W: Click a heading
    W-->>A: scrollSpy
```

## Math

Inline math sits in the flow: $e^{i\pi} + 1 = 0$, and $\nabla \cdot \mathbf{E} = \frac{\rho}{\varepsilon_0}$.

Display math gets its own line:

$$
\int_{-\infty}^{\infty} e^{-x^2}\,dx = \sqrt{\pi}
$$

## Code

```swift
struct Reader {
    let document: URL
    var zoom: Double = 1.0

    func render() async throws -> String {
        let source = try String(contentsOf: document, encoding: .utf8)
        return MarkdownRenderer.render(markdown: source).html
    }
}
```

```python
def reading_time(words: int, wpm: int = 220) -> int:
    return max(1, -(-words // wpm))
```

## Lists

- Ordered work
- Unordered work
  - Nested items indent by level
  - And keep their own markers

1. First
2. Second
3. Third

### Tasks

- [x] Render GFM
- [x] Watch the file for changes
- [ ] Ship a Quick Look extension
- [ ] Add a print stylesheet

## Quoting

> The best reading experience is the one you forget about.
>
> — every typographer, eventually

## Links

Internal anchors jump in place — see [Diagrams](#diagrams). External links open
in the default browser, never inside the reader.

---

*Last reviewed: 2026-11-17*
