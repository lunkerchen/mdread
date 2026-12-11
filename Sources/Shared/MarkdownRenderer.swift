import Foundation
import Markdown

/// Converts a Markdown document into the HTML body that the reader renders.
///
/// Deliberately small and explicit: every node kind is mapped by hand so the
/// output stays predictable (stable heading anchors, GFM task lists, Mermaid
/// fences surfaced as `pre.mermaid`, code fences carrying `language-*` classes
/// for highlight.js).
struct MarkdownRenderer {

    struct Result {
        var html: String
        var headings: [Section]
        var wordCount: Int
        var readingMinutes: Int
    }

    struct Section: Identifiable, Hashable {
        let id: String
        let level: Int
        let text: String
    }

    /// When true, `$…$` is rendered to static MathML instead of being passed
    /// through for a JavaScript renderer. Used by the Quick Look extension.
    var preRenderMath = false

    /// Whether the source carries `MathSubstituter.escapeMark`s to resolve.
    private var isMarked = false
    private var inTable = false
    private var usedSlugs: [String: Int] = [:]
    private var collected: [Section] = []

    static func render(markdown: String, preRenderMath: Bool = false) -> Result {
        var renderer = MarkdownRenderer()
        renderer.preRenderMath = preRenderMath
        let marked = MathSubstituter.markEscapes(markdown)
        renderer.isMarked = marked != nil
        var body = renderer.renderChildren(of: Document(parsing: marked ?? markdown))
        if renderer.isMarked { body = MathSubstituter.restoreEscapes(in: body) }

        let words = countWords(in: markdown)
        return Result(
            html: body,
            headings: renderer.collected,
            wordCount: words,
            readingMinutes: max(1, Int((Double(words) / 220.0).rounded(.up)))
        )
    }

    // MARK: - Traversal

    private mutating func renderChildren(of node: Markup) -> String {
        node.children.map { render($0) }.joined()
    }

    private mutating func render(_ node: Markup) -> String {
        switch node {
        case let heading as Markdown.Heading:
            return renderHeading(heading)
        case let paragraph as Paragraph:
            // A display-math paragraph is split into several inline nodes by the
            // parser, so it has to be recognised before rendering its children.
            if preRenderMath, let block = displayMathBlock(paragraph) {
                return block
            }
            return "<p>\(renderChildren(of: paragraph))</p>\n"
        case let quote as BlockQuote:
            return "<blockquote>\n\(renderChildren(of: quote))</blockquote>\n"
        case let code as CodeBlock:
            return renderCodeBlock(code)
        case let html as HTMLBlock:
            return unmark(html.rawHTML) + "\n"
        case let inlineHTML as InlineHTML:
            return unmark(inlineHTML.rawHTML)
        case let list as UnorderedList:
            return "<ul>\n\(renderChildren(of: list))</ul>\n"
        case let list as OrderedList:
            let start = list.startIndex
            let attr = start == 1 ? "" : " start=\"\(start)\""
            return "<ol\(attr)>\n\(renderChildren(of: list))</ol>\n"
        case let item as ListItem:
            return renderListItem(item)
        case let table as Table:
            return renderTable(table)
        case is ThematicBreak:
            return "<hr>\n"
        case let text as Text:
            // The table already turned `\|` into a cell's `|`, so it is no escape any more.
            let string = isMarked && inTable
                ? text.string.replacingOccurrences(of: MathSubstituter.escapeMark + "|", with: "|")
                : text.string
            return preRenderMath
                ? MathSubstituter.substitute(string, marked: isMarked)
                : MathSubstituter.escape(string)
        case let emphasis as Emphasis:
            return "<em>\(renderChildren(of: emphasis))</em>"
        case let strong as Strong:
            return "<strong>\(renderChildren(of: strong))</strong>"
        case let strike as Strikethrough:
            return "<del>\(renderChildren(of: strike))</del>"
        case let code as InlineCode:
            return "<code>\(escape(code.code))</code>"
        case let link as Link:
            return renderLink(link)
        case let image as Image:
            return renderImage(image)
        case is SoftBreak:
            return "\n"
        case is LineBreak:
            return "<br>\n"
        default:
            return renderChildren(of: node)
        }
    }

    // MARK: - Blocks

    private mutating func renderHeading(_ heading: Markdown.Heading) -> String {
        let level = min(max(heading.level, 1), 6)
        let plain = unmark(heading.plainText).trimmingCharacters(in: .whitespacesAndNewlines)
        let id = uniqueSlug(for: plain)
        collected.append(.init(id: id, level: level, text: plain))
        return "<h\(level) id=\"\(id)\">\(renderChildren(of: heading))</h\(level)>\n"
    }

