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
    case working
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

@MainActor
@Observable
final class Store {
    private(set) var hosts: [HostView]?
    private(set) var sections: [InboxSection] = []
    private(set) var catalogs: [String: Catalog] = [:]
    private(set) var open: ThreadKey?
    private(set) var thread: ThreadModel?
    private(set) var notices: [Notice] = []
    private(set) var pairing = Pairing.idle
    private(set) var pairedCount = 0
    var sheet: Sheet?
    var searching = false

    let drafts: Drafts
    let newThread: NewThreadModel
    let notifier: Notifier

    private var isPairingFirst = false

    @ObservationIgnored let phone: Phone
    @ObservationIgnored private var pump: FramePump?
    @ObservationIgnored private var network: NetworkWatch?
    @ObservationIgnored private var active = true
    @ObservationIgnored private var background = UIBackgroundTaskIdentifier.invalid
    @ObservationIgnored private var questions: [String: CheckedContinuation<Answer, any Error>] = [:]
    @ObservationIgnored private var abandoned: Set<String> = []
    @ObservationIgnored private var forks: Set<String> = []

    init(folders: Folders, identity: Data) throws {
        let bell = Bell()
        let device = Device(name: UIDevice.current.name, platform: .ios)
        phone = try Phone(
            folder: folders.phone.path(percentEncoded: false),
            identity: identity,
            device: device,
            waker: bell
        )
        let mailbox = Mailbox()
        let complain: (String) -> Void = { mailbox.deliver($0) }
        drafts = Drafts(folder: folders.drafts, complain: complain)
        newThread = NewThreadModel(draft: drafts.newThread())
        notifier = Notifier()
        mailbox.open { [weak self] text in self?.post(.error, text) }
        notifier.complain = complain
        notifier.show = { [weak self] key in
            self?.sheet = nil
            self?.show(key)
        }
        notifier.listen()
        pump = FramePump { [weak self] in self?.drain() }
        network = NetworkWatch { [weak self] in self?.phone.networkChanged() }
        Task { [weak self] in
            for await _ in bell.rings {
                self?.woke()
            }
        }
        #if DEBUG
        if let link = ProcessInfo.processInfo.environment["LITTER_PAIRING_LINK"] {
            pair(link)
        }
        #endif
    }

    private func woke() {
        if active, hosts != nil, thread?.isAwaited != true {
            pump?.request()
        } else {
            drain()
        }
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
            thread?.gitDone(request)
        case .unsent(let request, let message, let prompt):
            unsent(request, message, prompt)
        case .answer(let request, let answer):
            questions.removeValue(forKey: request)?.resume(returning: answer)
            abandoned.remove(request)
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
        if pairing != .working {
            isPairingFirst = false
        }
        if let open, !hosts.contains(where: { $0.id == open.host }) {
            show(nil)
        }
    }

    private func paired() {
        pairing = .idle
        isPairingFirst = false
        pairedCount += 1
        if sheet == .pair {
            sheet = nil
        }
        if Setting.notificationsOn {
            notifier.askPermission()
        }
    }

    private func started(_ request: String, _ key: ThreadKey) {
        if newThread.finish(request) {
            if sheet == .newThread {
                sheet = nil
                show(key)
            }
        } else if forks.remove(request) != nil {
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
        if let question = questions.removeValue(forKey: request) {
            question.resume(throwing: AskFailure(message: message))
        } else if abandoned.remove(request) != nil {
            return
        } else if thread?.gitFailed(request, message) != true {
            forks.remove(request)
            post(.error, message)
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
        isPairingFirst = isPairingFirst || hosts?.isEmpty ?? true
        pairing = .working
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

    var needsPairing: Bool {
        isPairingFirst || hosts?.isEmpty ?? false
    }

    func leavePairing() {
        if pairing != .working {
            pairing = .idle
        }
    }

    func show(_ key: ThreadKey?, seek: Seek? = nil) {
        guard key != open else {
            if let key, let seek { reach(key, seek) }
            return
        }
        thread?.sheet = nil
        open = key
        if let key {
            thread = ThreadModel(key: key, phone: phone, draft: drafts.draft(for: key))
            if let seek {
                reach(key, seek)
            } else {
                phone.open(host: key.host, thread: key.thread)
            }
        } else {
            phone.close()
        }
    }

    private func reach(_ key: ThreadKey, _ seek: Seek) {
        phone.openAt(host: key.host, thread: key.thread, snippet: seek.snippet, query: seek.query)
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
        if open != nil, let thread, thread.info?.busy == true {
            thread.stop()
        }
    }

    func fork(_ key: ThreadKey) {
        forks.insert(phone.act(host: key.host, action: .fork(thread: key.thread)))
    }

    func ask(_ host: String, _ query: Query) async throws -> Answer {
        let request = phone.ask(host: host, query: query)
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (question: CheckedContinuation<Answer, any Error>) in
                if Task.isCancelled {
                    abandoned.insert(request)
                    question.resume(throwing: CancellationError())
                } else {
                    questions[request] = question
                }
            }
        } onCancel: {
            Task { @MainActor in self.abandon(request) }
        }
    }

    private func abandon(_ request: String) {
        guard let question = questions.removeValue(forKey: request) else { return }
        abandoned.insert(request)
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

@MainActor
private final class Mailbox {
    private var waiting: [String] = []
    private var receive: ((String) -> Void)?

    func open(_ receive: @escaping (String) -> Void) {
        self.receive = receive
        waiting.forEach(receive)
        waiting = []
    }

    func deliver(_ text: String) {
        if let receive {
            receive(text)
        } else {
            waiting.append(text)
        }
    }
}
