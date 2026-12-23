import Foundation

struct MarkdownStream: Sendable {
    private var settledText = ""
    private var settledBlocks: [MarkdownBlock] = []

    mutating func blocks(for text: String) -> [MarkdownBlock] {
        if !text.hasPrefix(settledText) {
            self = MarkdownStream()
        }
        let from = text.utf8.index(text.startIndex, offsetBy: settledText.utf8.count)
        let rest = text[from...]
        guard let boundary = Self.lastBoundary(in: rest) else {
            return settledBlocks + MarkdownParser.parse(String(rest))
        }
        settledBlocks += MarkdownParser.parse(String(rest[..<boundary]))
        settledText = String(text[..<boundary])
        return settledBlocks + MarkdownParser.parse(String(rest[boundary...]))
    }

    private static func lastBoundary(in text: Substring) -> Substring.Index? {
        var boundary: Substring.Index?
        var fence: String?
        var afterBlank = false
        for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
            let body = line.drop { $0 == " " }
            if let mark = fence {
                if body.hasPrefix(mark) { fence = nil }
            } else {
                if afterBlank, startsBlock(line) { boundary = line.startIndex }
                fence = ["```", "~~~"].first { body.hasPrefix($0) }
            }
            afterBlank = body.isEmpty
        }
        return boundary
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
    var streams: [Int: MarkdownStream]

    @concurrent
    static func run(_ work: AnswerWork) async -> (parts: [AnswerPart], streams: [Int: MarkdownStream]) {
        var streams = work.streams
        var parts: [AnswerPart] = []
        for (index, block) in work.blocks.enumerated() {
            switch block {
            case .thinking(let text):
                parts.append(.thinking(text))
            case .text(let text):
                if work.streaming {
                    parts.append(.text(streams[index, default: MarkdownStream()].blocks(for: text)))
                } else {
                    parts.append(.text(MarkdownParser.parse(text)))
                }
            }
        }
        return (parts, work.streaming ? streams : [:])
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
