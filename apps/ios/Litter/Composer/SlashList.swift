import SwiftUI

struct SlashList: View {
    let store: Store
    let host: String
    let project: String?
    let typed: String
    let choose: (Slash) -> Void
    @State private var found = Loading<[Slash]>.waiting

    private static let tallest: CGFloat = 220

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .task(id: Moment(host: host, project: project, isOnline: isOnline)) { await load() }
    }

    private struct Moment: Equatable {
        let host: String
        let project: String?
        let isOnline: Bool
    }

    private var isOnline: Bool { store.host(host)?.isOnline ?? false }

    @ViewBuilder private var content: some View {
        switch found {
        case .waiting:
            WaitingLine(text: isOnline ? "Loading commands\u{2026}" : "Commands load once connected.")
        case .failed(let message):
            FailureLine(message: message) {
                Task { await load() }
            }
        case .ready(let commands):
            let matches = commands.filter { typed.isEmpty || $0.name.localizedCaseInsensitiveContains(typed) }
            if !matches.isEmpty {
                list(matches)
            }
        }
    }

    private func list(_ matches: [Slash]) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(matches, id: \.name) { command in
                    Button {
                        choose(command)
                    } label: {
                        SlashRow(command: command)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(maxHeight: Self.tallest)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func load() async {
        guard isOnline else { return }
        do {
            found = .ready(try await store.commands(for: project, on: host))
        } catch is CancellationError {
            return
        } catch {
            found = .failed(error.localizedDescription)
        }
    }
}

private struct SlashRow: View {
    let command: Slash

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: "/\(command.name)")
                .font(Design.Face.detail.bold())
            if !command.description.isEmpty {
                Text(verbatim: command.description)
                    .font(Design.Face.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, minHeight: Design.Size.touch, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
