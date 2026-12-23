import SwiftUI

struct ThreadView: View {
    let store: Store
    @Bindable var thread: ThreadModel
    @State private var prompt: ThreadPrompt?

    var body: some View {
        VStack(spacing: 0) {
            Transcript(thread: thread, rows: thread.rows, goal: thread.goal)
                .ignoresSafeArea(.container, edges: .top)
                .overlay { placeholder }
                .overlay(alignment: .bottom) { JumpButton(thread: thread) }
            ThreadBar(store: store, thread: thread)
        }
        .navigationTitle(subject.title)
        .navigationSubtitle(place)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbar }
        .modifier(ThreadPrompts(store: store, prompt: $prompt))
        .sheet(item: $thread.sheet) { sheet in
            ThreadSheetView(store: store, thread: thread, sheet: sheet)
                .overlay(alignment: .top) { NoticeStack(store: store) }
        }
    }

    private var subject: ThreadSubject { store.subject(for: thread) }

    private var place: String {
        let project = store.catalogs[thread.key.host]?.project(thread.info?.project)?.name
        return [project, thread.info?.branch]
            .compactMap(\.self)
            .joined(separator: " \u{00B7} ")
    }

    @ViewBuilder private var placeholder: some View {
        if thread.rows.isEmpty {
            Text(verbatim: thread.isLive ? "No messages yet" : "Loading the thread\u{2026}")
                .font(Design.Face.detail)
                .foregroundStyle(.secondary)
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            if !thread.agents.isEmpty {
                Button("Subagents", systemImage: "person.2") { thread.sheet = .agents }
            }
            ThreadMenu(store: store, thread: thread, subject: subject, prompt: $prompt)
        }
    }
}

private struct JumpButton: View {
    let thread: ThreadModel

    var body: some View {
        if !thread.atEnd {
            Button {
                thread.jumpToEnd()
            } label: {
                Image(systemName: "arrow.down")
                    .touchTarget()
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .accessibilityLabel("Jump to latest")
            .padding(.bottom, Design.Space.small)
        }
    }
}

private struct ThreadMenu: View {
    let store: Store
    let thread: ThreadModel
    let subject: ThreadSubject
    @Binding var prompt: ThreadPrompt?

    var body: some View {
        Menu("Thread Menu", systemImage: "ellipsis") {
            Section {
                Button(modelTitle, systemImage: "cpu") { thread.sheet = .models }
                if let info = thread.info, !info.thinkingLevels.isEmpty {
                    ThinkingPicker(thread: thread, info: info)
                }
                Button("Changes", systemImage: "plus.forwardslash.minus") { thread.sheet = .changes }
            }
            Section {
                Button("Compact", systemImage: "arrow.down.right.and.arrow.up.left") {
                    thread.act(.compact(thread: thread.key.thread))
                }
                Button("Undo Last Turn\u{2026}", systemImage: "arrow.uturn.backward") { prompt = .undo(subject) }
            }
            .disabled(thread.info?.busy ?? true)
            ThreadMenuItems(store: store, subject: subject, prompt: $prompt)
        }
    }

    private var modelTitle: String {
        guard let name = thread.info?.modelName ?? thread.info?.model else { return "Model\u{2026}" }
        return "Model: \(name)"
    }
}

private struct ThinkingPicker: View {
    let thread: ThreadModel
    let info: Thread

    var body: some View {
        Picker("Thinking Level", systemImage: "brain", selection: level) {
            ForEach(info.thinkingLevels, id: \.self) { level in
                Text(verbatim: level.capitalized).tag(level)
            }
        }
        .pickerStyle(.menu)
    }

    private var level: Binding<String> {
        Binding(
            get: { info.thinkingLevel },
            set: { thread.act(.setThinking(thread: thread.key.thread, level: $0)) }
        )
    }
}

private struct ThreadSheetView: View {
    let store: Store
    let thread: ThreadModel
    let sheet: ThreadSheet

    var body: some View {
        switch sheet {
        case .item(let model):
            ItemDetail(store: store, thread: thread, model: model)
        case .image(let request):
            PictureView(store: store, thread: thread, request: request)
        case .changes:
            ChangesView(store: store, thread: thread)
        case .agents:
            AgentsView(thread: thread)
        case .models:
            NavigationStack {
                ModelPicker(
                    models: store.catalogs[thread.key.host]?.models ?? [],
                    provider: thread.info?.provider,
                    model: thread.info?.model,
                    choose: choose
                )
                .toolbar { CloseButton() }
            }
            .presentationDetents([.medium, .large])
        }
    }

    private func choose(_ model: Model) {
        thread.act(.setModel(thread: thread.key.thread, provider: model.provider, model: model.id))
        thread.sheet = nil
    }
}
