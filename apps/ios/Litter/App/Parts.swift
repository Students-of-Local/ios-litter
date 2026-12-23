import SwiftUI

enum Loading<Value> {
    case waiting
    case ready(Value)
    case failed(String)
}

struct CloseButton: ToolbarContent {
    var body: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            CloseAction()
        }
    }
}

private struct CloseAction: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Button("Close", systemImage: "xmark") { dismiss() }
    }
}

struct WaitingLine: View {
    var text = "Loading\u{2026}"

    var body: some View {
        Text(verbatim: text)
            .font(Design.Face.detail)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, minHeight: Design.Size.touch, alignment: .leading)
    }
}

struct FailureLine: View {
    let message: String
    var retry: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: Design.Space.tight) {
            MessageLine(text: message, symbol: Level.error.symbol, color: Level.error.color)
            if let retry {
                Button("Try Again", action: retry)
                    .frame(minHeight: Design.Size.touch)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct LongText: View {
    let text: String
    @State private var pieces: [String]?

    private nonisolated static let linesPerPiece = 80

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(Array((pieces ?? [String(text.prefix(4_000))]).enumerated()), id: \.offset) { _, piece in
                Text(verbatim: piece)
                    .font(Design.Face.code)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .task(id: text) { pieces = await Self.cut(text) }
    }

    @concurrent
    private static func cut(_ text: String) async -> [String] {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        return stride(from: 0, to: lines.count, by: linesPerPiece).map { start in
            lines[start..<min(start + linesPerPiece, lines.count)].joined(separator: "\n")
        }
    }
}

struct MarkdownText: View {
    let text: String
    @State private var blocks: [MarkdownBlock]?

    var body: some View {
        MarkdownView(blocks: blocks ?? [.plain(text)])
            .task(id: text) { blocks = await Self.parse(text) }
    }

    @concurrent
    private static func parse(_ text: String) async -> [MarkdownBlock] {
        MarkdownParser.parse(text)
    }
}
