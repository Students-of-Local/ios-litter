import SwiftUI

struct MarkdownView: View {
    let blocks: [MarkdownBlock]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { index, block in
                MarkdownBlockView(block: block)
                    .padding(.top, index == 0 ? 0 : block.isTight ? Design.Space.tight : Design.Space.medium)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .environment(\.openURL, OpenURLAction(handler: Self.open))
    }

    private static func open(_ url: URL) -> OpenURLAction.Result {
        let known = ["http", "https", "mailto"]
        return known.contains(url.scheme?.lowercased() ?? "") ? .systemAction : .discarded
    }
}

private struct MarkdownBlockView: View {
    let block: MarkdownBlock

    var body: some View {
        switch block.kind {
        case .paragraph(let text, let depth, let marker, let quote):
            ParagraphView(text: text, depth: depth, marker: marker, quote: quote)
        case .heading(let level, let text):
            Text(text)
                .font(Design.Face.heading(level))
                .textSelection(.enabled)
                .accessibilityAddTraits(.isHeader)
        case .code(let language, let text):
            CodeView(language: language, text: text)
        case .rule:
            Divider()
        case .table(let rows):
            TableView(rows: rows)
        }
    }
}

private struct ParagraphView: View {
    let text: AttributedString
    let depth: Int
    let marker: String?
    let quote: Int

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Design.Space.small) {
            if depth > 0 {
                Text(verbatim: marker ?? "")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .frame(minWidth: Design.Space.large, alignment: .trailing)
            }
            Text(text)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(Design.Face.body)
        .foregroundStyle(quote > 0 ? .secondary : .primary)
        .padding(.leading, CGFloat(max(0, depth - 1)) * Design.Space.wide)
        .padding(.leading, CGFloat(quote) * Design.Space.medium)
        .overlay(alignment: .leading) {
            if quote > 0 {
                Rectangle()
                    .fill(Design.hairline)
                    .frame(width: Design.Space.hair)
            }
        }
    }
}

private struct CodeView: View {
    let language: String?
    let text: String
    @State private var copies = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(verbatim: language ?? "Code")
                    .font(Design.Face.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button(copies > 0 ? "Copied" : "Copy", systemImage: copies > 0 ? "checkmark" : "doc.on.doc", action: copy)
                    .font(Design.Face.caption)
                    .frame(minHeight: Design.Size.touch)
            }
            .padding(.horizontal, Design.Space.medium)
            Divider()
            ScrollView(.horizontal) {
                Text(verbatim: text)
                    .font(Design.Face.code)
                    .textSelection(.enabled)
                    .fixedSize()
                    .padding(Design.Space.medium)
            }
        }
        .background(Design.surface, in: .rect(cornerRadius: Design.Size.cardRadius))
        .task(id: copies) {
            guard copies > 0 else { return }
            try? await Task.sleep(for: .seconds(1.5))
            if !Task.isCancelled { copies = 0 }
        }
    }

    private func copy() {
        UIPasteboard.general.string = text
        copies += 1
    }
}

private struct TableView: View {
    let rows: [[AttributedString]]

    var body: some View {
        ScrollView(.horizontal) {
            Grid(alignment: .topLeading, horizontalSpacing: Design.Space.large, verticalSpacing: Design.Space.small) {
                ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                    GridRow {
                        ForEach(Array(row.enumerated()), id: \.offset) { _, cell in
                            WidthLimit(width: Design.Size.wideCell) {
                                Text(cell)
                                    .font(index == 0 ? Design.Face.detail.bold() : Design.Face.detail)
                                    .textSelection(.enabled)
                            }
                        }
                    }
                    if index == 0 {
                        Divider()
                    }
                }
            }
            .padding(Design.Space.medium)
        }
        .background(Design.surface, in: .rect(cornerRadius: Design.Size.cardRadius))
    }
}

private struct WidthLimit: Layout {
    let width: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let content = subviews.first else { return .zero }
        let ideal = content.sizeThatFits(.unspecified)
        return ideal.width <= width ? ideal : content.sizeThatFits(ProposedViewSize(width: width, height: nil))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}
