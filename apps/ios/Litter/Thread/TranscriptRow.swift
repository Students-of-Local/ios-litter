import SwiftUI

struct TranscriptRow: View {
    let thread: ThreadModel
    let row: RowID

    var body: some View {
        content
            .padding(.horizontal, Design.Space.large)
            .padding(.vertical, Design.Space.small)
            .readingColumn()
    }

    @ViewBuilder private var content: some View {
        switch row {
        case .older:
            OlderRow(thread: thread)
        case .item(let id):
            if let model = thread.item(id) {
                ItemRow(thread: thread, model: model)
            }
        case .tools(let id):
            if let group = thread.groups[id] {
                ToolGroupRow(thread: thread, group: group)
            }
        case .outbound(let id):
            if let message = thread.outbound.first(where: { $0.id == id }) {
                OutboundRow(thread: thread, message: message)
            }
        }
    }
}

private struct OlderRow: View {
    let thread: ThreadModel

    var body: some View {
        WaitingLine(text: thread.older == .offline ? "Older messages load once connected." : "Loading older messages\u{2026}")
            .task(id: Moment(first: thread.first, isLive: thread.isLive)) { thread.loadOlder() }
    }

    private struct Moment: Equatable {
        let first: UInt64
        let isLive: Bool
    }
}

private struct ItemRow: View {
    let thread: ThreadModel
    let model: ItemModel

    var body: some View {
        switch model.item.kind {
        case .user(let text, let images, let entry, let thumbnails):
            UserRow(
                thread: thread,
                text: text,
                pictures: PictureRequest.list(count: images, thumbnails: thumbnails) { index in
                    entry.map { .message(entry: $0, index: index) }
                }
            )
        case .assistant:
            AnswerRow(thread: thread, model: model)
        case .tool:
            ToolLine(thread: thread, model: model)
        case .turn(let durationMs, let tools, _):
            TurnRow(milliseconds: durationMs, tools: tools)
        case .notice(let level, let text):
            MessageLine(text: text, symbol: level.symbol, color: level.color)
        case .compaction(let summary, let tokensBefore):
            CompactionRow(thread: thread, model: model, summary: summary, tokens: tokensBefore)
        case .report(let ran, let unknown, let text):
            ReportRow(thread: thread, model: model, ran: ran, unknown: unknown, text: text)
        }
    }
}

struct FoldButton: View {
    let title: String
    var symbol: String?
    let isOpen: Bool
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: Design.Space.small) {
                if let symbol {
                    Image(systemName: symbol)
                        .frame(width: Design.Size.mark)
                        .accessibilityHidden(true)
                }
                Text(verbatim: title)
                    .multilineTextAlignment(.leading)
                Image(systemName: isOpen ? "chevron.down" : "chevron.right")
                    .imageScale(.small)
                    .accessibilityHidden(true)
            }
            .font(Design.Face.detail)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, minHeight: Design.Size.touch, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(isOpen ? "Expanded" : "Collapsed")
    }
}

private struct TurnRow: View {
    let milliseconds: UInt64
    let tools: UInt32

    var body: some View {
        let time = Format.duration(milliseconds: milliseconds)
        Text(verbatim: "Worked for \(time) \u{00B7} \(Format.count(Int(tools), "tool call"))")
            .font(Design.Face.caption)
            .foregroundStyle(.secondary)
    }
}

private struct CompactionRow: View {
    let thread: ThreadModel
    let model: ItemModel
    let summary: String
    let tokens: UInt64

    var body: some View {
        VStack(alignment: .leading, spacing: Design.Space.small) {
            FoldButton(
                title: "Context compacted from \(Format.tokens(tokens)) tokens",
                symbol: "arrow.down.right.and.arrow.up.left",
                isOpen: model.isOpen
            ) {
                thread.toggle(model)
            }
            if model.isOpen {
                MarkdownText(text: summary)
            }
        }
    }
}

private struct ReportRow: View {
    let thread: ThreadModel
    let model: ItemModel
    let ran: [String]
    let unknown: [String]
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: Design.Space.small) {
            FoldButton(title: "Run report", symbol: "list.bullet.clipboard", isOpen: model.isOpen) {
                thread.toggle(model)
            }
            if model.isOpen {
                lines("Ran", ran)
                lines("Outcome unknown", unknown)
                Text(verbatim: text)
                    .font(Design.Face.code)
                    .textSelection(.enabled)
            }
        }
    }

    @ViewBuilder private func lines(_ title: String, _ lines: [String]) -> some View {
        if !lines.isEmpty {
            Text(verbatim: title)
                .font(Design.Face.caption.bold())
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                Text(verbatim: line)
                    .font(Design.Face.detail)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
