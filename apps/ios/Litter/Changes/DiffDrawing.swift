import SwiftUI

enum DiffSource: Equatable, Sendable {
    case file(DiffFile)
    case patch(String)
}

enum DiffRow: Equatable, Sendable {
    case header(String)
    case line(DiffLine)

    static func rows(of source: DiffSource) -> [DiffRow] {
        switch source {
        case .file(let file):
            file.hunks.flatMap { hunk in
                [DiffRow.header(hunk.header)] + hunk.lines.map(DiffRow.line)
            }
        case .patch(let patch):
            patch.split(separator: "\n", omittingEmptySubsequences: false).map { line in
                row(ofPatchLine: line)
            }
        }
    }

    private static func row(ofPatchLine line: Substring) -> DiffRow {
        let isHeader = ["@@", "+++", "---"].contains { line.hasPrefix($0) }
        guard !isHeader, let sign = line.first, let kind = kind(of: sign) else { return .header(String(line)) }
        let body = line.dropFirst()
        guard let bar = body.firstIndex(of: "|"),
              let number = UInt32(body[..<bar].drop { $0 == " " }) else {
            return .line(DiffLine(kind: kind, old: nil, new: nil, text: String(body)))
        }
        return .line(DiffLine(
            kind: kind,
            old: kind == .added ? nil : number,
            new: kind == .added ? number : nil,
            text: String(body[body.index(after: bar)...])
        ))
    }

    private static func kind(of sign: Character) -> DiffKind? {
        switch sign {
        case "+": .added
        case "-": .removed
        case " ": .context
        default: nil
        }
    }
}

struct DiffDrawing: Sendable {
    let pieces: [AttributedString]
    let hiddenRows: Int

    private typealias Foreground = AttributeScopes.SwiftUIAttributes.ForegroundColorAttribute
    private typealias Background = AttributeScopes.SwiftUIAttributes.BackgroundColorAttribute

    private static let limit = 1_000
    private static let rowsPerPiece = 100
    private static let widestPadding = 200

    @concurrent
    static func draw(_ source: DiffSource, all: Bool) async -> DiffDrawing {
        let rows = DiffRow.rows(of: source)
        let shown = all ? rows[...] : rows.prefix(limit)
        let digits = shown.map(largestNumber).max().map { String($0).count } ?? 1
        let texts = shown.map { plain($0, digits: digits) }
        let width = min(texts.map(\.count).max() ?? 0, widestPadding)
        let pieces = stride(from: 0, to: texts.count, by: rowsPerPiece).map { start in
            var piece = AttributedString()
            let end = min(start + rowsPerPiece, texts.count)
            for index in start..<end {
                let text = texts[index].padding(to: width) + (index + 1 < end ? "\n" : "")
                piece += colored(text, as: shown[shown.startIndex + index])
            }
            return piece
        }
        return DiffDrawing(pieces: pieces, hiddenRows: rows.count - shown.count)
    }

    private static func largestNumber(_ row: DiffRow) -> UInt32 {
        guard case .line(let line) = row else { return 0 }
        return max(line.old ?? 0, line.new ?? 0)
    }

    private static func plain(_ row: DiffRow, digits: Int) -> String {
        switch row {
        case .header(let text):
            return text
        case .line(let line):
            let text = line.text.replacingOccurrences(of: "\t", with: "    ")
            return "\(number(line.old, digits)) \(number(line.new, digits)) \(line.kind.sign) \(text)"
        }
    }

    private static func number(_ number: UInt32?, _ digits: Int) -> String {
        let text = number.map { String($0) } ?? ""
        return String(repeating: " ", count: max(0, digits - text.count)) + text
    }

    private static func colored(_ text: String, as row: DiffRow) -> AttributedString {
        var piece = AttributedString(text)
        switch row {
        case .header:
            piece[Foreground.self] = Color.secondary
        case .line(let line):
            switch line.kind {
            case .context: break
            case .added: piece[Background.self] = Design.addedSurface
            case .removed: piece[Background.self] = Design.removedSurface
            }
        }
        return piece
    }
}

private extension String {
    func padding(to width: Int) -> String {
        self + String(repeating: " ", count: Swift.max(0, width - count))
    }
}

private extension DiffKind {
    var sign: String {
        switch self {
        case .context: " "
        case .added: "+"
        case .removed: "-"
        }
    }
}

struct DiffView: View {
    let source: DiffSource
    @State private var drawing: DiffDrawing?
    @State private var showsAll = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView(.horizontal) {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array((drawing?.pieces ?? []).enumerated()), id: \.offset) { _, piece in
                        Text(piece)
                            .font(Design.Face.code)
                            .textSelection(.enabled)
                            .fixedSize()
                    }
                }
                .padding(.vertical, Design.Space.small)
            }
            if let hidden = drawing?.hiddenRows, hidden > 0 {
                Button("Show \(hidden) more lines") { showsAll = true }
                    .font(Design.Face.detail)
                    .frame(minHeight: Design.Size.touch)
            }
        }
        .task(id: Moment(source: source, all: showsAll)) {
            drawing = await DiffDrawing.draw(source, all: showsAll)
        }
    }

    private struct Moment: Equatable {
        let source: DiffSource
        let all: Bool
    }
}

struct PatchView: View {
    let patch: String

    var body: some View {
        DiffView(source: .patch(patch))
            .padding(.horizontal, Design.Space.small)
            .background(Design.surface, in: .rect(cornerRadius: Design.Size.cardRadius))
    }
}
