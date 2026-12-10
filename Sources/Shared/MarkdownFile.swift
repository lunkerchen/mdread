import Foundation

/// Reading Markdown from disk, shared by the app and the Quick Look extension.
enum MarkdownFile {

    private static let extensions: Set<String> = ["md", "markdown", "mdown", "mkd", "txt"]

    /// Gate for paths that come from outside (URL scheme, links in a document):
    /// only existing text documents may be opened, never apps or scripts.
    static func isDocument(_ url: URL) -> Bool {
        let values = try? url.resolvingSymlinksInPath().resourceValues(forKeys: [.isRegularFileKey])
        return extensions.contains(url.pathExtension.lowercased()) && values?.isRegularFile == true
    }

    static func read(_ url: URL) throws -> String {
        let data = try Data(contentsOf: url)
        if let utf8 = String(data: data, encoding: .utf8) { return utf8 }

        // CJK text has runs of high bytes. Lone ones are Western symbols (©, °, £),
        // which Foundation would score as Shift_JIS katakana.
        if !zip(data, data.dropFirst()).contains(where: { $0 >= 0x80 && $1 >= 0x80 }),
           let western = String(data: data, encoding: .windowsCP1252) { return western }

        // Big5 and GB 18030 bytes often decode as each other, so let Foundation
        // score the candidates instead of taking the first that succeeds.
        let candidates = [
            cfEncoding(.big5), cfEncoding(.GB_18030_2000),
            String.Encoding.shiftJIS.rawValue, String.Encoding.windowsCP1252.rawValue
        ]
        var text: NSString?
        let detected = NSString.stringEncoding(
            for: data,
            encodingOptions: [.suggestedEncodingsKey: candidates, .allowLossyKey: false],
            convertedString: &text,
            usedLossyConversion: nil
        )
        if detected != 0, let text { return text as String }

        // Latin-1 maps every byte, so this only fails if Foundation does.
        if let latin = String(data: data, encoding: .isoLatin1) { return latin }
        throw CocoaError(.fileReadInapplicableStringEncoding)
    }

    private static func cfEncoding(_ encoding: CFStringEncodings) -> UInt {
        CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(encoding.rawValue))
    }
}
