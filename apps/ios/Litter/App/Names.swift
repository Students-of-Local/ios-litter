import SwiftUI

struct ThreadKey: Hashable, Sendable {
    let host: String
    let thread: String
}

struct StatusMark {
    let symbol: String
    let title: String
    let color: Color
}

extension String {
    var orUntitled: String {
        isEmpty ? "Untitled thread" : self
    }
}

extension InboxRow {
    var key: ThreadKey {
        ThreadKey(host: host, thread: row.id)
    }
}

extension InboxGroup {
    var title: String {
        switch self {
        case .pinned: "Pinned"
        case .working: "Working"
        case .ready: "Ready"
        case .recent: "Recent"
        case .snoozed: "Snoozed"
        case .settled: "Settled"
        }
    }

    static let folded: [InboxGroup] = [.snoozed, .settled]
}

extension Status {
    var mark: StatusMark? {
        switch self {
        case .idle: nil
        case .working: StatusMark(symbol: "hourglass", title: "Working", color: Design.running)
        case .monitoring: StatusMark(symbol: "eye", title: "Monitoring", color: Design.running)
        case .failed: StatusMark(symbol: "xmark", title: "Failed", color: Design.bad)
        case .done: StatusMark(symbol: "checkmark", title: "Done", color: Design.good)
        case .woke: StatusMark(symbol: "alarm", title: "Woke", color: Design.caution)
        }
    }
}

extension Level {
    var symbol: String {
        switch self {
        case .info: "info.circle"
        case .warning: "exclamationmark.triangle"
        case .error: "xmark.octagon"
        }
    }

    var color: Color {
        switch self {
        case .info: .secondary
        case .warning: Design.caution
        case .error: Design.bad
        }
    }
}

extension AlertKind {
    func headline(_ title: String) -> String {
        switch self {
        case .done: "\(title.orUntitled) finished"
        case .failed: "\(title.orUntitled) failed"
        case .computerInUse: "\(title.orUntitled) is using your computer"
        }
    }
}

extension Changes {
    var title: String {
        switch self {
        case .workingTree: "Working tree"
        case .branch: "Branch"
        case .latestTurn: "Last turn"
        }
    }
}

extension Reach {
    var title: String {
        switch self {
        case .direct: "Direct"
        case .tunnel: "Tunnel"
        }
    }
}

extension HostView {
    var isOnline: Bool {
        if case .online = link { true } else { false }
    }

    var state: String {
        switch link {
        case .resting: "Resting"
        case .connecting: "Connecting"
        case .online(let reach, _): engineState ?? "Connected, \(reach.title)"
        case .offline: "Unreachable"
        case .refused(let reason): reason.title
        }
    }

    private var engineState: String? {
        switch engine {
        case .ready: nil
        case .connecting: "Connected, Local Studio is starting"
        case .lost: "Connected, Local Studio is not ready"
        }
    }
}

extension Refusal {
    var title: String {
        switch self {
        case .unknownDevice, .wrongCode: "No longer paired"
        case .oldApp: "Litter is too old"
        case .oldHost: "Local Studio is too old"
        }
    }
}
