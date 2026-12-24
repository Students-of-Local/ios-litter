import SwiftUI

struct Catalog {
    var projects: [Project] = []
    var models: [Model] = []
}

struct Notice: Identifiable, Equatable {
    let id = UUID()
    let level: Level
    let text: String
}

enum Pairing: Equatable {
    case idle
    case offered(Offer, link: String)
    case working(isFirst: Bool)
    case failed(String)
}

struct Seek {
    let snippet: String
    let query: String
}

enum Sheet: String, Identifiable {
    case newThread
    case settings
    case pair

    var id: String { rawValue }
}

struct AskFailure: LocalizedError {
    let message: String

    var errorDescription: String? { message }
}

private enum Request {
    case asked(CheckedContinuation<Answer, any Error>)
    case left
    case fork
}

@MainActor
@Observable
final class Store {
    private(set) var hosts: [HostView]?
    private(set) var sections: [InboxSection] = []
    private(set) var catalogs: [String: Catalog] = [:]
    private(set) var thread: ThreadModel?
    private(set) var notices: [Notice] = []
    private(set) var pairing = Pairing.idle
    private(set) var pairedCount = 0
    var sheet: Sheet?
    var searching = false

    let notifier = Notifier()

    @ObservationIgnored private(set) lazy var drafts = Drafts(folder: folders.drafts) { [weak self] in self?.post(.error, $0) }
    @ObservationIgnored private(set) lazy var newThread = NewThreadModel(draft: drafts.newThread())
    @ObservationIgnored let phone: Phone
    @ObservationIgnored private let folders: Folders
    @ObservationIgnored private var network: NetworkWatch?
    @ObservationIgnored private var active = true
    @ObservationIgnored private var background = UIBackgroundTaskIdentifier.invalid
    @ObservationIgnored private var requests: [String: Request] = [:]

    init(folders: Folders, identity: Data) throws {
        self.folders = folders
        let bell = Bell()
        let device = Device(name: UIDevice.current.name, platform: .ios)
        phone = try Phone(
            folder: folders.phone.path(percentEncoded: false),
            identity: identity,
            device: device,
            waker: bell
        )
        notifier.complain = { [weak self] in self?.post(.error, $0) }
        notifier.show = { [weak self] key in
            self?.sheet = nil
            self?.show(key)
        }
        notifier.listen()
        network = NetworkWatch { [weak self] in self?.phone.networkChanged() }
        Task { [weak self] in
            for await _ in bell.rings {
                self?.drain()
                try? await Task.sleep(for: .milliseconds(16))
            }
        }
        #if DEBUG
        if let link = ProcessInfo.processInfo.environment["LITTER_PAIRING_LINK"] {
            pair(link)
        }
        #endif
    }

    var open: ThreadKey? { thread?.key }

    var isPairing: Bool {
        if case .working = pairing { true } else { false }
    }

    var needsPairing: Bool {
        hosts?.isEmpty ?? false || pairing == .working(isFirst: true)
    }

    private func drain() {
        for change in phone.tick() {
            apply(change)
        }
        thread?.arrange()
    }

    private func apply(_ change: Change) {
        switch change {
        case .hosts(let hosts):
            show(hosts)
        case .inbox(let sections):
            if self.sections != sections {
                self.sections = sections
            }
        case .catalog(let host, let projects, let models):
            catalogs[host] = Catalog(projects: projects, models: models)
        case .shown(let shown):
            if let shown {
                shownThread(shown.host, shown.thread)?.show(shown)
            }
        case .items(let host, let thread, let first, let items):
            shownThread(host, thread)?.replace(first: first, items: items)
        case .insert(let host, let thread, let index, let item):
            shownThread(host, thread)?.insert(item, at: index)
        case .put(let host, let thread, let index, let item):
            shownThread(host, thread)?.put(item, at: index)
        case .place(let host, let thread, let index):
            shownThread(host, thread)?.reach(index)
        case .draft(let host, let thread, let text):
            drafts.draft(for: ThreadKey(host: host, thread: thread)).bringBack(Prompt(text: text, images: []))
        case .paired:
            paired()
        case .pairFailed(let message):
            pairing = .failed(message)
        case .started(let request, let host, let thread):
            started(request, ThreadKey(host: host, thread: thread))
        case .done(let request):
            requests[request] = nil
            thread?.gitEnded(request, .idle)
        case .unsent(let request, let message, let prompt):
            unsent(request, message, prompt)
        case .answer(let request, let answer):
            if case .asked(let question) = requests.removeValue(forKey: request) {
                question.resume(returning: answer)
            }
        case .failed(let request, let message):
            failed(request, message)
        case .alert(let host, let thread, let kind, let title, let body):
            alert(ThreadKey(host: host, thread: thread), kind.headline(title), body)
        case .notice(let level, let text):
            post(level, text)
        case .resting:
            endBackground()
        }
    }

