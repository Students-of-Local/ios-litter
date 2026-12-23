import Foundation
import Network

@MainActor
final class NetworkWatch {
    private let monitor = NWPathMonitor()
    private var known: NWPath?
    private let changed: () -> Void

    init(changed: @escaping () -> Void) {
        self.changed = changed
        monitor.pathUpdateHandler = { @Sendable [weak self] path in
            Task { @MainActor in
                self?.see(path)
            }
        }
        monitor.start(queue: DispatchQueue(label: "com.sigkitten.litter.network"))
    }

    private func see(_ path: NWPath) {
        let before = known
        known = path
        if let before, before != path {
            changed()
        }
    }
}
