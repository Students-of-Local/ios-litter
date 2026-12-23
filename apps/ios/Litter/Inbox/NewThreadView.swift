import SwiftUI

struct NewThreadView: View {
    let store: Store
    @Bindable var new: NewThreadModel
    @State private var picksModel = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Form {
                    choices
                    status
                }
                if let host {
                    composer(host)
                }
            }
            .navigationTitle("New Thread")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { CloseButton() }
            .navigationDestination(isPresented: $picksModel) { models }
        }
        .onDisappear { new.leave() }
    }

    private var hosts: [HostView] { store.hosts ?? [] }

    private var host: HostView? {
        if isAnywhere, let online = hosts.first(where: \.isOnline) { return online }
        return hosts.first { $0.id == new.choice.host } ?? hosts.first
    }

    private var isAnywhere: Bool { new.choice.anywhere && hosts.count > 1 }

    private var catalog: Catalog {
        if isAnywhere {
            return Catalog(merging: store.onlineHosts.compactMap { store.catalogs[$0] })
        }
        return host.flatMap { store.catalogs[$0.id] } ?? Catalog()
    }

    private var project: Project? { catalog.project(new.choice.project) }

    private var model: Model? { catalog.model(new.choice.provider, new.choice.model) }

    private var choices: some View {
        Section {
            if hosts.count > 1 {
                Picker("Computer", selection: hostID) {
                    Text("Least busy").tag(String?.none)
                    ForEach(hosts, id: \.id) { host in
                        Text(verbatim: host.name).tag(Optional(host.id))
                    }
                }
            }
            Picker("Project", selection: projectID) {
                Text("No project").tag(String?.none)
                ForEach(catalog.projects, id: \.id) { project in
                    Text(verbatim: project.name).tag(Optional(project.id))
                }
            }
            Button {
                picksModel = true
            } label: {
                LabeledContent("Model", value: model?.name ?? "Computer's default")
            }
            if let model, !model.thinkingLevels.isEmpty {
                Picker("Thinking Level", selection: thinking(for: model)) {
                    Text("Default").tag(String?.none)
                    ForEach(model.thinkingLevels, id: \.self) { level in
                        Text(verbatim: level.capitalized).tag(Optional(level))
                    }
                }
            }
            if project?.isGit == true {
                Picker("Work in", selection: $new.choice.worktree) {
                    Text("Local").tag(false)
                    Text("New worktree").tag(true)
                }
                .pickerStyle(.segmented)
            }
        }
    }

    @ViewBuilder private var status: some View {
        if let error = new.error {
            FailureLine(message: error)
        }
        if new.request != nil {
            WaitingLine(text: host?.isOnline == true ? "Starting\u{2026}" : "Starts once connected.")
        } else if let host, !host.isOnline {
            WaitingLine(
                text: isAnywhere
                    ? "No computer is connected."
                    : "\(host.name) is not connected. The thread starts once it is."
            )
        }
    }

    private var models: some View {
        ModelPicker(models: catalog.models, provider: model?.provider, model: model?.id) { model in
            new.choice.provider = model.provider
            new.choice.model = model.id
            picksModel = false
        }
    }

    private func composer(_ host: HostView) -> some View {
        Composer(
            store: store,
            draft: new.draft,
            host: host.id,
            project: project?.id,
            isEnabled: new.request == nil && !(isAnywhere && !host.isOnline),
            focusesOnAppear: true,
            chooseModel: { picksModel = true },
            send: { _ in
                if !isAnywhere {
                    new.choice.host = host.id
                }
                new.start(on: store.phone, host: isAnywhere ? nil : host, catalog: catalog)
            },
            stop: {}
        )
        .padding(.horizontal, Design.Space.medium)
        .padding(.vertical, Design.Space.small)
        .readingColumn()
    }

    private var hostID: Binding<String?> {
        Binding(
            get: { isAnywhere ? nil : host?.id },
            set: { id in
                new.choice.anywhere = id == nil
                new.choice.host = id ?? new.choice.host
            }
        )
    }

    private var projectID: Binding<String?> {
        Binding(get: { project?.id }, set: { new.choice.project = $0 })
    }

    private func thinking(for model: Model) -> Binding<String?> {
        Binding(
            get: { new.choice.thinking.flatMap { model.thinkingLevels.contains($0) ? $0 : nil } },
            set: { new.choice.thinking = $0 }
        )
    }
}
