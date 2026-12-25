import Foundation
import Observation

enum RowID: Hashable, Sendable {
    case older
    case item(UInt64)
    case tools(UInt64)
    case outbound(String)
}

enum ThreadSheet: Identifiable {
    case item(ItemModel)
    case image(PictureRequest)
    case changes
    case agents
    case models

    var id: String {
        switch self {
        case .item(let model): "item \(model.id)"
        case .image(let request): "image \(request.hashValue)"
        case .changes: "changes"
        case .agents: "agents"
        case .models: "models"
        }
    }
}

struct Goal: Equatable {
    let number: Int
    let row: RowID
}

struct PictureRequest: Hashable, Identifiable {
    let source: ImageSource?
    let thumbnail: Data?

    var id: Self { self }
}

enum GitStep: Equatable {
    case commit
    case push
    case pull
    case openPull

    var progress: String {
        switch self {
        case .commit: "Committing\u{2026}"
        case .push: "Pushing\u{2026}"
        case .pull: "Pulling\u{2026}"
        case .openPull: "Opening the pull request\u{2026}"
        }
    }
}

enum GitRun: Equatable {
    case idle
    case running(GitStep, request: String)
    case failed(String)
}

enum Older: Equatable {
    case complete
    case offline
    case ready
    case asked

    init(first: UInt64, isLive: Bool) {
        self = first == 0 ? .complete : isLive ? .ready : .offline
    }
}

struct ToolGroup: Equatable {
    let id: UInt64
    let tools: [UInt64]
}

@MainActor
@Observable
final class ThreadModel {
    let key: ThreadKey
    let draft: Draft
    private(set) var rows: [RowID] = []
    private(set) var info: Thread?
    private(set) var queued: [Queued] = []
    private(set) var agents: [Agent] = []
    private(set) var git: Git?
    private(set) var outbound: [Outbound] = []
    private(set) var isLive = false
    private(set) var step: String?
    private(set) var gitRun = GitRun.idle
    private(set) var groups: [UInt64: ToolGroup] = [:]
    private(set) var openGroups: Set<UInt64> = []
    private(set) var first: UInt64 = 0
    private(set) var older = Older.complete
    private(set) var goal: Goal?
    var atEnd = true
    var sheet: ThreadSheet?

    @ObservationIgnored private let phone: Phone
    @ObservationIgnored private var items: [ItemModel] = []
    @ObservationIgnored private var known: [UInt64: ItemModel] = [:]
    @ObservationIgnored private var preparing: Task<Void, Never>?
    @ObservationIgnored var follow: (Bool) -> Void = { _ in }

    init(key: ThreadKey, phone: Phone, draft: Draft) {
        self.key = key
        self.phone = phone
        self.draft = draft
    }

    func item(_ id: UInt64) -> ItemModel? { known[id] }

    func index(of item: ItemModel) -> UInt64? {
        items.firstIndex { $0.id == item.id }.map { first + UInt64($0) }
    }

    func show(_ shown: Shown) {
        update(\.info, shown.info)
        update(\.queued, shown.queued)
        update(\.agents, shown.agents)
        if git != shown.git {
            git = shown.git
            if case .running = gitRun { gitRun = .idle }
        }
        update(\.outbound, shown.outbound)
        if isLive != shown.live {
            isLive = shown.live
            update(\.older, Older(first: first, isLive: isLive))
        }
    }

    func replace(first: UInt64, items next: [Item]) {
        items = next.map { model(for: $0) }
        known = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
        update(\.first, first)
        update(\.older, Older(first: first, isLive: isLive))
        prepareAnswers()
    }

    private func prepareAnswers() {
        preparing?.cancel()
        preparing = Task {
            for model in items.reversed() {
                if Task.isCancelled { return }
                await model.prepare()
            }
        }
    }

    func insert(_ item: Item, at index: UInt64) {
        guard let place = place(of: index), place <= items.count else { return }
        let model = model(for: item)
        items.insert(model, at: place)
        known[item.id] = model
    }

    func put(_ item: Item, at index: UInt64) {
        guard let place = place(of: index), place < items.count else { return }
        let model = items[place]
        guard model.id == item.id else {
            known[model.id] = nil
            items[place] = self.model(for: item)
            known[item.id] = items[place]
            return
        }
        model.take(item)
    }

