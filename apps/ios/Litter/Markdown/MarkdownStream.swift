import Foundation

struct MarkdownStream: Sendable {
    private var settledText = ""
    private var settled: [MarkdownBlock] = []
    private var growing: [MarkdownBlock] = []

    var blocks: [MarkdownBlock] { settled + growing }

    func reading(_ text: String) -> MarkdownStream {
        let known = text.hasPrefix(settledText) ? self : MarkdownStream()
        let from = text.utf8.index(text.startIndex, offsetBy: known.settledText.utf8.count)
        guard let boundary = Self.lastBoundary(in: text[from...]) else {
            return MarkdownStream(
                settledText: known.settledText,
                settled: known.settled,
                growing: MarkdownParser.parse(String(text[from...]))
            )
        }
        return MarkdownStream(
            settledText: String(text[..<boundary]),
            settled: known.settled + MarkdownParser.parse(String(text[from..<boundary])),
            growing: MarkdownParser.parse(String(text[boundary...]))
        )
    }

    private struct Scan {
        var boundary: Substring.Index?
        var fence: String?
        var afterBlank = false
    }

    private static func lastBoundary(in text: Substring) -> Substring.Index? {
        text.split(separator: "\n", omittingEmptySubsequences: false).reduce(Scan()) { scan, line in
            let body = line.drop { $0 == " " }
            let isInside = scan.fence != nil
            return Scan(
                boundary: !isInside && scan.afterBlank && startsBlock(line) ? line.startIndex : scan.boundary,
                fence: isInside
                    ? scan.fence.flatMap { body.hasPrefix($0) ? nil : $0 }
                    : ["```", "~~~"].first { body.hasPrefix($0) },
                afterBlank: body.isEmpty
            )
        }.boundary
    }

    private static func startsBlock(_ line: Substring) -> Bool {
        guard let first = line.first, !first.isWhitespace, !first.isNumber else { return false }
        return !["-", "*", "+"].contains { line == $0 || line.hasPrefix("\($0) ") }
    }
}

enum AnswerPart: Equatable, Sendable {
    case text([MarkdownBlock])
    case thinking(String)
}

struct AnswerWork: Sendable {
    let blocks: [Block]
    let streaming: Bool
    let streams: [Int: MarkdownStream]

    @concurrent
    static func run(_ work: AnswerWork) async -> (parts: [AnswerPart], streams: [Int: MarkdownStream]) {
        let streams = work.streaming ? work.read() : [:]
        let parts = work.blocks.enumerated().map { index, block in
            switch block {
            case .thinking(let text): AnswerPart.thinking(text)
            case .text(let text): AnswerPart.text(streams[index]?.blocks ?? MarkdownParser.parse(text))
            }
        }
        return (parts, streams)
    }

    private func read() -> [Int: MarkdownStream] {
        let known = blocks.enumerated().compactMap { index, block -> (Int, MarkdownStream)? in
            guard case .text(let text) = block else { return nil }
            return (index, (streams[index] ?? MarkdownStream()).reading(text))
        }
        return Dictionary(uniqueKeysWithValues: known)
    }
}

@MainActor
enum MarkdownCache {
    private final class Entry {
        let text: String
        let blocks: [MarkdownBlock]

        init(text: String, blocks: [MarkdownBlock]) {
            self.text = text
            self.blocks = blocks
        }
    }

    private static let entries: NSCache<NSString, Entry> = {
        let cache = NSCache<NSString, Entry>()
        cache.countLimit = 600
        return cache
    }()

    static func blocks(_ thread: ThreadKey, item: UInt64, part: Int, text: String) -> [MarkdownBlock]? {
        guard let entry = entries.object(forKey: name(thread, item, part, text)), entry.text == text else { return nil }
        return entry.blocks
    }

    static func keep(_ blocks: [MarkdownBlock], _ thread: ThreadKey, item: UInt64, part: Int, text: String) {
        entries.setObject(Entry(text: text, blocks: blocks), forKey: name(thread, item, part, text))
    }

    private static func name(_ thread: ThreadKey, _ item: UInt64, _ part: Int, _ text: String) -> NSString {
        "\(thread.host) \(thread.thread) \(item) \(part) \(text.utf8.count)" as NSString
    }
}
