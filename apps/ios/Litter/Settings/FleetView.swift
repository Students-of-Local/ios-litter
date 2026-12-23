import SwiftUI

struct FleetView: View {
    let store: Store
    @State private var found: [String: Loading<[Machine]>] = [:]

    var body: some View {
        List {
            ForEach(store.hosts ?? [], id: \.id) { host in
                fleet(host)
            }
        }
        .navigationTitle("Models on Your Machines")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: store.onlineHosts) { await loadAll() }
        .refreshable { await loadAll() }
    }

    @ViewBuilder private func fleet(_ host: HostView) -> some View {
        switch found[host.id] ?? .waiting {
        case .waiting:
            Section(host.name) {
                WaitingLine(text: host.isOnline ? "Asking \(host.name)\u{2026}" : "\(host.name) is not connected.")
            }
        case .failed(let message):
            Section(host.name) {
                FailureLine(message: message) {
                    Task { await load(host.id) }
                }
            }
        case .ready(let machines) where machines.isEmpty:
            Section(host.name) {
                WaitingLine(text: "No machines")
            }
        case .ready(let machines):
            ForEach(Array(machines.enumerated()), id: \.offset) { _, machine in
                MachineSection(machine: machine, host: store.onlineHosts.count > 1 ? host.name : nil)
            }
        }
    }

    private func loadAll() async {
        await askEach(store.onlineHosts, load)
    }

    private func load(_ host: String) async {
        do {
            found[host] = .ready(try await store.machines(on: host))
        } catch is CancellationError {
            return
        } catch {
            found[host] = .failed(error.localizedDescription)
        }
    }
}

private struct MachineSection: View {
    let machine: Machine
    let host: String?

    var body: some View {
        Section {
            LabeledContent("State", value: machine.reachable ? "Reachable" : "Unreachable")
            if let hardware = machine.hardware {
                LabeledContent("Hardware", value: hardware)
            }
            ForEach(Array(machine.engines.enumerated()), id: \.offset) { _, engine in
                EngineRow(engine: engine)
            }
            if machine.reachable, machine.engines.isEmpty {
                WaitingLine(text: "No engines")
            }
        } header: {
            Text(verbatim: title)
        }
    }

    private var title: String {
        let name = machine.this ? "\(machine.name) (this computer)" : machine.name
        return [name, host].compactMap(\.self).joined(separator: " \u{00B7} ")
    }
}

private struct EngineRow: View {
    let engine: Engine

    var body: some View {
        VStack(alignment: .leading, spacing: Design.Space.tight) {
            HStack {
                Text(verbatim: engine.name)
                    .font(Design.Face.body)
                Spacer()
                Label(engine.live ? "Live" : "Not loaded", systemImage: engine.live ? "checkmark" : "circle")
                    .font(Design.Face.caption)
                    .foregroundStyle(engine.live ? Design.good : .secondary)
            }
            ForEach(engine.models, id: \.self) { model in
                Text(verbatim: model)
                    .font(Design.Face.code)
            }
            if let detail = engine.detail {
                Text(verbatim: detail)
                    .font(Design.Face.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
