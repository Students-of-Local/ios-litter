import SwiftUI

struct InboxView: View {
    @Bindable var store: Store
    let searchPlacement: SearchFieldPlacement
    @State private var query = ""
    @State private var found: [String: Loading<[Hit]>] = [:]
    @State private var folded = Set(InboxGroup.folded)
    @State private var prompt: ThreadPrompt?

    var body: some View {
        List(selection: selection) {
            if query.isEmpty {
                sections
            } else {
                SearchResults(store: store, found: found)
            }
        }
        .listStyle(.sidebar)
        .overlay { empty }
        .safeAreaInset(edge: .bottom, spacing: 0) { ConnectionLines(store: store) }
        .navigationTitle("Threads")
        .searchable(text: $query, isPresented: $store.searching, placement: searchPlacement, prompt: "Search threads")
        .refreshable { await reconnect() }
        .toolbar { toolbar }
        .modifier(ThreadPrompts(store: store, prompt: $prompt))
        .task(id: Search(query: query, hosts: store.onlineHosts)) { await search() }
    }

    private struct Search: Equatable {
        let query: String
        let hosts: [String]
    }

    private func reconnect() async {
        store.phone.networkChanged()
    }

    private func search() async {
        guard !query.isEmpty else {
            found = [:]
            return
        }
        try? await Task.sleep(for: .milliseconds(250))
        guard !Task.isCancelled else { return }
        await askEach(store.onlineHosts) { host in
            do {
                found[host] = .ready(try await store.hits(for: query, on: host))
            } catch is CancellationError {
                return
            } catch {
                found[host] = .failed(error.localizedDescription)
            }
        }
    }

    private var sections: some View {
        ForEach(store.sections, id: \.group) { section in
            Section(isExpanded: isOpen(section.group)) {
                ForEach(section.rows, id: \.key) { row in
                    InboxEntry(store: store, entry: row, prompt: $prompt)
                        .tag(row.key)
                }
            } header: {
                Text(verbatim: section.group.title)
            }
        }
    }

    @ViewBuilder private var empty: some View {
        if query.isEmpty, store.sections.isEmpty {
            ContentUnavailableView {
                Label("No Threads", systemImage: "bubble.left")
            } description: {
                Text("Threads on your computer show here.")
            } actions: {
                Button("New Thread") { store.sheet = .newThread }
            }
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button("Settings", systemImage: "gearshape") { store.sheet = .settings }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button("New Thread", systemImage: "square.and.pencil") { store.sheet = .newThread }
        }
    }

    private var selection: Binding<ThreadKey?> {
        Binding(
            get: { store.open },
            set: { key in
                if let key { store.show(key, seek: seek(key)) }
            }
        )
    }

    private func seek(_ key: ThreadKey) -> Seek? {
        guard !query.isEmpty, case .ready(let hits) = found[key.host],
              let hit = hits.first(where: { $0.thread == key.thread }) else { return nil }
        return Seek(snippet: hit.snippet, query: query)
    }

    private func isOpen(_ group: InboxGroup) -> Binding<Bool> {
        Binding(
            get: { !folded.contains(group) },
            set: { isOpen in
                if isOpen { folded.remove(group) } else { folded.insert(group) }
            }
        )
    }
}

private struct InboxEntry: View {
    let store: Store
    let entry: InboxRow
    @Binding var prompt: ThreadPrompt?

    var body: some View {
        let subject = ThreadSubject(entry)
        InboxRowView(entry: entry, showsHost: (store.hosts?.count ?? 0) > 1)
            .swipeActions(edge: .trailing) {
                Button(subject.isSettled ? "Unsettle" : "Settle", systemImage: "checkmark") {
                    store.settle(subject.key, !subject.isSettled)
                }
                .tint(Design.running)
                Button("Archive", systemImage: "archivebox") { store.archive(subject.key) }
                    .tint(.gray)
                Button("Delete", systemImage: "trash") { prompt = .delete(subject) }
                    .tint(.red)
            }
            .swipeActions(edge: .leading) {
                Button(subject.isPinned ? "Unpin" : "Pin", systemImage: "pin") {
                    store.pin(subject.key, !subject.isPinned)
                }
                .tint(Design.running)
                Button(subject.isSnoozed ? "Wake" : "Snooze", systemImage: "clock") {
                    if subject.isSnoozed {
                        store.snooze(subject.key, until: nil)
                    } else {
                        prompt = .snooze(subject)
                    }
                }
                .tint(.gray)
            }
            .contextMenu {
                ThreadMenuItems(store: store, subject: subject, prompt: $prompt)
            }
    }
}
