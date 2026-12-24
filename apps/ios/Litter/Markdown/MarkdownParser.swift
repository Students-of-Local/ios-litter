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
            Run(
                text: fragment(AttributedString(parsed[run.range]), inline: run[Inline.self]),
                components: run[Intent.self]?.components ?? []
            )
        }
        return blocks(runs.grouped { $0.leaf == $1.leaf }.map(Leaf.init))
    }

    private static func fragment(_ source: AttributedString, inline: InlinePresentationIntent?) -> AttributedString {
        guard let inline else { return source }
        if inline.contains(.lineBreak) { return AttributedString("\n") }
        if inline.contains(.softBreak) { return AttributedString(" ") }
        return source
    }

    private static func blocks(_ leaves: [Leaf]) -> [MarkdownBlock] {
        let marked = Dictionary(
            leaves.indices.compactMap { index in leaves[index].item.map { ($0, index) } },
            uniquingKeysWith: { first, _ in first }
        )
        return leaves.indices.map { index in
            let leaf = leaves[index]
            let isFirstInItem = leaf.item.map { marked[$0] == index } ?? false
            return MarkdownBlock(
                kind: leaf.kind(isMarked: isFirstInItem),
                isTight: index > 0 && leaf.isListed && leaves[index - 1].isListed
            )
        }
    }
}

private struct Run {
    let text: AttributedString
    let components: [PresentationIntent.IntentType]

    var leaf: Int { (components.first(where: \.isTable) ?? components.first)?.identity ?? -1 }

    var row: Int {
        components.compactMap { component -> Int? in
            if case .tableRow(let row) = component.kind { row } else { nil }
        }.last ?? 0
    }

    var column: Int {
        components.compactMap { component -> Int? in
            if case .tableCell(let column) = component.kind { column } else { nil }
        }.last ?? 0
    }
}

private struct Leaf {
    let runs: ArraySlice<Run>

    private var components: [PresentationIntent.IntentType] { runs.first?.components ?? [] }

    private var text: AttributedString { runs.map(\.text).joined() }

    private var depth: Int { components.filter(\.isList).count }

    private var isParagraph: Bool {
        guard !components.contains(where: \.isTable), let leaf = components.first else { return false }
        switch leaf.kind {
        case .header, .codeBlock, .thematicBreak: return false
        default: return true
        }
    }

    var isListed: Bool { isParagraph && depth > 0 }

    var item: Int? {
        guard isParagraph, components.count > 2, case .listItem = components[1].kind else { return nil }
        return components[1].identity
    }

    func kind(isMarked: Bool) -> MarkdownBlock.Kind {
        if components.contains(where: \.isTable) { return .table(rows) }
        switch components.first?.kind {
        case .header(let level):
            return .heading(level, text)
        case .codeBlock(let language):
            return .code(language: language, text: String(String(text.characters).reversed().drop { $0 == "\n" }.reversed()))
        case .thematicBreak:
            return .rule
        default:
            return .paragraph(
                text,
                depth: depth,
                marker: isMarked ? marker : nil,
                quote: components.filter(\.isQuote).count
            )
        }
    }

    private var marker: String? {
        guard components.count > 2, case .listItem(let ordinal) = components[1].kind else { return nil }
        if case .orderedList = components[2].kind { return "\(ordinal)." }
        return depth.isMultiple(of: 2) ? "\u{25E6}" : "\u{2022}"
    }

    private var rows: [[AttributedString]] {
        let rows = Dictionary(grouping: runs, by: \.row)
        return (0...(rows.keys.max() ?? 0)).map { row in
            let columns = Dictionary(grouping: rows[row] ?? [], by: \.column)
            return (0..<(columns.keys.max() ?? -1) + 1).map { (columns[$0] ?? []).map(\.text).joined() }
        }
    }
}

private extension PresentationIntent.IntentType {
    var isTable: Bool {
        if case .table = kind { true } else { false }
    }

    var isQuote: Bool {
        if case .blockQuote = kind { true } else { false }
    }

    var isList: Bool {
        switch kind {
        case .orderedList, .unorderedList: true
        default: false
        }
    }
}

private extension [AttributedString] {
    func joined() -> AttributedString {
        reduce(into: AttributedString()) { $0 += $1 }
    }
}
