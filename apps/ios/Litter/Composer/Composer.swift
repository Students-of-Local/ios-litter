import SwiftUI

struct Composer: View {
    let store: Store
    @Bindable var draft: Draft
    let host: String
    let project: String?
    var isBusy = false
    var isEnabled = true
    var focusesOnAppear = false
    let chooseModel: () -> Void
    let send: (Delivery) -> Void
    let stop: () -> Void
    @AppStorage(Setting.steers) private var steers = false
    @State private var sends = 0
    @State private var stops = 0

    var body: some View {
        VStack(alignment: .leading, spacing: Design.Space.small) {
            if let typed {
                SlashList(store: store, host: host, project: project, typed: typed, choose: choose)
            }
            if !draft.images.isEmpty {
                AttachmentStrip(draft: draft)
            }
            HStack(alignment: .bottom, spacing: Design.Space.tight) {
                AttachButton(draft: draft) { store.post(.error, $0) }
                field
                if isBusy {
                    StopButton(stop: stopRun)
                }
                SendButton(isBusy: isBusy, steers: $steers, send: submit)
                    .disabled(!canSend)
            }
        }
        .sensoryFeedback(.impact, trigger: sends)
        .sensoryFeedback(.impact, trigger: stops)
    }

    private var field: some View {
        ComposerField(text: $draft.text, focusesOnAppear: focusesOnAppear) {
            submit(isBusy ? (steers ? .steer : .queue) : .default)
        }
        .overlay(alignment: .topLeading) {
            if draft.text.isEmpty {
                Text("Message")
                    .font(Design.Face.body)
                    .foregroundStyle(.secondary)
                    .padding(.leading, 9)
                    .padding(.top, 11)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: Design.Size.touch)
        .background(Design.fill, in: .rect(cornerRadius: Design.Size.bubbleRadius))
    }

    private var canSend: Bool { isEnabled && draft.isSendable }

    private var typed: String? {
        guard draft.text.hasPrefix("/"), !draft.text.contains(where: \.isWhitespace) else { return nil }
        return String(draft.text.dropFirst())
    }

    private func choose(_ command: Slash) {
        if command.name == "model" {
            draft.text = ""
            chooseModel()
        } else {
            draft.text = "/\(command.name) "
        }
    }

    private func submit(_ delivery: Delivery) {
        guard canSend else { return }
        sends += 1
        send(delivery)
    }

    private func stopRun() {
        stops += 1
        stop()
    }
}

private struct SendButton: View {
    let isBusy: Bool
    @Binding var steers: Bool
    let send: (Delivery) -> Void

    var body: some View {
        button
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.circle)
            .frame(minWidth: Design.Size.touch, minHeight: Design.Size.touch)
    }

    @ViewBuilder private var button: some View {
        if isBusy {
            Menu {
                Button("Queue After This Turn", systemImage: "text.append") { choose(steers: false) }
                Button("Steer This Turn", systemImage: "arrow.turn.down.right") { choose(steers: true) }
            } label: {
                Image(systemName: steers ? "arrow.turn.down.right" : "text.append")
            } primaryAction: {
                send(steers ? .steer : .queue)
            }
            .menuStyle(.button)
            .accessibilityLabel(steers ? "Steer" : "Queue")
            .accessibilityHint("Hold to choose between queue and steer")
        } else {
            Button {
                send(.default)
            } label: {
                Image(systemName: "arrow.up")
            }
            .accessibilityLabel("Send")
        }
    }

    private func choose(steers: Bool) {
        self.steers = steers
        send(steers ? .steer : .queue)
    }
}

private struct StopButton: View {
    let stop: () -> Void

    var body: some View {
        Button(action: stop) {
            Image(systemName: "stop.fill")
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.circle)
        .frame(minWidth: Design.Size.touch, minHeight: Design.Size.touch)
        .accessibilityLabel("Stop")
    }
}
