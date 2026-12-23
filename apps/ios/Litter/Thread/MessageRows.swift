import SwiftUI

private struct Bubble<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        HStack(spacing: 0) {
            Spacer(minLength: Design.Space.wide * 2)
            VStack(alignment: .trailing, spacing: Design.Space.small) {
                content
            }
        }
    }
}

private struct BubbleText: View {
    let text: String

    var body: some View {
        if !text.isEmpty {
            Text(verbatim: text)
                .font(Design.Face.body)
                .padding(.horizontal, Design.Space.medium)
                .padding(.vertical, Design.Space.small)
                .background(Design.fill, in: .rect(cornerRadius: Design.Size.bubbleRadius))
                .contextMenu {
                    Button("Copy", systemImage: "doc.on.doc") { UIPasteboard.general.string = text }
                }
        }
    }
}

struct UserRow: View {
    let thread: ThreadModel
    let text: String
    let pictures: [PictureRequest]

    var body: some View {
        Bubble {
            if !pictures.isEmpty {
                PictureStrip(thread: thread, pictures: pictures)
            }
            BubbleText(text: text)
        }
    }
}

struct OutboundRow: View {
    let thread: ThreadModel
    let message: Outbound

    var body: some View {
        Bubble {
            BubbleText(text: message.text)
                .opacity(0.6)
            if message.images > 0 {
                Text(verbatim: Format.count(Int(message.images), "photo"))
                    .font(Design.Face.caption)
                    .foregroundStyle(.secondary)
            }
            if let error = message.error {
                failure(error)
            } else {
                Label("Sending", systemImage: "clock")
                    .font(Design.Face.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func failure(_ error: String) -> some View {
        VStack(alignment: .trailing, spacing: 0) {
            MessageLine(text: "Not sent. \(error)", symbol: Level.error.symbol, color: Level.error.color)
            HStack(spacing: Design.Space.large) {
                Button("Discard", role: .destructive) { thread.discard(message) }
                    .frame(minHeight: Design.Size.touch)
                Button("Retry") { thread.retry(message) }
                    .frame(minHeight: Design.Size.touch)
            }
            .font(Design.Face.detail)
        }
    }
}

struct AnswerRow: View {
    let thread: ThreadModel
    let model: ItemModel

    var body: some View {
        if let answer = model.answer {
            VStack(alignment: .leading, spacing: Design.Space.medium) {
                ForEach(Array(answer.parts.enumerated()), id: \.offset) { index, part in
                    AnswerPartView(
                        thread: thread,
                        model: model,
                        index: index,
                        part: part,
                        isGrowing: answer.isStreaming && index == answer.parts.count - 1
                    )
                }
                if let error = answer.error {
                    FailureLine(message: error)
                }
                if !answer.files.isEmpty {
                    ChangedFiles(files: answer.files) { thread.sheet = .item(model) }
                }
            }
        }
    }
}

private struct AnswerPartView: View {
    let thread: ThreadModel
    let model: ItemModel
    let index: Int
    let part: AnswerPart
    let isGrowing: Bool

    var body: some View {
        switch part {
        case .text(let blocks):
            MarkdownView(blocks: blocks)
        case .thinking(let text):
            let isOpen = model.openThoughts.contains(index)
            VStack(alignment: .leading, spacing: 0) {
                FoldButton(title: isGrowing ? "Thinking\u{2026}" : "Thought", isOpen: isOpen) {
                    thread.toggleThought(index, of: model)
                }
                if isOpen {
                    Text(verbatim: text)
                        .font(Design.Face.detail)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
            }
        }
    }
}

private struct ChangedFiles: View {
    let files: [FileStat]
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: Design.Space.tight) {
                Text(verbatim: "\(Format.count(files.count, "file")) changed")
                    .font(Design.Face.detail.bold())
                ForEach(files, id: \.self) { file in
                    HStack(spacing: Design.Space.small) {
                        Text(verbatim: file.path)
                            .font(Design.Face.code)
                            .lineLimit(1)
                            .truncationMode(.head)
                        Spacer(minLength: Design.Space.small)
                        LineCounts(additions: file.additions, deletions: file.deletions)
                    }
                }
            }
            .padding(Design.Space.medium)
            .frame(maxWidth: .infinity, minHeight: Design.Size.touch, alignment: .leading)
            .background(Design.surface, in: .rect(cornerRadius: Design.Size.cardRadius))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Shows the changes")
    }
}
