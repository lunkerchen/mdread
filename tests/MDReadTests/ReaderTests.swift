import PDFKit
import SwiftUI
import WebKit
import XCTest
@testable import MDRead

/// Drives the real reader window, so each test asserts what a user would see.
/// Needs an unlocked screen: WebKit slows hidden pages down and the waits time out.
@MainActor
final class ReaderTests: XCTestCase {

    private var folder: URL!
    private var suite: String!
    private var settings: AppSettings!
    private var window: NSWindow?

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("mdread-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        suite = "mdread-tests-\(UUID().uuidString)"
        settings = AppSettings(defaults: UserDefaults(suiteName: suite)!)
    }

    override func tearDown() async throws {
        window?.close()
        window = nil
        UserDefaults.standard.removePersistentDomain(forName: suite)
        try FileManager.default.removeItem(at: folder)
    }

    // MARK: - Live reload

    func testLiveReloadSurvivesRepeatedAtomicSaves() async throws {
        let file = try write("# v0", to: "doc.md")
        let model = DocumentModel()
        try await open(file, in: model)
        for version in 1...3 {
            try Data("# v\(version)".utf8).write(to: file, options: .atomic)
            try await eventually("save \(version) shown") { model.bodyHTML.contains("v\(version)") }
        }
    }

    func testLiveReloadSurvivesDeleteThenRecreate() async throws {
        let file = try write("# before", to: "doc.md")
        let model = DocumentModel()
        try await open(file, in: model)
        try FileManager.default.removeItem(at: file)
        try await Task.sleep(for: .milliseconds(600))
        try write("# after", to: "doc.md")
        try await eventually("recreated file shown") { model.bodyHTML.contains("after") }
    }

    func testAtomicSaveWhileLiveReloadIsOffDoesNotKillTheWatcher() async throws {
        let file = try write("# v0", to: "doc.md")
        let model = DocumentModel()
        model.liveReload = false
        try await open(file, in: model)
        try Data("# v1".utf8).write(to: file, options: .atomic)
        try await Task.sleep(for: .milliseconds(600))
        XCTAssertTrue(model.bodyHTML.contains("v0"), "live reload is off")
        model.liveReload = true
        try Data("# v2".utf8).write(to: file, options: .atomic)
        try await eventually("save after re-enabling shown") { model.bodyHTML.contains("v2") }
    }

    // MARK: - Background parsing

    /// Slow enough to parse that everything asked for next finishes first.
    private let slowText = "# Slow\n\n" + String(repeating: "Some *text* with `code`.\n\n", count: 15_000)

    func testASlowFileNeverReplacesTheOneOpenedAfterIt() async throws {
        let slow = try write(slowText, to: "slow.md")
        let model = DocumentModel()
        let start = Date()
        try await open(slow, in: model)
        let parseTime = Date().timeIntervalSince(start)

        let token = model.reloadToken
        let quick = try write("# Quick", to: "quick.md")
        model.reload()
        try await Task.sleep(for: .milliseconds(30)) // lets the load start
        model.open(quick)
        XCTAssertEqual(model.reloadToken, token, "the slow load must still be running")
        XCTAssertEqual(model.url, slow, "the old document stays whole until the new one is ready")
        try await eventually("quick file shown") { model.url == quick }
        try await Task.sleep(for: .seconds(parseTime * 3 + 0.3))
        XCTAssertEqual(model.url, quick)
        XCTAssertEqual(model.headings.map(\.text), ["Quick"])
        XCTAssertEqual(model.reloadToken, token + 1, "only the last file asked for may be shown")
    }

    func testASlowParseNeverReplacesALaterSave() async throws {
        let file = try write(slowText, to: "doc.md")
        let model = DocumentModel()
        model.open(file)
        try await Task.sleep(for: .milliseconds(100)) // lets the load read the old text
        try Data("# Saved".utf8).write(to: file, options: .atomic)
        XCTAssertNil(model.url, "the old text must still be parsing when the save lands")
        model.reload()
        let deadline = Date().addingTimeInterval(6)
        while model.url == nil, Date() < deadline { await Task.yield() }
        XCTAssertEqual(model.headings.map(\.text), ["Slow"], "results arrive in the order they were read")
        try await eventually("save shown") { model.headings.first?.text == "Saved" }
        try await Task.sleep(for: .seconds(2))
        XCTAssertEqual(model.headings.map(\.text), ["Saved"])
    }

    func testAFileThatCannotBeReadDoesNotShowThePreviousOne() async throws {
        let model = DocumentModel()
        let file = try write("# First", to: "first.md")
        try await open(file, in: model)
        try await open(folder.appendingPathComponent("missing.md"), in: model)
        XCTAssertNotNil(model.lastError)
        XCTAssertEqual(model.bodyHTML, "")
        XCTAssertEqual(model.headings, [])

        try await open(file, in: model)
        try FileManager.default.removeItem(at: file)
        model.reload()
        try await eventually("error shown") { model.lastError != nil }
        XCTAssertEqual(model.headings.map(\.text), ["First"], "a failed reload keeps the text on screen")
    }

