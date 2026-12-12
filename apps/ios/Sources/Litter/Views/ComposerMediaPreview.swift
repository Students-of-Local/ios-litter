import AVFoundation
import Combine
import SwiftUI

extension ComposerFileAttachment {
    var mediaURL: URL? {
        guard let url = pickedURL, url.playbackMIME != nil else { return nil }
        return url
    }
}

private extension URL {
    var playbackMIME: String? {
        guard isFileURL, (host ?? "").isEmpty else { return nil }
        switch pathExtension.lowercased() {
        case "mp3": return "audio/mpeg"
        case "m4a": return "audio/mp4"
        case "wav": return "audio/wav"
        case "mp4": return "video/mp4"
        case "mov": return "video/quicktime"
        default: return nil
        }
    }
}

@MainActor @Observable
final class ComposerPlayback {
    private(set) var player: AVPlayer?
    private(set) var duration = 0.0
    private(set) var video = false
    private(set) var failed = false
    private var source: AVURLAsset?
    private var scopedURL: URL?

    func load(_ url: URL) async {
        close()
        failed = false
        guard !Task.isCancelled, let mime = url.playbackMIME else { return fail() }
        if url.startAccessingSecurityScopedResource() { scopedURL = url }
        let asset = AVURLAsset(url: url, options: [
            AVURLAssetOverrideMIMETypeKey: mime,
            AVURLAssetReferenceRestrictionsKey: AVAssetReferenceRestrictions.forbidAll.rawValue
        ])
        source = asset
        do {
            let (length, playable, tracks) = try await asset.load(.duration, .isPlayable, .tracks)
            for track in tracks {
                try Task.checkCancellation()
                guard try await track.load(.isSelfContained) else { throw CocoaError(.fileReadCorruptFile) }
            }
            guard source === asset else { return }
            try Task.checkCancellation()
            guard playable, length.seconds.isFinite, length.seconds > 0,
                  tracks.contains(where: { $0.mediaType == .audio || $0.mediaType == .video }) else {
                return fail()
            }
            video = tracks.contains { $0.mediaType == .video }
            duration = length.seconds
            let playback = AVPlayer(playerItem: AVPlayerItem(asset: asset))
            playback.allowsExternalPlayback = false
            player = playback
        } catch {
            if source === asset { fail() }
        }
    }

    func fail() {
        close()
        failed = true
    }

    func close() {
        player?.pause()
        player?.replaceCurrentItem(with: nil)
        player = nil
        source?.cancelLoading()
        source = nil
        scopedURL?.stopAccessingSecurityScopedResource()
        scopedURL = nil
    }
}

struct ComposerMediaPreview: View {
    let url: URL
    let dismiss: () -> Void
    @Environment(\.scenePhase) private var scenePhase
    @State private var playback = ComposerPlayback()

    var body: some View {
        VStack(spacing: LitterSpace.xs) {
            HStack {
                Image(systemName: playback.video ? "film" : "waveform")
                    .foregroundStyle(LitterTheme.accent)
                Text(url.lastPathComponent)
                    .litterFont(size: 15, weight: .semibold)
                    .foregroundStyle(LitterTheme.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer()
                Button(action: dismiss) {
                    Image(systemName: "xmark")
                        .foregroundStyle(LitterTheme.meta)
                        .frame(width: LitterSpace.hitTarget, height: LitterSpace.hitTarget)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Close media preview")
            }
            if let player = playback.player, let item = player.currentItem {
                if playback.video {
                    ComposerVideoSurface(player: player)
                        .frame(height: 154)
                        .clipShape(RoundedRectangle(cornerRadius: LitterRadius.raised))
                }
                ComposerTransport(player: player, duration: playback.duration)
                    .onReceive(item.publisher(for: \.status).receive(on: DispatchQueue.main)) { status in
                        if status == .failed { playback.fail() }
                    }
                    .onReceive(NotificationCenter.default.publisher(for: AVPlayerItem.failedToPlayToEndTimeNotification, object: item).receive(on: DispatchQueue.main)) { _ in
                        playback.fail()
                    }
            } else if playback.failed {
                Text("Cannot play this file. Check its format and availability.")
                    .litterMeta()
            } else {
                ProgressView("Opening media…")
            }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, LitterSpace.m)
        .padding(.bottom, LitterSpace.s)
        .background(LitterTheme.raised, in: RoundedRectangle(cornerRadius: LitterRadius.raised))
        .task { await playback.load(url) }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                playback.close()
                dismiss()
            }
        }
        .onDisappear {
            playback.close()
            dismiss()
        }
    }
}

private struct ComposerVideoSurface: UIViewRepresentable {
    let player: AVPlayer

    func makeUIView(context: Context) -> PlayerContainerView {
        let view = PlayerContainerView()
        let layer = AVPlayerLayer(player: player)
        view.layer.addSublayer(layer)
        view.playerLayer = layer
        return view
    }

    func updateUIView(_ view: PlayerContainerView, context: Context) {
        view.playerLayer?.player = player
    }
}

private struct ComposerTransport: View {
    let player: AVPlayer
    let duration: Double
    @State private var playing = false
    @State private var seek: Double?

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.25, paused: !playing)) { _ in
            let elapsed = player.currentTime().seconds
            let time = seek ?? (elapsed.isFinite ? max(0, min(elapsed, duration)) : 0)
            HStack(spacing: LitterSpace.s) {
                Button {
                    if playing {
                        player.pause()
                    } else {
                        if time >= duration { player.seek(to: .zero) }
                        player.play()
                    }
                } label: {
                    Image(systemName: playing ? "pause.fill" : "play.fill")
                        .frame(width: LitterSpace.hitTarget, height: LitterSpace.hitTarget)
                        .foregroundStyle(LitterTheme.accent)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(playing ? "Pause" : "Play")
                Slider(value: Binding(get: { time }, set: { seek = $0 }), in: 0...duration, onEditingChanged: { editing in
                    guard !editing, let target = seek else { return }
                    player.seek(to: CMTime(seconds: target, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero) { _ in
                        Task { @MainActor in
                            if seek == target { seek = nil }
                        }
                    }
                })
                .tint(LitterTheme.accent)
                .accessibilityLabel("Playback position")
                .accessibilityValue(clock(time))
                Text("\(clock(time)) / \(clock(duration))")
                    .litterMeta()
                    .monospacedDigit()
                    .fixedSize()
            }
        }
        .onReceive(player.publisher(for: \.timeControlStatus).receive(on: DispatchQueue.main)) { playing = $0 != .paused }
    }

    private func clock(_ seconds: Double) -> String {
        Duration.seconds(seconds.rounded(.down)).formatted(.time(pattern: .minuteSecond))
    }
}
