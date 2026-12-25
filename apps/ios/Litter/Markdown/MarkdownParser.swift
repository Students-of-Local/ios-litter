import Foundation

struct MarkdownBlock: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case paragraph(AttributedString, depth: Int, marker: String?, quote: Int)
        case heading(Int, AttributedString)
        case code(language: String?, text: String)
        case rule
        case table([[AttributedString]])
    }

    let kind: Kind
    let isTight: Bool

    static func plain(_ text: String) -> MarkdownBlock {
        MarkdownBlock(kind: .paragraph(AttributedString(text), depth: 0, marker: nil, quote: 0), isTight: false)
    }
}

enum MarkdownParser {
    private typealias Intent = AttributeScopes.FoundationAttributes.PresentationIntentAttribute
    private typealias Inline = AttributeScopes.FoundationAttributes.InlinePresentationIntentAttribute

    static func parse(_ text: String) -> [MarkdownBlock] {
        let options = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .full,
            failurePolicy: .returnPartiallyParsedIfPossible
        )
        guard let parsed = try? AttributedString(markdown: text, options: options) else {
            return [.plain(text)]
        }
        let runs = parsed.runs.map { run in
            Run(range: run.range, breakText: run[Inline.self]?.breakText, components: run[Intent.self]?.components ?? [])
        }
        return blocks(runs.grouped { $0.leaf == $1.leaf }.map { Leaf(source: parsed, runs: $0) })
    }

    private static func blocks(_ leaves: [Leaf]) -> [MarkdownBlock] {
        let marked = Dictionary(
            leaves.indices.compactMap { index in leaves[index].item.map { ($0, index) } },
            uniquingKeysWith: { first, _ in first }
        )
        return leaves.indices.map { index in
            let leaf = leaves[index]
            return MarkdownBlock(
                kind: leaf.kind(isMarked: leaf.item.map { marked[$0] == index } ?? false),
                isTight: index > 0 && leaf.isListed && leaves[index - 1].isListed
            )
        }
    }
}

private struct Run {
    let range: Range<AttributedString.Index>
    let breakText: String?
    let components: [PresentationIntent.IntentType]
    let block: Int
    let leaf: Int

    init(range: Range<AttributedString.Index>, breakText: String?, components: [PresentationIntent.IntentType]) {
        self.range = range
        self.breakText = breakText
        self.components = components
        block = components.first?.identity ?? -1
        leaf = (components.first?.isCell ?? false ? components.first(where: \.isTable)?.identity : nil) ?? block
    }

    var row: Int {
        guard components.count > 1, case .tableRow(let row) = components[1].kind else { return 0 }
        return row
    }

    var column: Int? {
        guard case .tableCell(let column) = components.first?.kind else { return nil }
        return column
    }
}

private struct Leaf {
    enum Shape {
        case paragraph
        case heading(Int)
        case code(String?)
        case rule
        case table
    }

    let source: AttributedString
    let runs: ArraySlice<Run>
    let shape: Shape
    let depth: Int
    let item: Int?

    init(source: AttributedString, runs: ArraySlice<Run>) {
        self.source = source
        self.runs = runs
        let components = runs[runs.startIndex].components
        shape = Self.shape(components)
        guard case .paragraph = shape else {
            (depth, item) = (0, nil)
            return
        }
        depth = components.count(where: \.isList)
        item = components.count > 2 && components[1].isItem ? components[1].identity : nil
    }

    var isListed: Bool { depth > 0 }

    func kind(isMarked: Bool) -> MarkdownBlock.Kind {
        switch shape {
        case .paragraph: .paragraph(text(runs), depth: depth, marker: isMarked ? marker : nil, quote: quote)
        case .heading(let level): .heading(level, text(runs))
        case .code(let language): .code(language: language, text: code)
        case .rule: .rule
        case .table: .table(rows)
        }
    }

    private static func shape(_ components: [PresentationIntent.IntentType]) -> Shape {
        switch components.first?.kind {
        case .header(let level): .heading(level)
        case .codeBlock(let language): .code(language)
        case .thematicBreak: .rule
        case .tableCell: .table
        default: .paragraph
        }
    }

    private var components: [PresentationIntent.IntentType] { runs[runs.startIndex].components }

    private var quote: Int { components.count(where: \.isQuote) }

    private var marker: String? {
        guard case .listItem(let ordinal) = components[1].kind else { return nil }
        if case .orderedList = components[2].kind { return "\(ordinal)." }
        return depth.isMultiple(of: 2) ? "\u{25E6}" : "\u{2022}"
    }

    private var code: String {
        let text = String(source.characters[Self.range(runs)])
        return text.lastIndex { $0 != "\n" }.map { String(text[...$0]) } ?? ""
    }

    private var rows: [[AttributedString]] {
        runs.grouped { $0.block == $1.block }.reduce(into: []) { rows, cell in
            let (row, column) = (cell[cell.startIndex].row, cell[cell.startIndex].column ?? 0)
            rows.append(contentsOf: repeatElement([], count: max(0, row + 1 - rows.count)))
            rows[row].append(contentsOf: repeatElement(AttributedString(), count: max(0, column - rows[row].count)))
            rows[row].append(text(cell))
        }
    }

    private func text(_ runs: ArraySlice<Run>) -> AttributedString {
        guard runs.contains(where: { $0.breakText != nil }) else { return AttributedString(source[Self.range(runs)]) }
        let pieces = runs.grouped { $0.breakText == nil && $1.breakText == nil }.map { piece in
            piece[piece.startIndex].breakText.map { AttributedString($0) } ?? AttributedString(source[Self.range(piece)])
        }
        return pieces.dropFirst().reduce(into: pieces[0]) { $0 += $1 }
    }

    private static func range(_ runs: ArraySlice<Run>) -> Range<AttributedString.Index> {
        runs[runs.startIndex].range.lowerBound..<runs[runs.endIndex - 1].range.upperBound
    }
}

private extension InlinePresentationIntent {
    var breakText: String? { contains(.lineBreak) ? "\n" : contains(.softBreak) ? " " : nil }
}

private extension PresentationIntent.IntentType {
    var isTable: Bool {
        if case .table = kind { true } else { false }
    }

    var isQuote: Bool {
        if case .blockQuote = kind { true } else { false }
    }

    var isCell: Bool {
        if case .tableCell = kind { true } else { false }
    }

    var isItem: Bool {
        if case .listItem = kind { true } else { false }
    }

    var isList: Bool {
        switch kind {
        case .orderedList, .unorderedList: true
        default: false
        }
    }
}
