import PDFKit
import SwiftUI
import WebKit
import XCTest
@testable import MDRead

/// Drives the real reader window, so each test asserts what a user would see.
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
        model.open(file)
        for version in 1...3 {
            try Data("# v\(version)".utf8).write(to: file, options: .atomic)
            try await eventually("save \(version) shown") { model.bodyHTML.contains("v\(version)") }
        }
    }

    func testLiveReloadSurvivesDeleteThenRecreate() async throws {
        let file = try write("# before", to: "doc.md")
        let model = DocumentModel()
        model.open(file)
        try FileManager.default.removeItem(at: file)
        try await Task.sleep(for: .milliseconds(600))
        try write("# after", to: "doc.md")
        try await eventually("recreated file shown") { model.bodyHTML.contains("after") }
    }

    func testAtomicSaveWhileLiveReloadIsOffDoesNotKillTheWatcher() async throws {
        let file = try write("# v0", to: "doc.md")
        let model = DocumentModel()
        model.liveReload = false
        model.open(file)
        try Data("# v1".utf8).write(to: file, options: .atomic)
        try await Task.sleep(for: .milliseconds(600))
        XCTAssertTrue(model.bodyHTML.contains("v0"), "live reload is off")
        model.liveReload = true
        try Data("# v2".utf8).write(to: file, options: .atomic)
        try await eventually("save after re-enabling shown") { model.bodyHTML.contains("v2") }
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

    func testReadsCommonNonUTF8Encodings() throws {
        let cf: (CFStringEncodings) -> String.Encoding = {
            String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding($0.rawValue)))
        }
        let chinese = "# 會議紀錄\n\n今天討論產品的開發進度，並確認下一個版本的時程。\n"
        let simplified = "# 会议记录\n\n今天讨论产品的开发进度，并确认下一个版本的时间。\n"
        let japanese = "# 議事録\n\nこれは日本語のテストです。ひらがなとカタカナを含みます。\n"
        let cases: [(String, String, String.Encoding)] = [
            ("utf8", chinese, .utf8), ("utf16-bom", chinese, .utf16),
            ("big5", chinese, cf(.big5)), ("gb18030", simplified, cf(.GB_18030_2000)),
            ("shiftjis", japanese, .shiftJIS), ("latin1", "# Café\n\nDéjà vu, señor.\n", .isoLatin1)
        ]
        for (name, text, encoding) in cases {
            let file = folder.appendingPathComponent("\(name).md")
            try XCTUnwrap(text.data(using: encoding), name).write(to: file)
            let model = DocumentModel()
            model.open(file)
            let heading = String(text.prefix { $0 != "\n" }.dropFirst(2))
            XCTAssertEqual(model.headings.first?.text, heading, name)
        }
    }

    func testUTF8ByteOrderMarkDoesNotBreakTheFirstHeading() throws {
        let file = folder.appendingPathComponent("bom.md")
        try (Data([0xEF, 0xBB, 0xBF]) + Data("# Title".utf8)).write(to: file)
        let model = DocumentModel()
        model.open(file)
        XCTAssertEqual(model.headings.first?.text, "Title")
    }

    // MARK: - Theme

    func testPDFExportFollowsTheChosenTheme() async throws {
        let model = DocumentModel()
        model.open(try write("# Title\n\nText\n", to: "doc.md"))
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
        let buttons = try await number(web, "document.querySelectorAll('pre.mermaid .mermaid-expand-btn').length")
        XCTAssertEqual(buttons, 1)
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

    // MARK: - Helpers

    @discardableResult
    private func write(_ text: String, to name: String) throws -> URL {
        let url = folder.appendingPathComponent(name)
        try Data(text.utf8).write(to: url)
        return url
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