    /// Whole-paragraph `$$…$$`. Returns nil when the paragraph is ordinary text.
    private func displayMathBlock(_ paragraph: Paragraph) -> String? {
        let raw = unmark(paragraph.plainText, keepingBackslashes: true)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard raw.hasPrefix("$$"), raw.hasSuffix("$$"), raw.count > 4 else { return nil }

        var latex = String(raw.dropFirst(2).dropLast(2))
        latex = latex.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !latex.isEmpty else { return nil }
        guard let mathml = MathRenderer.shared.mathML(for: latex, display: true) else { return nil }
        return "<div class=\"math-display\">\(mathml)</div>\n"
    }

    private func renderCodeBlock(_ code: CodeBlock) -> String {
        let language = (code.language ?? "").trimmingCharacters(in: .whitespaces)
        let body = code.code

        if language.lowercased() == "mermaid" {
            return "<pre class=\"mermaid\">\(escape(body))</pre>\n"
        }

        let classAttr = language.isEmpty ? "" : " class=\"language-\(escape(language))\""
        return "<pre><code\(classAttr)>\(escape(body))</code></pre>\n"
    }

    private mutating func renderListItem(_ item: ListItem) -> String {
        // A single paragraph is the common case; unwrapping it keeps list items
        // on one line instead of injecting a block that pushes text down.
        let content: String
        let children = Array(item.children)
        if children.count == 1, let paragraph = children.first as? Paragraph {
            content = renderChildren(of: paragraph)
        } else {
            content = renderChildren(of: item)
        }

        guard let checkbox = item.checkbox else {
            return "<li>\(content)</li>\n"
        }

        let checked = checkbox == .checked
        let box = "<input type=\"checkbox\" disabled\(checked ? " checked" : "")>"
        let cls = checked ? " class=\"task done\"" : " class=\"task\""
        return "<li\(cls)>\(box)\(content)</li>\n"
    }

    private mutating func renderTable(_ table: Table) -> String {
        inTable = true
        defer { inTable = false }
        var html = "<div class=\"table-wrapper\"><table>\n"

        let headCells = Array(table.head.children)
        if !headCells.isEmpty {
            html += "<thead>\n<tr>"
            for cell in headCells {
                html += "<th>\(renderChildren(of: cell))</th>"
            }
            html += "</tr>\n</thead>\n"
        }

        let rows = Array(table.body.children)
        if !rows.isEmpty {
            html += "<tbody>\n"
            for row in rows {
                html += "<tr>"
                for cell in row.children {
                    html += "<td>\(renderChildren(of: cell))</td>"
                }
                html += "</tr>\n"
            }
            html += "</tbody>\n"
        }

        html += "</table></div>\n"
        return html
    }

    // MARK: - Inlines

    private mutating func renderLink(_ link: Link) -> String {
        let destination = escape(link.destination ?? "")
        let title = link.title.map { " title=\"\(escape($0))\"" } ?? ""
        let inner = renderChildren(of: link)
        return "<a href=\"\(destination)\"\(title)>\(inner)</a>"
    }

    private mutating func renderImage(_ image: Image) -> String {
        let source = image.source ?? ""
        let alt = escape(image.plainText)
        let title = image.title.map { " title=\"\(escape($0))\"" } ?? ""
        return "<img src=\"\(escape(source))\" alt=\"\(alt)\"\(title)>"
    }

    // MARK: - Helpers

    private mutating func uniqueSlug(for text: String) -> String {
        var base = text
            .lowercased()
            .replacingOccurrences(of: "[^\\p{L}\\p{N}]+", with: "-", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "-"))

        if base.isEmpty { base = "section" }

        let seen = usedSlugs[base, default: 0]
        usedSlugs[base] = seen + 1
        return seen == 0 ? base : "\(base)-\(seen)"
    }

    /// For everything but text: code, attributes and the like never hold a formula.
    private func escape(_ string: String) -> String {
        MathSubstituter.escape(unmark(string))
    }

    private func unmark(_ string: String, keepingBackslashes: Bool = false) -> String {
        isMarked ? MathSubstituter.unmark(string, keepingBackslashes: keepingBackslashes) : string
    }

    private static func countWords(in markdown: String) -> Int {
        // CJK counts per character; latin counts per whitespace-separated token.
        var cjk = 0
        var latin = 0
        var inToken = false

        for scalar in markdown.unicodeScalars {
            if scalar.properties.isIdeographic {
                cjk += 1
                inToken = false
            } else if CharacterSet.whitespacesAndNewlines.contains(scalar) {
                if inToken { latin += 1 }
                inToken = false
            } else {
                inToken = true
            }
        }
        if inToken { latin += 1 }

        return cjk + latin
    }
}
