import SwiftUI

struct ThreadBar: View {
    let store: Store
    let thread: ThreadModel

    var body: some View {
        VStack(alignment: .leading, spacing: Design.Space.small) {
            ConnectionLines(store: store, only: thread.key.host)
            VStack(alignment: .leading, spacing: Design.Space.small) {
                RunLine(thread: thread)
                if !thread.queued.isEmpty {
                    QueueList(thread: thread)
                }
                Composer(
                    store: store,
                    draft: thread.draft,
                    host: thread.key.host,
                    project: thread.info?.project,
                    isBusy: thread.info?.busy ?? false,
                    chooseModel: { thread.sheet = .models },
                    send: send,
                    stop: thread.stop
                )
            }
            .padding(.horizontal, Design.Space.medium)
        }
        .padding(.vertical, Design.Space.small)
        .readingColumn()
    }

    private func send(_ delivery: Delivery) {
        thread.send(thread.draft.prompt, delivery)
        thread.draft.clear()
    }
}

private struct RunLine: View {
    let thread: ThreadModel

    var body: some View {
        if let info = thread.info, info.busy || info.compacting {
            HStack(spacing: Design.Space.small) {
                Image(systemName: "hourglass")
                    .foregroundStyle(Design.running)
                    .accessibilityHidden(true)
                clock(info)
                    .layoutPriority(1)
                if let step = thread.step {
                    Text(verbatim: step)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            .font(Design.Face.detail.monospacedDigit())
            .foregroundStyle(.secondary)
            .accessibilityElement(children: .combine)
        }
    }

    @ViewBuilder private func clock(_ info: Thread) -> some View {
        if let started = info.runStartedAt {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                Text(verbatim: "\(title(info)) \(Format.elapsed(since: started, now: context.date))")
            }
        } else {
            Text(verbatim: title(info))
        }
    }

    private func title(_ info: Thread) -> String {
        if info.compacting { return "Compacting" }
        if info.retryAttempt > 0 { return "Retrying, attempt \(info.retryAttempt)" }
        return "Working"
    }
}

private struct QueueList: View {
    let thread: ThreadModel

    private static let tallest: CGFloat = 200

    var body: some View {
        ScrollView {
            VStack(spacing: Design.Space.tight) {
                ForEach(thread.queued, id: \.id) { message in
                    QueuedRow(thread: thread, message: message)
                }
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(maxHeight: Self.tallest)
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct QueuedRow: View {
    let thread: ThreadModel
    let message: Queued

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: message.text)
                    .font(Design.Face.detail)
                    .lineLimit(2)
                Text(verbatim: state)
                    .font(Design.Face.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button("Send Now", systemImage: "arrow.up") {
                thread.act(.sendQueuedNow(thread: thread.key.thread, queued: message.id))
            }
            .frame(minWidth: Design.Size.touch, minHeight: Design.Size.touch)
            Button("Remove", systemImage: "xmark") {
                thread.act(.removeQueued(thread: thread.key.thread, queued: message.id))
            }
            .frame(minWidth: Design.Size.touch, minHeight: Design.Size.touch)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .disabled(message.sending)
        .padding(.leading, Design.Space.medium)
        .background(Design.surface, in: .rect(cornerRadius: Design.Size.cardRadius))
    }

    private var state: String {
        if message.sending { return "Sending\u{2026}" }
        return message.steering ? "Steers this turn" : "Queued"
    }
}