    func arrange() {
        let runs = items.filter { !$0.item.kind.isBlank }.grouped { $0.item.kind.isTool && $1.item.kind.isTool }
        let entries = runs.compactMap { entry($0) }
        update(\.step, currentStep)
        update(\.groups, Dictionary(entries.compactMap { $0.group }.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last }))
        update(\.rows, (older == .complete ? [] : [.older]) + entries.map { $0.row } + outbound.map { RowID.outbound($0.id) })
    }

    private func entry(_ run: ArraySlice<ItemModel>) -> (row: RowID, group: ToolGroup?)? {
        guard let start = run.first else { return nil }
        guard start.item.kind.isTool else { return (.item(start.id), nil) }
        let tools = run.map(\.id)
        let group = ToolGroup(id: tools.first { groups[$0] != nil } ?? start.id, tools: tools)
        return (.tools(group.id), group)
    }

    func loadOlder() {
        guard older == .ready else { return }
        older = .asked
        phone.loadOlder()
    }

    func reach(_ index: UInt64) {
        guard let place = place(of: index), place < items.count else { return }
        goal = Goal(number: (goal?.number ?? 0) + 1, row: .item(items[place].id))
    }

    func jumpToEnd() {
        atEnd = true
        follow(true)
    }

    func toggle(_ model: ItemModel) {
        model.isOpen.toggle()
        hold(if: model.isOpen)
    }

    func toggle(_ group: ToolGroup) {
        openGroups.formSymmetricDifference([group.id])
        hold(if: openGroups.contains(group.id))
    }

    func toggleThought(_ part: Int, of model: ItemModel) {
        let opens = model.openThoughts.insert(part).inserted
        if !opens {
            model.openThoughts.remove(part)
        }
        hold(if: opens)
    }

    private func hold(if opens: Bool) {
        if opens {
            follow(false)
        }
    }

    func send(_ prompt: Prompt, _ delivery: Delivery) {
        _ = phone.send(host: key.host, thread: key.thread, prompt: prompt, delivery: delivery)
        jumpToEnd()
    }

    func act(_ action: Action) {
        _ = phone.act(host: key.host, action: action)
    }

    func stop() {
        act(.stop(thread: key.thread))
    }

    func retry(_ message: Outbound) {
        phone.retry(request: message.id)
    }

    func discard(_ message: Outbound) {
        phone.discard(request: message.id)
    }

    func run(_ step: GitStep, _ action: Action) {
        gitRun = .running(step, request: phone.act(host: key.host, action: action))
    }

    @discardableResult
    func gitEnded(_ request: String, _ next: GitRun) -> Bool {
        guard case .running(_, request: request) = gitRun else { return false }
        gitRun = next
        return true
    }

    private func update<Value: Equatable>(_ path: ReferenceWritableKeyPath<ThreadModel, Value>, _ value: Value) {
        if self[keyPath: path] != value {
            self[keyPath: path] = value
        }
    }

    private func place(of index: UInt64) -> Int? {
        index >= first ? Int(exactly: index - first) : nil
    }

    private func model(for item: Item) -> ItemModel {
        if let model = known[item.id] {
            model.take(item)
            return model
        }
        return ItemModel(item, thread: key)
    }

    private var currentStep: String? {
        guard let last = items.last else { return nil }
        switch last.item.kind {
        case .tool:
            return ToolCall(last.item).flatMap { $0.isRunning ? $0.title : nil }
        case .assistant(let blocks, let streaming, _, _):
            guard streaming, let block = blocks.last else { return nil }
            if case .thinking = block { return "Thinking" }
            return "Writing"
        case .user, .turn, .notice, .compaction, .report:
            return nil
        }
    }
}

private extension ItemKind {
    var isTool: Bool {
        if case .tool = self { true } else { false }
    }

    var isBlank: Bool {
        guard case .assistant(let blocks, _, let error, let files) = self else { return false }
        return error == nil && files.isEmpty && blocks.allSatisfy(\.isBlank)
    }
}

private extension Block {
    var isBlank: Bool {
        switch self {
        case .text(let text), .thinking(let text): text.allSatisfy(\.isWhitespace)
        }
    }
}
