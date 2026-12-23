import AVFoundation
import SwiftUI
import VisionKit

struct PairView: View {
    let store: Store
    @State private var camera = CameraState.asking
    @State private var scanned: String?

    var body: some View {
        VStack(spacing: Design.Space.large) {
            if case .offered(let offer, let link) = store.pairing {
                OfferView(offer: offer, pair: { store.pair(link) }, cancel: store.leavePairing)
            } else {
                scan
            }
        }
        .padding(Design.Space.large)
        .navigationTitle("Pair a Computer")
        .navigationBarTitleDisplayMode(.inline)
        .task { camera = await CameraState.current() }
        .onDisappear { store.leavePairing() }
    }

    @ViewBuilder private var scan: some View {
        Text("Scan the code from Local Studio: Settings > Phone > Pair a Phone.")
            .font(Design.Face.body)
            .frame(maxWidth: .infinity, alignment: .leading)
        scanner
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Design.surface)
            .clipShape(.rect(cornerRadius: Design.Size.cardRadius))
        progress
        Button("Paste Link", systemImage: "doc.on.clipboard", action: paste)
            .buttonStyle(.bordered)
            .controlSize(.large)
            .disabled(store.pairing == .working)
    }

    @ViewBuilder private var scanner: some View {
        switch camera {
        case .asking:
            Color.clear
        case .scanner:
            CodeScanner(found: take) { camera = .capture }
        case .capture:
            CodeCaptureView(found: take) { camera = .failed($0) }
        case .failed(let message):
            FailureLine(message: message)
                .padding(Design.Space.large)
        case .denied:
            VStack(spacing: Design.Space.medium) {
                Text("Litter may not use the camera.")
                Button("Open Settings", action: openSettings)
                    .frame(minHeight: Design.Size.touch)
            }
        case .missing:
            Text("This device has no camera. Paste the link instead.")
                .foregroundStyle(.secondary)
                .padding(Design.Space.large)
        }
    }

    @ViewBuilder private var progress: some View {
        switch store.pairing {
        case .idle, .offered:
            EmptyView()
        case .working:
            WaitingLine(text: "Pairing\u{2026}")
        case .failed(let message):
            FailureLine(message: message)
        }
    }

    private func take(_ link: String) {
        guard store.pairing != .working, link != scanned else { return }
        scanned = link
        store.pair(link)
    }

    private func paste() {
        store.pair(UIPasteboard.general.string ?? "")
    }

    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}

private struct OfferView: View {
    let offer: Offer
    let pair: () -> Void
    let cancel: () -> Void

    var body: some View {
        Form {
            Section {
                LabeledContent("Computer", value: offer.name)
                ForEach(offer.routes, id: \.self) { route in
                    Text(verbatim: route)
                        .font(Design.Face.code)
                }
            } footer: {
                Text("A link asked to pair this device. Pair only if you made that link on your own computer: it receives everything you send to it.")
            }
            Section {
                Button("Pair", action: pair)
                Button("Cancel", role: .cancel, action: cancel)
            }
        }
    }
}

enum CameraState {
    case asking
    case scanner
    case capture
    case denied
    case missing
    case failed(String)

    @MainActor
    static func current() async -> CameraState {
        guard AVCaptureDevice.default(for: .video) != nil else { return .missing }
        guard await AVCaptureDevice.requestAccess(for: .video) else { return .denied }
        return DataScannerViewController.isSupported && DataScannerViewController.isAvailable ? .scanner : .capture
    }
}
