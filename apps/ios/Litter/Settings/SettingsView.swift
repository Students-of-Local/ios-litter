import SwiftUI

struct SettingsView: View {
    let store: Store
    @AppStorage(Setting.appearance) private var appearance = Appearance.system

    var body: some View {
        NavigationStack {
            Form {
                computers
                Section {
                    NavigationLink("Models on Your Machines") { FleetView(store: store) }
                }
                Section {
                    Picker("Appearance", selection: $appearance) {
                        ForEach(Appearance.allCases) { appearance in
                            Text(verbatim: appearance.title).tag(appearance)
                        }
                    }
                }
                NotificationSection(store: store)
                Section {
                    LabeledContent("Version", value: Self.version)
                    NavigationLink("Licenses") { LicensesView() }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { CloseButton() }
        }
    }

    private var computers: some View {
        Section("Computers") {
            ForEach(store.hosts ?? [], id: \.id) { host in
                NavigationLink {
                    ComputerView(store: store, id: host.id)
                } label: {
                    LabeledContent(host.name, value: host.state)
                }
            }
            Button("Pair Another Computer") { store.sheet = .pair }
        }
    }

    private static var version: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "unknown"
        let build = info?["CFBundleVersion"] as? String ?? "unknown"
        return "\(version) (\(build))"
    }
}

private struct NotificationSection: View {
    let store: Store
    @AppStorage(Setting.notifies) private var notifies = true
    @State private var isDenied = false
    @Environment(\.scenePhase) private var phase

    var body: some View {
        Section {
            Toggle("Notifications", isOn: $notifies)
            if notifies, isDenied {
                Button("Allow Notifications in iOS Settings", action: openSettings)
            }
        } footer: {
            Text("Litter notifies you while it is open or was just closed.")
        }
        .task(id: phase) { read() }
        .onChange(of: notifies) { _, notifies in
            if notifies { store.notifier.askPermission() }
        }
    }

    private func read() {
        store.notifier.readPermission { isDenied = $0 }
    }

    private func openSettings() {
        if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}
