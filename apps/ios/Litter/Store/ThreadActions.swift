import Foundation

struct ThreadSubject: Equatable {
    let key: ThreadKey
    let title: String
    let shelf: Shelf?
    let isUnread: Bool

    init(_ row: InboxRow) {
        key = row.key
        title = row.row.title.orUntitled
        shelf = row.row.shelf
        isUnread = row.row.unread
    }

    init(key: ThreadKey, title: String) {
        self.key = key
        self.title = title.orUntitled
        shelf = nil
        isUnread = false
    }

    var isPinned: Bool { shelf == .pinned }

    var isSettled: Bool { shelf == .settled }

    var isSnoozed: Bool { shelf == .snoozed }
}

struct SnoozeChoice: Identifiable {
    let title: String
    let until: Date

    var id: String { title }

    static func choices(now: Date = .now, calendar: Calendar = .current) -> [SnoozeChoice] {
        let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))
        func morning(_ title: String, _ time: DateComponents) -> SnoozeChoice? {
            midnight
                .flatMap { calendar.nextDate(after: $0, matching: time, matchingPolicy: .nextTime) }
                .map { SnoozeChoice(title: title, until: $0) }
        }
        return [
            SnoozeChoice(title: "In 1 hour", until: now.addingTimeInterval(3_600)),
            SnoozeChoice(title: "In 3 hours", until: now.addingTimeInterval(3 * 3_600)),
            morning("Tomorrow morning", DateComponents(hour: 9, minute: 0)),
            morning("Monday morning", DateComponents(hour: 9, minute: 0, weekday: 2)),
        ].compactMap(\.self)
    }
}

extension Store {
    func host(_ id: String) -> HostView? {
        hosts?.first { $0.id == id }
    }

    var onlineHosts: [String] {
        (hosts ?? []).filter(\.isOnline).map(\.id)
    }

    func subject(for thread: ThreadModel) -> ThreadSubject {
        sections.lazy.flatMap(\.rows).first { $0.key == thread.key }.map { ThreadSubject($0) }
            ?? ThreadSubject(key: thread.key, title: thread.info?.title ?? "")
    }

    func rename(_ key: ThreadKey, to title: String) {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        act(key, .rename(thread: key.thread, title: title))
    }

    func pin(_ key: ThreadKey, _ on: Bool) {
        act(key, .pin(thread: key.thread, on: on))
    }

    func settle(_ key: ThreadKey, _ on: Bool) {
        act(key, .settle(thread: key.thread, on: on))
    }

    func snooze(_ key: ThreadKey, until date: Date?) {
        act(key, .snooze(thread: key.thread, until: date.map(Format.millis)))
    }

    func markUnread(_ key: ThreadKey, _ on: Bool) {
        act(key, .unread(thread: key.thread, on: on))
    }

    func archive(_ key: ThreadKey) {
        act(key, .archive(thread: key.thread, on: true))
        leave(key)
    }

    func delete(_ key: ThreadKey) {
        act(key, .delete(thread: key.thread))
        drafts.draft(for: key).clear()
        leave(key)
    }

    func undo(_ key: ThreadKey) {
        act(key, .undo(thread: key.thread))
    }

    private func act(_ key: ThreadKey, _ action: Action) {
        _ = phone.act(host: key.host, action: action)
    }

    private func leave(_ key: ThreadKey) {
        if open == key {
            show(nil)
        }
    }
}
