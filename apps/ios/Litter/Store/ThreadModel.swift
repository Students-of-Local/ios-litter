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
    private(set) var gitStep: GitStep?
    private(set) var gitError: String?
    private(set) var first: UInt64 = 0
    private(set) var goal: Goal?
    var atEnd = true
    var sheet: ThreadSheet?

    @ObservationIgnored private let phone: Phone
    @ObservationIgnored private var items: [ItemModel] = []
    @ObservationIgnored private var known: [UInt64: ItemModel] = [:]
    @ObservationIgnored private var groups: [UInt64: ToolGroup] = [:]
    @ObservationIgnored private var isLoadingOlder = false
    @ObservationIgnored private var isStale = false
    @ObservationIgnored private var gitRequest: String?
    @ObservationIgnored private var preparing: Task<Void, Never>?
    @ObservationIgnored private(set) var isAwaited = true
    @ObservationIgnored var follow: (Bool) -> Void = { _ in }

    init(key: ThreadKey, phone: Phone, draft: Draft) {
        self.key = key
        self.phone = phone
        self.draft = draft
    }

    func item(_ id: UInt64) -> ItemModel? { known[id] }

    func group(_ id: UInt64) -> ToolGroup? { groups[id] }

    func index(of item: ItemModel) -> UInt64? {
        items.firstIndex { $0.id == item.id }.map { first + UInt64($0) }
    }

    func show(_ shown: Shown) {
        update(\.info, shown.info)
        update(\.queued, shown.queued)
        update(\.agents, shown.agents)
        if git != shown.git {
            git = shown.git
            gitStep = nil
            gitRequest = nil
        }
        if outbound != shown.outbound {
            outbound = shown.outbound
            isStale = true
        }
        if isLive != shown.live {
            isLive = shown.live
            isLoadingOlder = false
        }
    }

    func replace(first: UInt64, items next: [Item]) {
        items = next.map { model(for: $0) }
        known = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
        update(\.first, first)
        isLoadingOlder = false
        isAwaited = false
        isStale = true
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
        isStale = true
    }

    func put(_ item: Item, at index: UInt64) {
        guard let place = place(of: index), place < items.count else { return }
        let model = items[place]
        guard model.id == item.id else {
            known[model.id] = nil
            items[place] = self.model(for: item)
            known[item.id] = items[place]
            isStale = true
            return
        }
        if model.item.kind.shape != item.kind.shape {
            isStale = true
        }
        model.take(item)
    }

    func arrange() {
        update(\.step, currentStep())
        guard isStale else { return }
        isStale = false
        update(\.rows, arrangedRows())
    }

    func loadOlder() {
        guard first > 0, isLive, !isLoadingOlder else { return }
        isLoadingOlder = true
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
        group.isOpen.toggle()
        hold(if: group.isOpen)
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
        gitError = nil
        gitStep = step
        gitRequest = phone.act(host: key.host, action: action)
    }

    func gitFailed(_ request: String, _ message: String) -> Bool {
        guard request == gitRequest else { return false }
        gitRequest = nil
        gitStep = nil
        gitError = message
        return true
    }

    func gitDone(_ request: String) {
        guard request == gitRequest else { return }
        gitRequest = nil
        gitStep = nil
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

    private func arrangedRows() -> [RowID] {
        var rows: [RowID] = first > 0 ? [.older] : []
        var run: [ItemModel] = []
        var nextGroups: [UInt64: ToolGroup] = [:]
        func closeRun() {
            guard let start = run.first else { return }
            let old = run.lazy.compactMap { self.groups[$0.id] }.first
            let group = old ?? ToolGroup(run, id: start.id)
            group.take(run)
            nextGroups[group.id] = group
            rows.append(.tools(group.id))
            run = []
        }
        for model in items {
            switch model.item.kind.shape {
            case .hidden:
                continue
            case .tool:
                run.append(model)
            case .plain:
                closeRun()
                rows.append(.item(model.id))
            }
        }
        closeRun()
        groups = nextGroups
        return rows + outbound.map { .outbound($0.id) }
    }

    private func currentStep() -> String? {
        for model in items.reversed() {
            switch model.item.kind {
            case .tool:
                guard let call = ToolCall(model.item), call.isRunning else { return nil }
                return call.title
            case .assistant(let blocks, let streaming, _, _):
                guard streaming, let last = blocks.last else { return nil }
                if case .thinking = last { return "Thinking" }
                return "Writing"
            case .user, .turn, .notice, .compaction, .report:
                return nil
            }
        }
        return nil
    }
}

private enum RowShape {
    case hidden
    case tool
    case plain
}

private extension ItemKind {
    var shape: RowShape {
        switch self {
        case .tool:
            return .tool
        case .assistant(let blocks, _, let error, let files):
            let isEmpty = error == nil && files.isEmpty && blocks.allSatisfy(\.isBlank)
            return isEmpty ? .hidden : .plain
        case .user, .turn, .notice, .compaction, .report:
            return .plain
        }
    }
}

private extension Block {
    var isBlank: Bool {
        switch self {
        case .text(let text), .thinking(let text): text.allSatisfy(\.isWhitespace)
        }
    }
}
