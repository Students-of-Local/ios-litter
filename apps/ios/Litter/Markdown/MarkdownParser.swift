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

struct MarkdownParser {
    private typealias Intent = AttributeScopes.FoundationAttributes.PresentationIntentAttribute
    private typealias Inline = AttributeScopes.FoundationAttributes.InlinePresentationIntentAttribute

    private struct Pending {
        let leaf: Int
        var kind: MarkdownBlock.Kind
        var list: Int?
        var cell: (row: Int, column: Int)?
    }

    private var blocks: [MarkdownBlock] = []
    private var pending: Pending?
    private var markedItems: Set<Int> = []
    private var previousList: Int?

    static func parse(_ text: String) -> [MarkdownBlock] {
        let options = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .full,
            failurePolicy: .returnPartiallyParsedIfPossible
        )
        guard let parsed = try? AttributedString(markdown: text, options: options) else {
            return [.plain(text)]
        }
        var parser = MarkdownParser()
        for run in parsed.runs {
            let fragment = fragment(AttributedString(parsed[run.range]), inline: run[Inline.self])
            parser.take(fragment, components: run[Intent.self]?.components ?? [])
        }
        parser.flush()
        return parser.blocks
    }

    private static func fragment(_ source: AttributedString, inline: InlinePresentationIntent?) -> AttributedString {
        guard let inline else { return source }
        if inline.contains(.lineBreak) { return AttributedString("\n") }
        if inline.contains(.softBreak) { return AttributedString(" ") }
        return source
    }

    private mutating func take(_ fragment: AttributedString, components: [PresentationIntent.IntentType]) {
        guard let leaf = components.first else {
            open(-1, .paragraph(fragment, depth: 0, marker: nil, quote: 0), or: fragment)
            return
        }
        if let table = components.first(where: Self.isTable) {
            takeCell(fragment, table: table.identity, components: components)
            return
        }
        switch leaf.kind {
        case .header(let level):
            open(leaf.identity, .heading(level, fragment), or: fragment)
        case .codeBlock(let language):
            open(leaf.identity, .code(language: language, text: String(fragment.characters)), or: fragment)
        case .thematicBreak:
            open(leaf.identity, .rule, or: fragment)
        default:
            takeParagraph(fragment, leaf: leaf.identity, components: components)
        }
    }

    private mutating func takeParagraph(
        _ fragment: AttributedString,
        leaf: Int,
        components: [PresentationIntent.IntentType]
    ) {
        if pending?.leaf == leaf {
            extend(fragment)
            return
        }
        let lists = components.filter(Self.isList)
        let quote = components.filter(Self.isQuote).count
        let marker = marker(components, depth: lists.count)
        open(leaf, .paragraph(fragment, depth: lists.count, marker: marker, quote: quote), or: fragment)
        pending?.list = lists.last?.identity
    }

    private mutating func marker(_ components: [PresentationIntent.IntentType], depth: Int) -> String? {
        guard components.count > 2, case .listItem(let ordinal) = components[1].kind else { return nil }
        guard markedItems.insert(components[1].identity).inserted else { return nil }
        if case .orderedList = components[2].kind { return "\(ordinal)." }
        return depth.isMultiple(of: 2) ? "\u{25E6}" : "\u{2022}"
    }

    private mutating func open(_ leaf: Int, _ kind: MarkdownBlock.Kind, or fragment: AttributedString) {
        if pending?.leaf == leaf {
            extend(fragment)
        } else {
            flush()
            pending = Pending(leaf: leaf, kind: kind)
        }
    }

    private mutating func extend(_ fragment: AttributedString) {
        guard let current = pending else { return }
        switch current.kind {
        case .paragraph(let content, let depth, let marker, let quote):
            pending?.kind = .paragraph(content + fragment, depth: depth, marker: marker, quote: quote)
        case .heading(let level, let content):
            pending?.kind = .heading(level, content + fragment)
        case .code(let language, let text):
            pending?.kind = .code(language: language, text: text + String(fragment.characters))
        case .rule, .table:
            break
        }
    }

    private mutating func takeCell(
        _ fragment: AttributedString,
        table: Int,
        components: [PresentationIntent.IntentType]
    ) {
        if pending?.leaf != table {
            flush()
            pending = Pending(leaf: table, kind: .table([]))
        }
        var row = 0
        var column = 0
        for component in components {
            switch component.kind {
            case .tableCell(let index): column = index
            case .tableRow(let index): row = index
            default: break
            }
        }
        guard let current = pending, case .table(var rows) = current.kind else { return }
        while rows.count <= row { rows.append([]) }
        while rows[row].count <= column { rows[row].append(AttributedString()) }
        rows[row][column] += fragment
        pending?.kind = .table(rows)
    }

    private mutating func flush() {
        guard let current = pending else { return }
        pending = nil
        let isTight = current.list != nil && previousList != nil
        previousList = current.list
        blocks.append(MarkdownBlock(kind: Self.trimmed(current.kind), isTight: isTight))
    }

    private static func trimmed(_ kind: MarkdownBlock.Kind) -> MarkdownBlock.Kind {
        guard case .code(let language, var text) = kind else { return kind }
        while text.hasSuffix("\n") { text.removeLast() }
        return .code(language: language, text: text)
    }

    private static func isTable(_ component: PresentationIntent.IntentType) -> Bool {
        if case .table = component.kind { true } else { false }
    }

    private static func isQuote(_ component: PresentationIntent.IntentType) -> Bool {
        if case .blockQuote = component.kind { true } else { false }
    }

    private static func isList(_ component: PresentationIntent.IntentType) -> Bool {
        switch component.kind {
        case .orderedList, .unorderedList: true
        default: false
        }
    }
}