    func testDeeplyNestedFilesOpen() async throws {
        let model = DocumentModel()
        model.open(try write(String(repeating: "> ", count: 200) + "deep", to: "deep.md"))
        try await eventually("file opened") { model.bodyHTML.contains("deep") }
    }

    func testMermaidLoadsOnlyOnceADiagramIsAdded() async throws {
        let file = try write("# T\n\nText\n", to: "doc.md")
        let web = try await openWindow(file)
        try await eventually("page finished") { !web.isLoading }
        let loaded = try await js(web, "!!window.mermaid") as? Bool
        XCTAssertEqual(loaded, false, "5.5 MB that this page does not need")

        try Data("# T\n\n```mermaid\ngraph TD; A-->B\n```\n".utf8).write(to: file, options: .atomic)
        try await eventually("diagram drawn") {
            try await self.number(web, "document.querySelectorAll('pre.mermaid svg[id]').length") == 1
        }
    }

    func testReloadKeepsScrollPosition() async throws {
        let body = "# Top\n\n```mermaid\ngraph TD; A-->B; B-->C; C-->D\n```\n\n"
            + (1...200).map { "Paragraph \($0)\n\n" }.joined()
        let file = try write(body, to: "long.md")
        let web = try await openWindow(file)
        // Near the bottom: only reachable again once the diagram has its full height.
        try await js(web, "window.scrollTo(0, document.documentElement.scrollHeight - innerHeight - 40)")
        let before = try await number(web, "window.scrollY")
        XCTAssertGreaterThan(before, 1000)

        try Data((body + "ADDED\n").utf8).write(to: file, options: .atomic)
        try await eventually("new text shown") {
            try await self.string(web, "document.body.textContent").contains("ADDED")
        }
        try await eventually("scroll restored") {
            abs(try await self.number(web, "window.scrollY") - before) < 2
        }
    }

    func testReloadDuringAReloadKeepsScrollPosition() async throws {
        let body = "# Top\n\n" + (1...200).map { "Paragraph \($0)\n\n" }.joined()
        let web = try await openWindow(try write(body, to: "long.md"))
        try await eventually("first load finished") { !web.isLoading }
        try await js(web, "window.scrollTo(0, 2000)")

        NotificationCenter.default.post(name: .mdreadRequestReload, object: nil)
        let deadline = Date().addingTimeInterval(3)
        while !web.isLoading, Date() < deadline { try await Task.sleep(for: .milliseconds(1)) }
        XCTAssertTrue(web.isLoading, "second reload must hit a page that is still loading")
        NotificationCenter.default.post(name: .mdreadRequestReload, object: nil)

        try await Task.sleep(for: .seconds(1))
        let after = try await number(web, "window.scrollY")
        XCTAssertEqual(after, 2000, accuracy: 2)
    }

    func testReloadBeforeThePageCanAnswerKeepsScrollPosition() async throws {
        let body = "# Top\n\n" + (1...200).map { "Paragraph \($0)\n\n" }.joined()
        let web = try await openWindow(try write(body, to: "long.md"))
        try await js(web, "window.scrollTo(0, 2000)")
        // As in a page whose script has not run yet, the app gets no position back.
        web.configuration.userContentController.addUserScript(WKUserScript(
            source: "Object.defineProperty(window, 'mdreadScrollY', { get: function () {}, set: function () {} });",
            injectionTime: .atDocumentStart, forMainFrameOnly: true))
        for _ in 1...2 {
            try await js(web, "(window.oldPage = 1)")
            NotificationCenter.default.post(name: .mdreadRequestReload, object: nil)
            try await eventually("new page at the old position") {
                let position = try await self.number(web, "window.oldPage ? -1 : window.scrollY")
                return abs(position - 2000) < 2
            }
        }
    }

