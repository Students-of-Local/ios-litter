import Foundation
import Observation

struct AnswerContent: Equatable {
    var parts: [AnswerPart]
    var isStreaming: Bool
    var error: String?
    var files: [FileStat]
}

@MainActor
@Observable
final class ItemModel: Identifiable {
    let id: UInt64
    private(set) var item: Item
    private(set) var answer: AnswerContent?
    var openThoughts: Set<Int> = []
    var isOpen = false

    @ObservationIgnored private let thread: ThreadKey
    @ObservationIgnored private var streams: [Int: MarkdownStream] = [:]
    @ObservationIgnored private var parser: Task<Void, Never>?
    @ObservationIgnored private var isWanted = false

    init(_ item: Item, thread: ThreadKey) {
        id = item.id
        self.item = item
        self.thread = thread
    }

    func take(_ next: Item) {
        guard next != item else { return }
        item = next
        if isWanted {
            readAnswer()
        }
    }

    func appear() {
        guard !isWanted else { return }
        isWanted = true
        readAnswer()
    }

    func prepare() async {
        appear()
        await parser?.value
    }

    private func readAnswer() {
        guard case .assistant(let blocks, let streaming, let error, let files) = item.kind else {
            if answer != nil { answer = nil }
            return
        }
        guard parser == nil else { return }
        if !streaming, let parts = cached(blocks) {
            answer = AnswerContent(parts: parts, isStreaming: false, error: error, files: files)
            return
        }
        if answer == nil {
            answer = AnswerContent(parts: blocks.map(Self.unparsed), isStreaming: streaming, error: error, files: files)
        }
        parser = Task {
            await parse()
            parser = nil
        }
    }

    private func parse() async {
        var parsed: Item?
        while parsed != item {
            let source = item
            guard case .assistant(let blocks, let streaming, let error, let files) = source.kind else { return }
            let result = await AnswerWork.run(AnswerWork(blocks: blocks, streaming: streaming, streams: streams))
            streams = result.streams
            let next = AnswerContent(parts: result.parts, isStreaming: streaming, error: error, files: files)
            if answer != next {
                answer = next
            }
            if !streaming {
                keep(result.parts, of: blocks)
            }
            parsed = source
        }
    }

    private func cached(_ blocks: [Block]) -> [AnswerPart]? {
        var parts: [AnswerPart] = []
        for (index, block) in blocks.enumerated() {
            switch block {
            case .thinking(let text):
                parts.append(.thinking(text))
            case .text(let text):
                guard let known = MarkdownCache.blocks(thread, item: id, part: index, text: text) else { return nil }
                parts.append(.text(known))
            }
        }
        return parts
    }

    private func keep(_ parts: [AnswerPart], of blocks: [Block]) {
        for (index, pair) in zip(parts, blocks).enumerated() {
            if case (.text(let parsed), .text(let text)) = pair {
                MarkdownCache.keep(parsed, thread, item: id, part: index, text: text)
            }
        }
    }

    private static func unparsed(_ block: Block) -> AnswerPart {
        switch block {
        case .thinking(let text): .thinking(text)
        case .text(let text): .text([.plain(text)])
        }
    }
}

@MainActor
@Observable
final class ToolGroup: Identifiable {
    let id: UInt64
    fileprivate(set) var tools: [ItemModel]
    var isOpen = false

    init(_ tools: [ItemModel], id: UInt64) {
        self.id = id
        self.tools = tools
    }

    func take(_ next: [ItemModel]) {
        if tools.map(\.id) != next.map(\.id) {
            tools = next
        }
    }
}
