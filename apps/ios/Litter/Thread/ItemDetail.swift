import SwiftUI

struct ItemDetail: View {
    let store: Store
    let thread: ThreadModel
    let model: ItemModel
    @State private var full = Loading<ItemText>.waiting

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Design.Space.large) {
                    if let call = ToolCall(model.item) {
                        ToolDetail(thread: thread, call: call, full: text)
                    }
                    if needsMore {
                        progress
                    }
                    if let diff = text?.diff {
                        PatchView(patch: diff)
                    }
                }
                .padding(Design.Space.large)
                .readingColumn()
            }
            .navigationTitle(ToolCall(model.item)?.name ?? "Changes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { CloseButton() }
        }
        .presentationDetents([.medium, .large])
        .task(id: Moment(needsMore: needsMore, isLive: thread.isLive, isRunning: isRunning)) { await load() }
    }

    private struct Moment: Equatable {
        let needsMore: Bool
        let isLive: Bool
        let isRunning: Bool
    }

    private var text: ItemText? {
        if case .ready(let text) = full { text } else { nil }
    }

    private var isRunning: Bool { ToolCall(model.item)?.isRunning ?? false }

    private var needsMore: Bool {
        guard let call = ToolCall(model.item) else { return true }
        return call.isClipped || call.file != nil
    }

    @ViewBuilder private var progress: some View {
        switch full {
        case .waiting:
            WaitingLine(text: thread.isLive ? "Loading the full text\u{2026}" : "The full text loads once connected.")
        case .failed(let message):
            FailureLine(message: message) {
                Task { await load() }
            }
        case .ready:
            EmptyView()
        }
    }

    private func load() async {
        guard needsMore, thread.isLive, let index = thread.index(of: model) else { return }
        do {
            full = .ready(try await store.text(of: index, in: thread.key))
        } catch is CancellationError {
            return
        } catch {
            full = .failed(error.localizedDescription)
        }
    }
}

private struct ToolDetail: View {
    let thread: ThreadModel
    let call: ToolCall
    let full: ItemText?

    var body: some View {
        VStack(alignment: .leading, spacing: Design.Space.large) {
            heading
            section("Arguments", full?.arguments ?? call.arguments.text)
            if !call.pictures.isEmpty {
                PictureStrip(thread: thread, pictures: call.pictures)
            }
            section("Output", call.isRunning ? call.output.text : full?.output ?? call.output.text)
        }
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: Design.Space.tight) {
            Text(verbatim: call.title)
                .font(Design.Face.body)
                .textSelection(.enabled)
            HStack(spacing: Design.Space.small) {
                if let mark = call.state.mark {
                    Label(mark.title, systemImage: mark.symbol)
                        .foregroundStyle(mark.color)
                }
                if let time {
                    Text(verbatim: time)
                        .foregroundStyle(.secondary)
                }
            }
            .font(Design.Face.caption)
        }
    }

    private var time: String? {
        guard let start = call.startedAt, let end = call.endedAt, end >= start else { return nil }
        return Format.duration(milliseconds: UInt64(end - start))
    }

    @ViewBuilder private func section(_ title: String, _ text: String) -> some View {
        if !text.isEmpty {
            VStack(alignment: .leading, spacing: Design.Space.tight) {
                HStack {
                    Text(verbatim: title)
                        .font(Design.Face.caption.bold())
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Copy", systemImage: "doc.on.doc") { UIPasteboard.general.string = text }
                        .font(Design.Face.caption)
                        .frame(minHeight: Design.Size.touch)
                        .accessibilityLabel("Copy \(title)")
                }
                LongText(text: text)
                    .padding(Design.Space.medium)
                    .background(Design.surface, in: .rect(cornerRadius: Design.Size.cardRadius))
            }
        }
    }
}
