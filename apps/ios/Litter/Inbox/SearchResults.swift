import SwiftUI

struct SearchResults: View {
    let store: Store
    let found: [String: Loading<[Hit]>]

    var body: some View {
        ForEach(store.hosts ?? [], id: \.id) { host in
            Section {
                results(host)
            } header: {
                Text(verbatim: host.name)
            }
        }
    }

    @ViewBuilder private func results(_ host: HostView) -> some View {
        if !host.isOnline {
            WaitingLine(text: "Not connected, so its threads are not searched.")
        } else {
            switch found[host.id] ?? .waiting {
            case .waiting:
                WaitingLine(text: "Searching\u{2026}")
            case .failed(let message):
                FailureLine(message: message)
            case .ready(let hits) where hits.isEmpty:
                WaitingLine(text: "No results")
            case .ready(let hits):
                ForEach(hits, id: \.self) { hit in
                    HitRow(hit: hit, project: store.catalogs[host.id]?.project(hit.project)?.name)
                        .tag(ThreadKey(host: host.id, thread: hit.thread))
                }
            }
        }
    }
}

private struct HitRow: View {
    let hit: Hit
    let project: String?

    var body: some View {
        VStack(alignment: .leading, spacing: Design.Space.hair) {
            Text(verbatim: hit.title.orUntitled)
                .font(Design.Face.title)
                .lineLimit(2)
            if !hit.snippet.isEmpty {
                Text(verbatim: hit.snippet)
                    .font(Design.Face.detail)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            if let project {
                Text(verbatim: project)
                    .font(Design.Face.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(minHeight: Design.Size.touch)
        .accessibilityElement(children: .combine)
    }
}
