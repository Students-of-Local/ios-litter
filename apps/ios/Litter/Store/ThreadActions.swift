import Foundation

struct ThreadSubject: Equatable {
    let key: ThreadKey
    let title: String
    var isPinned = false
    var isSettled = false
    var isSnoozed = false
    var isUnread = false

    init(_ row: InboxRow) {
        key = row.key
        title = row.row.title.orUntitled
        isPinned = row.row.shelf == .pinned
        isSettled = row.row.shelf == .settled
        isSnoozed = row.row.shelf == .snoozed
        isUnread = row.row.unread
    }

    init(key: ThreadKey, title: String) {
        self.key = key
        self.title = title.orUntitled
    }
}

struct SnoozeChoice: Identifiable {
    let title: String
    let until: Date

    var id: String { title }

    static func choices(now: Date = .now, calendar: Calendar = .current) -> [SnoozeChoice] {
        var choices = [
            SnoozeChoice(title: "In 1 hour", until: now.addingTimeInterval(3_600)),
            SnoozeChoice(title: "In 3 hours", until: now.addingTimeInterval(3 * 3_600)),
        ]
        guard let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) else { return choices }
        let morning = DateComponents(hour: 9, minute: 0)
        if let tomorrow = calendar.nextDate(after: midnight, matching: morning, matchingPolicy: .nextTime) {
            choices.append(SnoozeChoice(title: "Tomorrow morning", until: tomorrow))
        }
        let monday = DateComponents(hour: 9, minute: 0, weekday: 2)
        if let nextWeek = calendar.nextDate(after: midnight, matching: monday, matchingPolicy: .nextTime) {
            choices.append(SnoozeChoice(title: "Monday morning", until: nextWeek))
        }
        return choices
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
        for section in sections {
            if let row = section.rows.first(where: { $0.key == thread.key }) {
                return ThreadSubject(row)
            }
        }
        return ThreadSubject(key: thread.key, title: thread.info?.title ?? "")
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
