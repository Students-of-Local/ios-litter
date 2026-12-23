import SwiftUI

enum ThreadPrompt: Equatable {
    case rename(ThreadSubject)
    case snooze(ThreadSubject)
    case delete(ThreadSubject)
    case undo(ThreadSubject)
}

struct ThreadMenuItems: View {
    let store: Store
    let subject: ThreadSubject
    @Binding var prompt: ThreadPrompt?

    var body: some View {
        Section {
            Button("Rename\u{2026}", systemImage: "pencil") { prompt = .rename(subject) }
            Button("Fork", systemImage: "arrow.triangle.branch") { store.fork(subject.key) }
            Button(subject.isUnread ? "Mark as Read" : "Mark as Unread", systemImage: "circle") {
                store.markUnread(subject.key, !subject.isUnread)
            }
        }
        Section {
            Button(subject.isPinned ? "Unpin" : "Pin", systemImage: subject.isPinned ? "pin.slash" : "pin") {
                store.pin(subject.key, !subject.isPinned)
            }
            Button(subject.isSettled ? "Unsettle" : "Settle", systemImage: subject.isSettled ? "arrow.uturn.backward" : "checkmark") {
                store.settle(subject.key, !subject.isSettled)
            }
            snooze
            Button("Archive", systemImage: "archivebox") { store.archive(subject.key) }
        }
        Section {
            Button("Delete\u{2026}", systemImage: "trash", role: .destructive) { prompt = .delete(subject) }
        }
    }

    @ViewBuilder private var snooze: some View {
        if subject.isSnoozed {
            Button("Wake Now", systemImage: "alarm") { store.snooze(subject.key, until: nil) }
        } else {
            Menu("Snooze", systemImage: "clock") {
                SnoozeButtons(store: store, key: subject.key)
            }
        }
    }
}

private struct SnoozeButtons: View {
    let store: Store
    let key: ThreadKey

    var body: some View {
        ForEach(SnoozeChoice.choices()) { choice in
            Button(choice.title) { store.snooze(key, until: choice.until) }
        }
    }
}

struct ThreadPrompts: ViewModifier {
    let store: Store
    @Binding var prompt: ThreadPrompt?
    @State private var title = ""

    func body(content: Content) -> some View {
        content
            .onChange(of: prompt) { _, prompt in
                if case .rename(let subject) = prompt { title = subject.title }
            }
            .alert("Rename Thread", isPresented: shows(renamed), presenting: renamed) { subject in
                TextField("Title", text: $title)
                Button("Cancel", role: .cancel) {}
                Button("Rename") { store.rename(subject.key, to: title) }
            }
            .alert("Delete this thread?", isPresented: shows(deleted), presenting: deleted) { subject in
                Button("Cancel", role: .cancel) {}
                Button("Delete", role: .destructive) { store.delete(subject.key) }
            } message: { subject in
                Text(verbatim: "\u{201C}\(subject.title)\u{201D} is deleted on the computer too.")
            }
            .alert("Undo the last turn?", isPresented: shows(undone), presenting: undone) { subject in
                Button("Cancel", role: .cancel) {}
                Button("Undo", role: .destructive) { store.undo(subject.key) }
            } message: { _ in
                Text("This removes your last message and its answer, and takes back the file changes it made.")
            }
            .confirmationDialog("Snooze", isPresented: shows(snoozed), presenting: snoozed) { subject in
                SnoozeButtons(store: store, key: subject.key)
            }
    }

    private func shows(_ subject: ThreadSubject?) -> Binding<Bool> {
        Binding(get: { subject != nil }, set: { if !$0 { prompt = nil } })
    }

    private var renamed: ThreadSubject? {
        if case .rename(let subject) = prompt { subject } else { nil }
    }

    private var snoozed: ThreadSubject? {
        if case .snooze(let subject) = prompt { subject } else { nil }
    }

    private var deleted: ThreadSubject? {
        if case .delete(let subject) = prompt { subject } else { nil }
    }

    private var undone: ThreadSubject? {
        if case .undo(let subject) = prompt { subject } else { nil }
    }
}