    private func shownThread(_ host: String, _ thread: String) -> ThreadModel? {
        let key = ThreadKey(host: host, thread: thread)
        return self.thread.flatMap { $0.key == key ? $0 : nil }
    }

    private func show(_ hosts: [HostView]) {
        let isFirst = self.hosts == nil
        self.hosts = hosts
        if isFirst {
            showPairing()
        }
        if let open, !hosts.contains(where: { $0.id == open.host }) {
            show(nil)
        }
    }

    private func paired() {
        pairing = .idle
        pairedCount += 1
        if sheet == .pair {
            sheet = nil
        }
        if Setting.notificationsOn {
            notifier.askPermission()
        }
    }

    private func started(_ request: String, _ key: ThreadKey) {
        let isFork = requests.removeValue(forKey: request) != nil
        if newThread.finish(request), sheet == .newThread {
            sheet = nil
            show(key)
        } else if isFork {
            show(key)
        }
    }

    private func unsent(_ request: String, _ message: String, _ prompt: Prompt) {
        newThread.fail(request, message, prompt)
        if sheet != .newThread {
            post(.error, "The new thread did not start: \(message) Its text is kept in New Thread.")
        }
    }

    private func failed(_ request: String, _ message: String) {
        switch requests.removeValue(forKey: request) {
        case .asked(let question):
            question.resume(throwing: AskFailure(message: message))
        case .left:
            break
        case .fork, nil:
            if thread?.gitEnded(request, .failed(message)) != true {
                post(.error, message)
            }
        }
    }

    private func alert(_ key: ThreadKey, _ title: String, _ body: String) {
        guard Setting.notificationsOn, !(active && open == key) else { return }
        notifier.post(key, title: title, body: body)
    }

    func post(_ level: Level, _ text: String) {
        notices.append(Notice(level: level, text: text))
    }

    func dismiss(_ notice: Notice) {
        notices.removeAll { $0.id == notice.id }
    }

    func pair(_ link: String) {
        pairing = .working(isFirst: hosts == nil || needsPairing)
        phone.pair(link: link)
    }

    func openLink(_ url: URL) {
        let link = url.absoluteString
        if let offer = readLink(link: link) {
            pairing = .offered(offer, link: link)
        } else {
            pairing = .failed("That link is not a Local Studio pairing link.")
        }
        showPairing()
    }

    private func showPairing() {
        if hosts != nil, !needsPairing, pairing != .idle {
            sheet = .pair
        }
    }

    func leavePairing() {
        if !isPairing {
            pairing = .idle
        }
    }

    func show(_ key: ThreadKey?, seek: Seek? = nil) {
        if key != open {
            thread?.sheet = nil
            thread = key.map { ThreadModel(key: $0, phone: phone, draft: drafts.draft(for: $0)) }
        }
        guard let key else { return phone.close() }
        if let seek {
            phone.openAt(host: key.host, thread: key.thread, snippet: seek.snippet, query: seek.query)
        } else {
            phone.open(host: key.host, thread: key.thread)
        }
    }

    func composeNew() {
        if !needsPairing {
            sheet = .newThread
        }
    }

    func search() {
        if UIDevice.current.userInterfaceIdiom == .phone {
            show(nil)
        }
        searching = true
    }

    func stopRun() {
        if thread?.info?.busy == true {
            thread?.stop()
        }
    }

    func fork(_ key: ThreadKey) {
        requests[phone.act(host: key.host, action: .fork(thread: key.thread))] = .fork
    }

    func ask(_ host: String, _ query: Query) async throws -> Answer {
        let request = phone.ask(host: host, query: query)
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (question: CheckedContinuation<Answer, any Error>) in
                if Task.isCancelled {
                    requests[request] = .left
                    question.resume(throwing: CancellationError())
                } else {
                    requests[request] = .asked(question)
                }
            }
        } onCancel: {
            Task { @MainActor in self.abandon(request) }
        }
    }

    private func abandon(_ request: String) {
        guard case .asked(let question) = requests[request] else { return }
        requests[request] = .left
        question.resume(throwing: CancellationError())
    }

    func forget(_ host: String) {
        phone.forgetHost(host: host)
        drafts.forget(host)
    }

    func enter(_ phase: ScenePhase) {
        switch phase {
        case .active:
            active = true
            phone.setForeground(on: true)
            endBackground()
            drain()
        case .background:
            active = false
            drafts.saveNow()
            beginBackground()
            phone.setForeground(on: false)
            drain()
        case .inactive:
            break
        @unknown default:
            break
        }
    }

    private func beginBackground() {
        guard background == .invalid else { return }
        background = UIApplication.shared.beginBackgroundTask(withName: "Deliver messages") { [weak self] in
            self?.endBackground()
        }
    }

    private func endBackground() {
        guard background != .invalid else { return }
        UIApplication.shared.endBackgroundTask(background)
        background = .invalid
    }
}
