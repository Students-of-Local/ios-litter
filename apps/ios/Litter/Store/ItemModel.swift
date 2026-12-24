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

    init(_ item: Item, thread: ThreadKey) {
        id = item.id
        self.item = item
        self.thread = thread
    }

    func take(_ next: Item) {
        guard next != item else { return }
        item = next
        if answer != nil {
            readAnswer()
        }
    }

    func appear() {
        if answer == nil {
            readAnswer()
        }
    }

    func prepare() async {
        appear()
        await parser?.value
    }

    private func readAnswer() {
        guard parser == nil, case .assistant(let blocks, let streaming, let error, let files) = item.kind else { return }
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
        let parts = blocks.enumerated().compactMap { index, block -> AnswerPart? in
            switch block {
            case .thinking(let text): .thinking(text)
            case .text(let text): MarkdownCache.blocks(thread, item: id, part: index, text: text).map(AnswerPart.text)
            }
        }
        return parts.count == blocks.count ? parts : nil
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
