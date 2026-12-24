import SwiftUI

struct ToolGroupRow: View {
    let thread: ThreadModel
    let group: ToolGroup

    var body: some View {
        if tools.count == 1, let only = tools.first {
            ToolLine(thread: thread, model: only)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                heading
                if isOpen {
                    ForEach(tools) { tool in
                        ToolLine(thread: thread, model: tool)
                    }
                }
            }
        }
    }

    private var tools: [ItemModel] { group.tools.compactMap { thread.item($0) } }

    private var isOpen: Bool { thread.openGroups.contains(group.id) }

    private var heading: some View {
        let calls = tools.compactMap { ToolCall($0.item) }
        let failures = calls.filter { $0.state == .failed }.count
        return HStack(spacing: Design.Space.small) {
            FoldButton(title: ToolSummary.text(calls), symbol: "wrench", isOpen: isOpen) {
                thread.toggle(group)
            }
            if calls.contains(where: \.isRunning) {
                ToolMark(state: .running)
            }
            if failures > 0 {
                Label("\(failures) failed", systemImage: "xmark")
                    .font(Design.Face.caption)
                    .foregroundStyle(Design.bad)
            }
        }
    }
}

struct ToolLine: View {
    let thread: ThreadModel
    let model: ItemModel

    var body: some View {
        if let call = ToolCall(model.item) {
            Button {
                thread.sheet = .item(model)
            } label: {
                label(call)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Shows the details")
        }
    }

    private func label(_ call: ToolCall) -> some View {
        HStack(spacing: Design.Space.small) {
            Image(systemName: call.kind.symbol)
                .frame(width: Design.Size.mark)
                .accessibilityHidden(true)
            Text(verbatim: call.title)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: Design.Space.small)
            if let file = call.file {
                LineCounts(additions: file.additions, deletions: file.deletions)
            }
            if call.images > 0 {
                Image(systemName: "photo")
                    .accessibilityLabel(Format.count(Int(call.images), "image"))
            }
            ToolMark(state: call.state)
        }
        .font(Design.Face.detail)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, minHeight: Design.Size.touch, alignment: .leading)
        .contentShape(Rectangle())
    }
}

struct ToolMark: View {
    let state: ToolState

    var body: some View {
        if let mark = state.mark {
            Image(systemName: mark.symbol)
                .font(Design.Face.caption)
                .foregroundStyle(mark.color)
                .accessibilityLabel(mark.title)
        }
    }
}