    func testScrollingDuringAReloadWinsOverTheRestore() async throws {
        let web = try await openWindow(try write(
            "# Top\n\n" + (1...200).map { "Paragraph \($0)\n\n" }.joined(), to: "long.md"))
        try await eventually("first load finished") { !web.isLoading }
        try await js(web, "window.scrollTo(0, 2000)")

        // Scrolls once the reader has booted, then holds the page before its load event.
        let controller = web.configuration.userContentController
        controller.addUserScript(WKUserScript(source: """
            window.addEventListener('DOMContentLoaded', function () {
              window.dispatchEvent(new WheelEvent('wheel', { deltaY: 10 }));
              window.scrollTo(0, 500);
              window.webkit.messageHandlers.moved.postMessage(1);
              var end = Date.now() + 500;
              while (Date.now() < end) {}
            });
            """, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        let moved = expectation(description: "user moved")
        controller.add(MessageWaiter(moved), name: "moved")
        NotificationCenter.default.post(name: .mdreadRequestReload, object: nil)
        await fulfillment(of: [moved], timeout: 6)
        XCTAssertTrue(web.isLoading, "the next reload must hit a page that is still loading")
        controller.removeAllUserScripts()
        NotificationCenter.default.post(name: .mdreadRequestReload, object: nil)

        try await Task.sleep(for: .seconds(2))
        let after = try await number(web, "window.scrollY")
        XCTAssertEqual(after, 500, accuracy: 2)
    }

    func testInputThatDoesNotScrollKeepsTheRestore() async throws {
        // The diagrams above the reader's position add their height late.
        let web = try await openWindow(try write(
            "# Top\n\n" + (1...12).map { "```mermaid\ngraph TD; A\($0)-->B-->C-->D-->E\n```\n\n" }.joined()
                + "Last line\n", to: "long.md"))
        let drawn = "document.querySelectorAll('pre.mermaid svg[id]').length"
        try await eventually("diagrams drawn") { try await self.number(web, drawn) == 12 }
        try await js(web, "window.scrollTo(0, 3000)")
        let before = try await number(web, "window.scrollY")
        XCTAssertEqual(before, 3000, accuracy: 2)

        web.configuration.userContentController.addUserScript(WKUserScript(source: """
            window.addEventListener('DOMContentLoaded', function () {
              window.dispatchEvent(new KeyboardEvent('keydown', { key: 'Shift' }));
              window.dispatchEvent(new WheelEvent('wheel', { deltaX: 40, deltaY: 0 }));
              var button = document.body.appendChild(document.createElement('button'));
              button.dispatchEvent(new KeyboardEvent('keydown', { key: ' ', bubbles: true }));
              button.remove();
            });
            """, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        try await reloadAndWaitForTheNewPage(web)
        try await eventually("diagrams drawn again") { try await self.number(web, drawn) == 12 }
        try await eventually("scroll restored") { abs(try await self.number(web, "window.scrollY") - before) < 2 }
    }

    func testSidebarJumpDuringAReloadWinsOverTheRestore() async throws {
        let web = try await openWindow(try write(
            "# Top\n\n" + (1...200).map { "Paragraph \($0)\n\n" }.joined()
                + (1...8).map { "```mermaid\ngraph TD; A\($0)-->B-->C-->D\n```\n\n" }.joined(), to: "long.md"))
        let drawn = "document.querySelectorAll('pre.mermaid svg[id]').length"
        try await eventually("diagrams drawn") { try await self.number(web, drawn) == 8 }
        try await js(web, "window.scrollTo(0, 2000)")

        try await reloadAndWaitForTheNewPage(web)
        try await js(web, "window.mdreadScrollTo(document.querySelector('.markdown-body h1').id)")
        try await eventually("diagrams drawn again") { try await self.number(web, drawn) == 8 }
        try await Task.sleep(for: .seconds(1))
        let after = try await number(web, "window.scrollY")
        XCTAssertLessThan(after, 100)
    }

    func testOpeningAnotherDocumentStartsAtTheTop() async throws {
        let body = (1...200).map { "Paragraph \($0)\n\n" }.joined()
        try write("# Second\n\n" + body, to: "second.md")
        let web = try await openWindow(try write("[next](second.md)\n\n# First\n\n" + body, to: "first.md"))
        try await js(web, "window.scrollTo(0, 2000)")
        try await js(web, "document.querySelector('.markdown-body a').click()")
        try await waitForHeading("Second", in: web)
        let top = try await number(web, "window.scrollY")
        XCTAssertEqual(top, 0)
    }

    // MARK: - Encoding

    func testReadsCommonNonUTF8Encodings() async throws {
        let cf: (CFStringEncodings) -> String.Encoding = {
            String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding($0.rawValue)))
        }
        let chinese = "# 會議紀錄\n\n今天討論產品的開發進度，並確認下一個版本的時程。\n"
        let simplified = "# 会议记录\n\n今天讨论产品的开发进度，并确认下一个版本的时间。\n"
        let japanese = "# 議事録\n\nこれは日本語のテストです。ひらがなとカタカナを含みます。\n"
        let cases: [(String, String, String.Encoding)] = [
            ("utf8", chinese, .utf8), ("utf16-bom", chinese, .utf16),
            ("big5", chinese, cf(.big5)), ("gb18030", simplified, cf(.GB_18030_2000)),
            ("shiftjis", japanese, .shiftJIS), ("latin1", "# Café\n\nDéjà vu, señor.\n", .isoLatin1),
            ("latin1-symbols", "# Copyright © 2020, 25°C, £5\n", .isoLatin1),
            ("latin1-nbsp", "# a\u{a0}b\n", .isoLatin1),
            ("cp1252", "# “Quote” – it’s\n", .windowsCP1252),
            ("shiftjis-katakana", "# テスト\n", .shiftJIS), ("big5-short", "# 一\n", cf(.big5)),
            ("gb18030-emoji", "# 会议记录 😀\n", cf(.GB_18030_2000))
        ]
        for (name, text, encoding) in cases {
            let file = folder.appendingPathComponent("\(name).md")
            try XCTUnwrap(text.data(using: encoding), name).write(to: file)
            let model = DocumentModel()
            try await open(file, in: model)
            let heading = String(text.prefix { $0 != "\n" }.dropFirst(2))
            XCTAssertEqual(model.headings.first?.text, heading, name)
            XCTAssertEqual(try MarkdownFile.read(file), text, name)
        }
    }

    func testFileWithOnlyAByteOrderMarkIsEmpty() throws {
        for bytes: [UInt8] in [[0xFF, 0xFE], [0xFE, 0xFF]] {
            let file = folder.appendingPathComponent("empty.md")
            try Data(bytes).write(to: file)
            XCTAssertEqual(try MarkdownFile.read(file), "")
        }
    }

    func testUTF8ByteOrderMarkDoesNotBreakTheFirstHeading() async throws {
        let file = folder.appendingPathComponent("bom.md")
        try (Data([0xEF, 0xBB, 0xBF]) + Data("# Title".utf8)).write(to: file)
        let model = DocumentModel()
        try await open(file, in: model)
        XCTAssertEqual(model.headings.first?.text, "Title")
    }

    // MARK: - Theme

    func testUnchangedTypographyIsNotAppliedAgain() {
        // A different text makes the app re-apply it and drop every user script.
        XCTAssertEqual(Set((1...200).map { _ in settings.typographyScript }).count, 1)
    }

    func testPDFExportFollowsTheChosenTheme() async throws {
        let model = DocumentModel()
        try await open(try write("# Title\n\nText\n", to: "doc.md"), in: model)
        for (theme, isLight) in [(ThemeMode.light, true), (.dark, false)] {
            let pdf = folder.appendingPathComponent("\(theme.rawValue).pdf")
            try await PDFExporter.export(model: model, theme: theme, to: pdf)
            let page = try XCTUnwrap(PDFDocument(url: pdf)?.page(at: 0))
            let image = page.thumbnail(of: CGSize(width: 200, height: 280), for: .mediaBox)
            let bitmap = try XCTUnwrap(image.tiffRepresentation.flatMap(NSBitmapImageRep.init(data:)))
            let corner = try XCTUnwrap(bitmap.colorAt(x: 4, y: bitmap.pixelsHigh / 2)?.usingColorSpace(.sRGB))
            XCTAssertEqual(corner.brightnessComponent > 0.5, isLight, "\(theme) export background")
        }
    }

    func testThemeSwitchRecolorsMermaidDiagrams() async throws {
        settings.theme = .light
        let web = try await openWindow(try write("# T\n\n```mermaid\ngraph TD; A-->B\n```\n", to: "doc.md"))
        let fill = "getComputedStyle(document.querySelector('pre.mermaid svg .node rect')).fill"
        try await eventually("diagram drawn") { try await self.string(web, fill).hasPrefix("rgb") }
        let light = try await string(web, fill)

        settings.theme = .dark
        try await eventually("diagram recolored for dark") {
            let now = try await self.string(web, fill)
            return now.hasPrefix("rgb") && now != light
        }
        settings.theme = .light
        try await eventually("diagram recolored for light") { try await self.string(web, fill) == light }
        try await Task.sleep(for: .seconds(1)) // buttons return after the drawing; extra ones would too
        let buttons = try await number(web, "document.querySelectorAll('pre.mermaid .mermaid-expand-btn').length")
        XCTAssertEqual(buttons, 1)
    }

    func testThemeSwitchKeepsLineBreaksInRawHTMLDiagrams() async throws {
        settings.theme = .light
        let web = try await openWindow(try write(
            "# T\n\n<pre class=\"mermaid\">graph TD; A[one<br>two]-->B</pre>\n", to: "doc.md"))
        let label = "document.querySelector('pre.mermaid svg .node .nodeLabel').innerHTML"
        try await eventually("diagram drawn") { try await self.string(web, label).contains("two") }
        let before = try await string(web, label)
        XCTAssertTrue(before.contains("<br"), before)
        try await js(web, "(document.querySelector('pre.mermaid svg').dataset.old = 1)")
        settings.theme = .dark
        try await eventually("diagram redrawn") {
            try await self.number(web, "document.querySelectorAll('pre.mermaid svg[id]:not([data-old])').length") == 1
        }
        let after = try await string(web, label)
        XCTAssertEqual(after, before)
    }

    // MARK: - Links

    func testRelativeMarkdownLinksOpenInTheReader() async throws {
        let sub = folder.appendingPathComponent("sub dir")
        try FileManager.default.createDirectory(at: sub, withIntermediateDirectories: true)
        try write("# Home\n\n[next](sub%20dir/two.md)\n", to: "one.md")
        try write("# Two\n\n[back](../one.md)\n", to: "sub dir/two.md")
        let web = try await openWindow(folder.appendingPathComponent("one.md"))
        try await js(web, "document.querySelector('.markdown-body a').click()")
        try await waitForHeading("Two", in: web)
        try await js(web, "document.querySelector('.markdown-body a').click()")
        try await waitForHeading("Home", in: web)
    }

    func testLinksToASectionScrollThere() async throws {
        let filler = (1...200).map { "Paragraph \($0)\n\n" }.joined()
        try write("# Home\n\n[a](two.md#目標) [b](one.md#end)\n\n\(filler)## End\n\n\(filler)", to: "one.md")
        try write("# Two\n\n\(filler)## 目標\n\n\(filler)", to: "two.md")
        let web = try await openWindow(folder.appendingPathComponent("one.md"))
        let headingTop = "document.querySelector('.markdown-body h2').getBoundingClientRect().top"

        try await js(web, "(window.samePage = 1, document.querySelectorAll('.markdown-body a')[1].click())")
        try await eventually("section in this file shown") { abs(try await self.number(web, headingTop)) < 100 }
        let samePage = try await number(web, "window.samePage")
        XCTAssertEqual(samePage, 1, "a link into the same file must not reload it")

        try await js(web, "document.querySelectorAll('.markdown-body a')[0].click()")
        try await waitForHeading("Two", in: web)
        try await eventually("section in the other file shown") { abs(try await self.number(web, headingTop)) < 100 }
    }

    func testLinkClickedWhileThePageIsStillLoadingOpensTheFile() async throws {
        try write("# Two\n", to: "two.md")
        let web = try await openWindow(try write("# Home\n\n[a](two.md)\n", to: "one.md"))
        try await eventually("first load finished") { !web.isLoading }
        // Runs before the reader boots, like a click made while Mermaid is being parsed.
        web.configuration.userContentController.addUserScript(WKUserScript(source: """
            document.addEventListener('DOMContentLoaded', function () {
              var link = document.querySelector('.markdown-body a');
              if (link) link.click();
            });
            """, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        NotificationCenter.default.post(name: .mdreadRequestReload, object: nil)
        try await waitForHeading("Two", in: web)
    }

    func testLinkToASectionBelowDiagramsEndsAtThatSection() async throws {
        let diagrams = (1...12).map { "```mermaid\ngraph TD; A\($0)-->B-->C-->D-->E\n```\n\n" }.joined()
        let filler = (1...200).map { "Paragraph \($0)\n\n" }.joined()
        try write("# Two\n\n\(diagrams)## Target\n\n\(filler)", to: "two.md")
        let web = try await openWindow(try write("# Home\n\n[a](two.md#target)\n", to: "one.md"))
        try await eventually("first load finished") { !web.isLoading }
        try await js(web, "document.querySelector('.markdown-body a').click()")
        try await waitForHeading("Two", in: web)
        try await eventually("diagrams drawn") {
            try await self.number(web, "document.querySelectorAll('pre.mermaid .mermaid-expand-btn').length") == 12
        }
        try await Task.sleep(for: .seconds(2)) // the smooth scroll
        let top = try await number(web, "document.querySelector('.markdown-body h2').getBoundingClientRect().top")
        XCTAssertEqual(top, 0, accuracy: 100)
    }

    func testASectionLinkSurvivesTheOldPageFinishingWhileTheNewFileIsParsed() async throws {
        let slow = try write(slowText + "## End\n\n" + String(repeating: "Text\n\n", count: 200), to: "slow.md")
        let web = try await openWindow(try write("# Home\n\n[a](slow.md#end)\n", to: "one.md"))
        try await eventually("first load finished") { !web.isLoading }
        // Follows the link from a page whose load event is still to come.
        web.configuration.userContentController.addUserScript(WKUserScript(source: """
            window.addEventListener('DOMContentLoaded', function () {
              var link = document.querySelector('.markdown-body a');
              if (link) link.click();
            });
            """, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        NotificationCenter.default.post(name: .mdreadRequestReload, object: nil)
        try await waitForHeading("Slow", in: web)
        XCTAssertEqual(settings.lastDocumentPath, slow.path)
        try await eventually("section shown") {
            abs(try await self.number(web, "document.querySelector('.markdown-body h2').getBoundingClientRect().top")) < 100
        }
    }

    func testSectionLinkClickedWhileThePageIsStillLoadingEndsAtThatSection() async throws {
        let diagrams = (1...12).map { "```mermaid\ngraph TD; A\($0)-->B-->C-->D-->E\n```\n\n" }.joined()
        let filler = (1...200).map { "Paragraph \($0)\n\n" }.joined()
        let web = try await openWindow(try write(
            "# Home\n\n[a](#target)\n\n\(diagrams)## Target\n\n\(filler)", to: "one.md"))
        try await eventually("first load finished") { !web.isLoading }
        web.configuration.userContentController.addUserScript(WKUserScript(source: """
            document.addEventListener('DOMContentLoaded', function () {
              document.querySelector('.markdown-body a').click();
            });
            """, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        try await reloadAndWaitForTheNewPage(web)
        try await eventually("diagrams drawn") {
            try await self.number(web, "document.querySelectorAll('pre.mermaid .mermaid-expand-btn').length") == 12
        }
        try await Task.sleep(for: .seconds(2)) // the smooth scroll
        let top = try await number(web, "document.querySelector('.markdown-body h2').getBoundingClientRect().top")
        XCTAssertEqual(top, 0, accuracy: 100)
    }

    func testLinkWithoutAnAddressDoesNotReloadThePage() async throws {
        let web = try await openWindow(try write("# Home\n\n[a]()\n", to: "one.md"))
        try await eventually("first load finished") { !web.isLoading }
        try await js(web, "(window.samePage = 1, document.querySelector('.markdown-body a').click())")
        try await Task.sleep(for: .seconds(1))
        let samePage = try await number(web, "window.samePage")
        XCTAssertEqual(samePage, 1)
    }

    func testLinksWithSpacesAroundTheAddressStillWork() async throws {
        try write("# Two\n", to: "two.md")
        let web = try await openWindow(try write("# Home\n\n<a href=\" two.md \">x</a>\n", to: "one.md"))
        try await js(web, "document.querySelector('.markdown-body a').click()")
        try await waitForHeading("Two", in: web)
    }

    func testOnlyRegularTextFilesCountAsDocuments() throws {
        let real = try write("# T", to: "real.md")
        let link = folder.appendingPathComponent("link.md")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: real)
        let directory = folder.appendingPathComponent("folder.md")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let pipe = folder.appendingPathComponent("pipe.md")
        XCTAssertEqual(mkfifo(pipe.path, 0o600), 0)
        XCTAssertEqual(MarkdownFile.document(at: real), real.resolvingSymlinksInPath())
        XCTAssertEqual(MarkdownFile.document(at: link), real.resolvingSymlinksInPath())
        XCTAssertNil(MarkdownFile.document(at: directory))
        XCTAssertNil(MarkdownFile.document(at: pipe))
        let disguised = folder.appendingPathComponent("disguised.md")
        try FileManager.default.createSymbolicLink(
            at: disguised, withDestinationURL: try write("echo hi", to: "run.command"))
        XCTAssertNil(MarkdownFile.document(at: disguised))
        let script = folder.appendingPathComponent("script.command")
        try FileManager.default.createSymbolicLink(at: script, withDestinationURL: real)
        XCTAssertNil(MarkdownFile.document(at: script))
        XCTAssertNil(MarkdownFile.document(at: try XCTUnwrap(URL(string: "file://host\(real.path)"))))
    }

    func testRepointingAnOpenedSymlinkDoesNotSwapTheDocument() async throws {
        try write("# Other\n", to: "secret.command")
        try write("# Two\n", to: "two.md")
        let link = folder.appendingPathComponent("link.md")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: folder.appendingPathComponent("two.md"))
        let web = try await openWindow(try write("# Home\n\n[a](link.md)\n", to: "one.md"))
        try await js(web, "document.querySelector('.markdown-body a').click()")
        try await waitForHeading("Two", in: web)

        try FileManager.default.removeItem(at: link)
        try FileManager.default.createSymbolicLink(
            at: link, withDestinationURL: folder.appendingPathComponent("secret.command"))
        try await reloadAndWaitForTheNewPage(web)
        let heading = try await string(web, "document.querySelector('.markdown-body h1').textContent")
        XCTAssertEqual(heading, "Two")
    }

    func testLinksToOtherLocalFilesOpenNothing() async throws {
        try write("echo hi", to: "run.command")
        try write("# Home\n\n[a](run.command) [b](missing.md) [c](.)\n", to: "one.md")
        let web = try await openWindow(folder.appendingPathComponent("one.md"))
        for index in 0..<3 {
            try await js(web, "document.querySelectorAll('.markdown-body a')[\(index)].click()")
            try await Task.sleep(for: .milliseconds(400))
            let heading = try await string(web, "document.querySelector('.markdown-body h1').textContent")
            XCTAssertEqual(heading, "Home")
        }
        XCTAssertEqual(settings.lastDocumentPath, folder.appendingPathComponent("one.md").path)
    }

    // MARK: - Math and code

    func testMathKeepsItsBackslashes() async throws {
        let cases = [
            (#"\int e^{-x^2}\,dx,\; 2^{\,n}"#, true),
            (##"\{x\}\!\_y \* \% \# 5\$"##, true),
            (#"\|x\|"#, true),
            ("a \\\\\nb\\,c", true),
            (#"a\,b"#, false),
            (#"\{x\_y\*z\} \\ w"#, false)
        ]
        for (tex, display) in cases {
            let fence = display ? "$$" : "$"
            let source = display ? "\(fence)\n\(tex)\n\(fence)" : "see \(fence)\(tex)\(fence) here"
            XCTAssertTrue(MarkdownRenderer.render(markdown: source).html.contains(tex), tex)
            // Quick Look joins the lines of a formula with spaces.
            let preview = MarkdownRenderer.render(markdown: source, preRenderMath: true).html
            let shown = tex.replacingOccurrences(of: "\n", with: " ")
            XCTAssertTrue(preview.contains("\(shown)</annotation>"), "\(tex) in \(preview)")
        }

        let web = try await openWindow(try write("# T $h\\,i$\n\n$$\na \\\\\nb\\,c\n$$\n\n$\\{x\\}$", to: "math.md"))
        try await eventually("math drawn") {
            try await self.string(web, """
                [...document.querySelectorAll('.markdown-body annotation')].map(a => a.textContent.trim()).join('|')
                """) == "h\\,i|a \\\\\nb\\,c|\\{x\\}"
        }
    }

    func testEscapesOutsideMathAreUntouched() async throws {
        let source = #"""
        # A\_b $x$

        \*no\* 1 \< 2 \\ [a\]](x\_y.md "t\*") ![i\*](p\_q.png) `$a\,b$` <b title="\*">\*</b>

        a*\*b* $5 **b** \* $6, [l](u) $7

        ```c\+\+
        $x\,y$ \*
        ```

            $x\,y$ \*

        <p>\* $</p>

        | a | b |
        |---|---|
        | $P(A\|B)$ | `a\|b\,c` |
        """#
        let body = #"""
        <p>*no* 1 &lt; 2 \ <a href="x_y.md" title="t*">a]</a> <img src="p_q.png" alt="i*"> <code>$a\,b$</code> <b title="\*">*</b></p>
        <p>a**b* $5 <strong>b</strong> * $6, <a href="u">l</a> $7</p>
        <pre><code class="language-c++">$x\,y$ \*
        </code></pre>
        <pre><code>$x\,y$ \*
        </code></pre>
        <p>\* $</p>

        <div class="table-wrapper"><table>
        <thead>
        <tr><th>a</th><th>b</th></tr>
        </thead>
        <tbody>
        <tr><td>$P(A|B)$</td><td><code>a|b\,c</code></td></tr>
        </tbody>
        </table></div>

        """#
        let rendered = MarkdownRenderer.render(markdown: source)
        XCTAssertEqual(rendered.html, "<h1 id=\"a-b-x\">A_b $x$</h1>\n" + body)
        XCTAssertEqual(rendered.headings.map(\.text), ["A_b $x$"])
    }

    func testTextThatHoldsTheEscapeMarkKeepsIt() {
        let source = "# \u{169C}\n\n\u{169C} $a\u{169C}$ `\u{169C}` <b>\u{169C}</b> \\*"
        for preRender in [false, true] {
            let html = MarkdownRenderer.render(markdown: source, preRenderMath: preRender).html
            XCTAssertEqual(html.components(separatedBy: "\u{169C}").count, 6, html)
            XCTAssertFalse(html.contains("\\"), html)
        }
    }

    func testAnEscapedPipeInATableIsAPipeInBothRenderers() {
        let source = "| a |\n|---|\n| $P(A\\|B)$ |"
        XCTAssertTrue(MarkdownRenderer.render(markdown: source).html.contains("$P(A|B)$"))
        let preview = MarkdownRenderer.render(markdown: source, preRenderMath: true).html
        XCTAssertTrue(preview.contains(">P(A|B)</annotation>"), preview)
    }

    func testEscapedDollarsAreNotMath() async throws {
        let source = "# T\n\ncosts \\$5 and \\$6, 1 \\< 2, $a\\,b$"
        let preview = MarkdownRenderer.render(markdown: source, preRenderMath: true).html
        XCTAssertEqual(preview.components(separatedBy: "<math").count, 2, preview)
        XCTAssertTrue(preview.contains("1 &lt; 2"), preview)
        XCTAssertEqual(
            MarkdownRenderer.render(markdown: "1 \\< 2", preRenderMath: true).html, "<p>1 &lt; 2</p>\n")

        let web = try await openWindow(try write(source, to: "price.md"))
        try await eventually("only the formula drawn") {
            try await self.string(web, """
                [...document.querySelectorAll('.markdown-body annotation')].map(a => a.textContent).join('|')
                """) == "a\\,b"
        }
        let text = try await string(web, "document.querySelector('.markdown-body p').textContent")
        XCTAssertTrue(text.hasPrefix("costs $5 and $6, 1 < 2, "), text)
    }

    func testCodeIsColored() async throws {
        let web = try await openWindow(try write(
            "# T\n\n```swift\nlet a = \"b\" // c\n```\n\n```\nif the price is 5 then go\n```", to: "code.md"))
        for appearance in [NSAppearance.Name.aqua, .darkAqua] {
            web.appearance = NSAppearance(named: appearance)
            try await eventually("keyword, string, comment and text differ in \(appearance.rawValue)") {
                try await self.number(web, """
                    new Set(['.hljs-keyword', '.hljs-string', '.hljs-comment', 'pre code']
                      .map(s => getComputedStyle(document.querySelector('.markdown-body ' + s)).color)).size
                    """) == 4
            }
        }
        // A fence without a language is plain text, not a guess.
        let guessed = try await number(web, "document.querySelectorAll('.markdown-body pre')[1].querySelectorAll('[class^=hljs-]').length")
        XCTAssertEqual(guessed, 0)
    }

    // MARK: - Helpers

    @discardableResult
    private func write(_ text: String, to name: String) throws -> URL {
        let url = folder.appendingPathComponent(name)
        try Data(text.utf8).write(to: url)
        return url
    }

    /// Opening parses in the background; returns once the file is shown.
    private func open(_ file: URL, in model: DocumentModel) async throws {
        model.open(file)
        try await eventually("\(file.lastPathComponent) opened") { model.url == file }
    }

    /// Parks the file so only this window picks it up, not the host app's own.
    private func openWindow(_ file: URL) async throws -> WKWebView {
        try await Task.sleep(for: .milliseconds(700)) // host app drains PendingFile once at launch
        PendingFile.park(file)
        let window = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: 1000, height: 700),
            styleMask: [.titled], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: ContentView().environment(settings))
        window.orderFront(nil)
        self.window = window
        var web: WKWebView?
        try await eventually("web view created") {
            web = window.contentView.flatMap(Self.findWebView)
            return web != nil
        }
        let view = try XCTUnwrap(web)
        try await eventually("page loaded") {
            try await self.number(view, "document.querySelectorAll('.markdown-body h1').length") > 0
        }
        return view
    }

    private func reloadAndWaitForTheNewPage(_ web: WKWebView) async throws {
        try await js(web, "(window.oldPage = 1)")
        NotificationCenter.default.post(name: .mdreadRequestReload, object: nil)
        let deadline = Date().addingTimeInterval(6)
        while Date() < deadline {
            let ready = "!window.oldPage && !!window.mdreadScrollY && document.readyState !== 'loading'"
            if (try? await js(web, ready)) as? Bool == true { return }
            try await Task.sleep(for: .milliseconds(1))
        }
        throw TimedOut(description: "timed out: new page")
    }

    private static func findWebView(in view: NSView) -> WKWebView? {
        (view as? WKWebView) ?? view.subviews.lazy.compactMap(findWebView).first
    }

    private func waitForHeading(_ text: String, in web: WKWebView) async throws {
        try await eventually("heading \(text) shown") {
            try await self.string(web, "document.querySelector('.markdown-body h1').textContent") == text
        }
    }

    @discardableResult
    private func js(_ web: WKWebView, _ script: String) async throws -> Any? {
        try await web.evaluateJavaScript("(function(){ return (\(script)) ?? null; })()")
    }

    private func string(_ web: WKWebView, _ script: String) async throws -> String {
        (try await js(web, script)) as? String ?? ""
    }

    private func number(_ web: WKWebView, _ script: String) async throws -> Double {
        ((try await js(web, script)) as? NSNumber)?.doubleValue ?? -1
    }

    private final class MessageWaiter: NSObject, WKScriptMessageHandler {
        private let expectation: XCTestExpectation
        init(_ expectation: XCTestExpectation) { self.expectation = expectation }
        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            expectation.fulfill()
        }
    }

    private struct TimedOut: Error, CustomStringConvertible { let description: String }

    /// Script errors while a page is being replaced count as "not yet".
    private func eventually(_ what: String, _ condition: () async throws -> Bool) async throws {
        let deadline = Date().addingTimeInterval(6)
        while Date() < deadline {
            if (try? await condition()) == true { return }
            try await Task.sleep(for: .milliseconds(50))
        }
        throw TimedOut(description: "timed out: \(what)")
    }
}
