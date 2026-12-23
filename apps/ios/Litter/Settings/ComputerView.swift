import SwiftUI

struct ComputerView: View {
    let store: Store
    let id: String
    @State private var asksToForget = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        if let host = store.host(id) {
            Form {
                state(host)
                Section("Addresses") {
                    ForEach(host.routes, id: \.self) { route in
                        Text(verbatim: route)
                            .font(Design.Face.code)
                            .textSelection(.enabled)
                    }
                }
                Section {
                    Button("Forget This Computer", role: .destructive) { asksToForget = true }
                }
            }
            .navigationTitle(host.name)
            .navigationBarTitleDisplayMode(.inline)
            .alert("Forget \(host.name)?", isPresented: $asksToForget) {
                Button("Cancel", role: .cancel) {}
                Button("Forget", role: .destructive) { forget(host) }
            } message: {
                Text("Its threads and unsent messages are removed from this device. The computer keeps its threads.")
            }
        }
    }

    private func state(_ host: HostView) -> some View {
        Section {
            LabeledContent("State", value: host.state)
            if case .online(let reach, let route) = host.link {
                LabeledContent("Route", value: reach.title)
                LabeledContent("Connected through") {
                    Text(verbatim: route)
                        .font(Design.Face.code)
                }
            }
            if let reason = reason(host) {
                FailureLine(message: reason)
            }
            if case .refused = host.link {
                Button("Pair Again") { store.sheet = .pair }
            }
        }
    }

    private func reason(_ host: HostView) -> String? {
        if case .offline(let reason) = host.link { return reason }
        if case .online = host.link, case .lost(let reason) = host.engine { return reason }
        return nil
    }

    private func forget(_ host: HostView) {
        dismiss()
        store.forget(host.id)
    }
}
