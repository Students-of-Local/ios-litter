import SwiftUI

struct ChangesView: View {
    let store: Store
    let thread: ThreadModel
    @State private var scope = Changes.workingTree
    @State private var files = Loading<[DiffFile]>.waiting
    @State private var open: Set<String> = []

    var body: some View {
        NavigationStack {
            List {
                GitSection(thread: thread)
                Section {
                    Picker("Compare", selection: $scope) {
                        ForEach([Changes.workingTree, .branch, .latestTurn], id: \.self) { scope in
                            Text(verbatim: scope.title).tag(scope)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowSeparator(.hidden)
                    content
                }
            }
            .listStyle(.plain)
            .navigationTitle("Changes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { CloseButton() }
        }
        .task(id: Moment(scope: scope, isLive: thread.isLive, git: thread.git)) { await load() }
        .onChange(of: scope) { files = .waiting }
    }

    private struct Moment: Equatable {
        let scope: Changes
        let isLive: Bool
        let git: Git?
    }

    @ViewBuilder private var content: some View {
        switch files {
        case .waiting:
            WaitingLine(text: thread.isLive ? "Loading the changes\u{2026}" : "The changes load once connected.")
        case .failed(let message):
            FailureLine(message: message) {
                Task { await load() }
            }
        case .ready(let files) where files.isEmpty:
            WaitingLine(text: "No changes")
        case .ready(let files):
            ForEach(files, id: \.path) { file in
                FileHeader(file: file, isOpen: open.contains(file.path)) { toggle(file) }
                if open.contains(file.path) {
                    FileBody(file: file)
                        .listRowSeparator(.hidden)
                }
            }
        }
    }

    private func toggle(_ file: DiffFile) {
        if open.remove(file.path) == nil {
            open.insert(file.path)
        }
    }

    private func load() async {
        guard thread.isLive else { return }
        do {
            files = .ready(try await store.diff(scope, in: thread.key))
        } catch is CancellationError {
            return
        } catch {
            files = .failed(error.localizedDescription)
        }
    }
}

private struct FileHeader: View {
    let file: DiffFile
    let isOpen: Bool
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: Design.Space.small) {
                Image(systemName: isOpen ? "chevron.down" : "chevron.right")
                    .imageScale(.small)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Text(verbatim: title)
                    .font(Design.Face.code)
                    .lineLimit(2)
                    .truncationMode(.head)
                Spacer(minLength: Design.Space.small)
                LineCounts(additions: file.additions, deletions: file.deletions)
            }
            .frame(minHeight: Design.Size.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(isOpen ? "Expanded" : "Collapsed")
    }

    private var title: String {
        guard let old = file.oldPath, old != file.path else { return file.path }
        return "\(old) \u{2192} \(file.path)"
    }
}

private struct FileBody: View {
    let file: DiffFile

    var body: some View {
        if file.binary {
            WaitingLine(text: "Binary file")
        } else if file.hunks.isEmpty {
            WaitingLine(text: "No changed lines")
        } else {
            DiffView(source: .file(file))
        }
    }
}
