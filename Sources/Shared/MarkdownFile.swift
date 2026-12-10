import Foundation

/// Reading Markdown from disk, shared by the app and the Quick Look extension.
enum MarkdownFile {

    private static let extensions: Set<String> = ["md", "markdown", "mdown", "mkd", "txt"]

    /// Gate for paths that come from outside (URL scheme, links in a document):
    /// only existing local text documents may be opened, never apps or scripts.
    /// Open the returned URL, not the given one: symlinks are resolved, so
    /// pointing a link elsewhere later cannot swap the file that was checked.
    static func document(at url: URL) -> URL? {
        let file = url.resolvingSymlinksInPath()
        guard url.isFileURL, (url.host ?? "").isEmpty,
              [url, file].allSatisfy({ extensions.contains($0.pathExtension.lowercased()) }),
              (try? file.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true
        else { return nil }
        return URL(fileURLWithPath: file.path) // drops any #section
    }

    static func read(_ url: URL) throws -> String {
        let data = try Data(contentsOf: url)
        if let utf8 = String(data: data, encoding: .utf8) { return utf8 }
        // Foundation reads a UTF-16 file holding only its byte order mark as a character.
        if data == Data([0xFF, 0xFE]) || data == Data([0xFE, 0xFF]) { return "" }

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
        if detected != 0, let text, !isWestern(data, misreadAs: text as String) { return text as String }
        if let western = String(data: data, encoding: .windowsCP1252) { return western }

        // CP1252 leaves five bytes undefined. Latin-1 maps every byte, so this only fails if Foundation does.
        if let latin = String(data: data, encoding: .isoLatin1) { return latin }
        throw CocoaError(.fileReadInapplicableStringEncoding)
    }

    /// Foundation scores lone Western symbols as East Asian text: ©, ° and £ as
    /// half-width katakana, which real text writes in runs, and no-break spaces
    /// as the first half of a Chinese character.
    private static func isWestern(_ data: Data, misreadAs text: String) -> Bool {
        let hasRuns = zip(data, data.dropFirst()).contains { $0 >= 0x80 && $1 >= 0x80 }
        return !hasRuns && (
            data.allSatisfy { $0 < 0x80 || $0 == 0xA0 }
                || text.unicodeScalars.allSatisfy { $0.isASCII || (0xFF61...0xFF9F).contains($0.value) }
        )
    }

    private static func cfEncoding(_ encoding: CFStringEncodings) -> UInt {
        CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(encoding.rawValue))
    }
}
