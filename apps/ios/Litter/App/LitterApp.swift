import SwiftUI

@main
struct LitterApp: App {
    @State private var launch = Launch.open()
    @AppStorage(Setting.appearance) private var appearance = Appearance.system

    var body: some Scene {
        WindowGroup {
            LaunchView(launch: $launch)
                .preferredColorScheme(appearance.scheme)
        }
        .commands {
            ThreadCommands(store: launch.store)
        }
    }
}

@MainActor
enum Launch {
    case ready(Store)
    case failed(String)

    static func open() -> Launch {
        do {
            return .ready(try Store(folders: Folders.prepare(), identity: Keychain.identity()))
        } catch PhoneError.Storage(let message) {
            return .failed("Could not open Litter's storage: \(message)")
        } catch PhoneError.Identity(let message) {
            return .failed("Could not read this device's key: \(message)")
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    var store: Store? {
        if case .ready(let store) = self { store } else { nil }
    }
}

private struct LaunchView: View {
    @Binding var launch: Launch

    var body: some View {
        switch launch {
        case .ready(let store):
            RootView(store: store)
        case .failed(let message):
            ContentUnavailableView {
                Label("Litter could not start", systemImage: "exclamationmark.triangle")
            } description: {
                Text(verbatim: message)
            } actions: {
                Button("Try Again") { launch = Launch.open() }
            }
        }
    }
}

private struct ThreadCommands: Commands {
    let store: Store?

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Thread") { store?.composeNew() }
                .keyboardShortcut("n")
        }
        CommandMenu("Thread") {
            Button("Search Threads") { store?.search() }
                .keyboardShortcut("f")
            Button("Back to Threads") { store?.show(nil) }
                .keyboardShortcut("[")
            Button("Stop") { store?.stopRun() }
                .keyboardShortcut(".")
        }
    }
}
