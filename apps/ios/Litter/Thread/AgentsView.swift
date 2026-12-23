import SwiftUI

struct AgentsView: View {
    let thread: ThreadModel

    var body: some View {
        NavigationStack {
            List(thread.agents, id: \.id) { agent in
                AgentRow(thread: thread, agent: agent)
            }
            .navigationTitle("Subagents")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { CloseButton() }
        }
        .presentationDetents([.medium, .large])
    }
}

private struct AgentRow: View {
    let thread: ThreadModel
    let agent: Agent
    @State private var isOpen = false

    var body: some View {
        VStack(alignment: .leading, spacing: Design.Space.tight) {
            HStack(alignment: .firstTextBaseline, spacing: Design.Space.small) {
                Text(verbatim: agent.title)
                    .font(Design.Face.body)
                    .lineLimit(3)
                Spacer(minLength: Design.Space.small)
                if agent.running {
                    Button("Stop", role: .destructive, action: cancel)
                        .buttonStyle(.borderless)
                        .frame(minHeight: Design.Size.touch)
                }
            }
            state
            if let answer = agent.answer, !answer.isEmpty {
                FoldButton(title: "Answer", isOpen: isOpen) { isOpen.toggle() }
                if isOpen {
                    MarkdownText(text: answer)
                }
            }
        }
    }

    private var state: some View {
        HStack(spacing: Design.Space.small) {
            Label(agent.status, systemImage: agent.running ? "hourglass" : "circle")
                .labelStyle(.titleOnly)
            if agent.running, let started = agent.startedAt {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text(verbatim: Format.elapsed(since: started, now: context.date))
                }
            }
            if agent.running, let tool = agent.currentTool {
                Text(verbatim: tool)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
        .font(Design.Face.numbers)
        .foregroundStyle(.secondary)
    }

    private func cancel() {
        thread.act(.cancelAgent(thread: thread.key.thread, agent: agent.id))
    }
}
