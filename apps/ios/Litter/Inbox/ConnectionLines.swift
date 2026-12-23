import SwiftUI

struct ConnectionLines: View {
    let store: Store
    var only: String?
    @State private var late: Set<String> = []
    @State private var reason: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(hosts, id: \.id) { host in
                line(for: host)
            }
        }
        .padding(.horizontal, Design.Space.large)
        .task(id: connecting) {
            late = late.intersection(connecting)
            try? await Task.sleep(for: .seconds(1.5))
            if !Task.isCancelled { late = connecting }
        }
        .alert("Connection", isPresented: isExplaining, presenting: reason) { _ in
            Button("OK") {}
        } message: { reason in
            Text(verbatim: reason)
        }
    }

    private var hosts: [HostView] {
        (store.hosts ?? []).filter { only == nil || $0.id == only }
    }

    private var connecting: Set<String> {
        Set(hosts.filter { $0.link == .connecting }.map(\.id))
    }

    private var isExplaining: Binding<Bool> {
        Binding(get: { reason != nil }, set: { if !$0 { reason = nil } })
    }

    @ViewBuilder private func line(for host: HostView) -> some View {
        switch host.link {
        case .resting:
            EmptyView()
        case .connecting:
            if late.contains(host.id) {
                MessageLine(text: "Connecting to \(host.name)\u{2026}", symbol: "ellipsis")
                    .padding(.vertical, Design.Space.small)
            }
        case .online:
            if case .lost(let why) = host.engine {
                button("Local Studio on \(host.name) is not ready", symbol: "exclamationmark.triangle") { reason = why }
            }
        case .offline(let why):
            button("\(host.name) is unreachable", symbol: "wifi.slash") { reason = why }
        case .refused(let refusal):
            refused(host, refusal)
        }
    }

    @ViewBuilder private func refused(_ host: HostView, _ refusal: Refusal) -> some View {
        switch refusal {
        case .unknownDevice, .wrongCode:
            button("Pair \(host.name) again", symbol: "qrcode") { store.sheet = .pair }
        case .oldApp:
            button("Update Litter to use \(host.name)", symbol: "arrow.down.circle") {
                reason = "\(host.name) runs a newer Local Studio than this app understands."
            }
        case .oldHost:
            button("Update Local Studio on \(host.name)", symbol: "arrow.down.circle") {
                reason = "This app needs a newer Local Studio than \(host.name) runs."
            }
        }
    }

    private func button(_ text: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            MessageLine(text: text, symbol: symbol, color: Design.caution)
                .frame(maxWidth: .infinity, minHeight: Design.Size.touch, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
