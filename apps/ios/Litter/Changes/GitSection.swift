import SwiftUI

private enum GitForm: String, Identifiable {
    case commit
    case openPull

    var id: String { rawValue }
}

struct GitSection: View {
    let thread: ThreadModel
    @State private var form: GitForm?

    var body: some View {
        if let git = thread.git {
            Section {
                GitSummary(git: git)
                buttons(git)
                progress
            }
            .sheet(item: $form) { form in
                switch form {
                case .commit: CommitForm(thread: thread)
                case .openPull: PullForm(thread: thread)
                }
            }
        }
    }

    private func buttons(_ git: Git) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: Design.Space.small) {
                Button("Commit\u{2026}", systemImage: "checkmark") { form = .commit }
                    .disabled(!git.canCommit || isBusy)
                Button("Push", systemImage: "arrow.up") { thread.run(.push, .push(thread: thread.key.thread)) }
                    .disabled(!git.canPush || isBusy)
                Button("Pull", systemImage: "arrow.down") { thread.run(.pull, .pull(thread: thread.key.thread)) }
                    .disabled(!git.canPull || isBusy)
                if let pull = git.pull, let url = URL(string: pull.url) {
                    Link(destination: url) {
                        Label("Pull Request #\(String(pull.number))", systemImage: "arrow.triangle.pull")
                    }
                } else {
                    Button("Open Pull Request\u{2026}", systemImage: "arrow.triangle.pull") { form = .openPull }
                        .disabled(!git.canOpenPull || isBusy)
                }
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
    }

    private var isBusy: Bool {
        if case .running = thread.gitRun { true } else { false }
    }

    @ViewBuilder private var progress: some View {
        switch thread.gitRun {
        case .idle:
            EmptyView()
        case .running(let step, _):
            WaitingLine(text: step.progress)
        case .failed(let error):
            FailureLine(message: error)
        }
    }
}

private struct GitSummary: View {
    let git: Git

    var body: some View {
        VStack(alignment: .leading, spacing: Design.Space.hair) {
            Label(git.branch ?? "No branch", systemImage: "arrow.triangle.branch")
                .font(Design.Face.body)
            Text(verbatim: details)
                .font(Design.Face.caption)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    private var details: String {
        [
            git.changedFiles == 0 ? "Nothing to commit" : "\(Format.count(Int(git.changedFiles), "file")) to commit",
            git.ahead > 0 ? "\(git.ahead) to push" : nil,
            git.behind > 0 ? "\(git.behind) to pull" : nil,
            git.hasRemote ? nil : "no remote",
        ].compactMap(\.self).joined(separator: " \u{00B7} ")
    }
}

private extension Git {
    var canCommit: Bool { changedFiles > 0 }

    var canPush: Bool { hasRemote && branch != nil && (upstream == nil || ahead > 0) }

    var canPull: Bool { upstream != nil && behind > 0 }

    var canOpenPull: Bool {
        guard hasRemote, pull == nil, let branch else { return false }
        return branch != (defaultBranch ?? "main")
    }
}

private struct CommitForm: View {
    let thread: ThreadModel
    @State private var message = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Message", text: $message, axis: .vertical)
                        .lineLimit(3...8)
                } footer: {
                    Text("Leave it empty and the computer writes the message.")
                }
            }
            .navigationTitle("Commit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseButton()
                ToolbarItem(placement: .confirmationAction) {
                    Button("Commit", action: commit)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func commit() {
        let text = message.trimmingCharacters(in: .whitespacesAndNewlines)
        thread.run(.commit, .commit(thread: thread.key.thread, message: text.isEmpty ? nil : text))
        dismiss()
    }
}

private struct PullForm: View {
    let thread: ThreadModel
    @State private var title = ""
    @State private var text = ""
    @State private var isDraft = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Title", text: $title)
                    TextField("Description", text: $text, axis: .vertical)
                        .lineLimit(4...12)
                } footer: {
                    Text("Leave a field empty and the computer writes it.")
                }
                Toggle("Draft", isOn: $isDraft)
            }
            .navigationTitle("Open Pull Request")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseButton()
                ToolbarItem(placement: .confirmationAction) {
                    Button("Open", action: openPull)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func openPull() {
        thread.run(.openPull, .openPull(thread: thread.key.thread, title: title, body: text, draft: isDraft))
        dismiss()
    }
}
