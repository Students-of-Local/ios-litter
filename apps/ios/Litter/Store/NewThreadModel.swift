import Foundation
import Observation

struct NewThreadChoice: Codable, Equatable {
    var host: String?
    var project: String?
    var provider: String?
    var model: String?
    var thinking: String?
    var worktree = false
    var anywhere = false

    static func saved() -> NewThreadChoice {
        guard let data = UserDefaults.standard.data(forKey: Setting.newThread),
              let choice = try? JSONDecoder().decode(NewThreadChoice.self, from: data) else { return NewThreadChoice() }
        return choice
    }
}

@MainActor
@Observable
final class NewThreadModel {
    let draft: Draft
    var choice = NewThreadChoice.saved()
    private(set) var request: String?
    private(set) var error: String?

    init(draft: Draft) {
        self.draft = draft
    }

    func start(on phone: Phone, host: HostView?, catalog: Catalog) {
        remember()
        let project = catalog.project(choice.project)
        let model = catalog.model(choice.provider, choice.model)
        let start = Start(
            project: project?.id,
            prompt: draft.prompt,
            provider: model?.provider,
            model: model?.id,
            thinkingLevel: model.flatMap { $0.thinkingLevels.contains(choice.thinking ?? "") ? choice.thinking : nil },
            workspace: workspace(for: project)
        )
        error = nil
        request = host.map { phone.start(host: $0.id, start: start) }
            ?? phone.startAnywhere(project: project?.name, start: start)
        draft.clear()
    }

    func finish(_ request: String) -> Bool {
        guard request == self.request else { return false }
        self.request = nil
        return true
    }

    func fail(_ request: String, _ message: String, _ prompt: Prompt) {
        if request == self.request {
            self.request = nil
        }
        error = message
        draft.bringBack(prompt)
    }

    func leave() {
        request = nil
        error = nil
    }

    private func workspace(for project: Project?) -> Workspace {
        guard choice.worktree, let project, project.isGit else { return .local }
        return .newWorktree(branch: "local-studio/\(UUID().uuidString.prefix(8).lowercased())", base: nil)
    }

    private func remember() {
        if let data = try? JSONEncoder().encode(choice) {
            UserDefaults.standard.set(data, forKey: Setting.newThread)
        }
    }
}

extension Catalog {
    init(merging catalogs: [Catalog]) {
        self.init()
        for catalog in catalogs {
            for project in catalog.projects where !projects.contains(where: { $0.name == project.name }) {
                projects.append(project)
            }
            for known in catalog.models where model(known.provider, known.id) == nil {
                models.append(known)
            }
        }
    }

    func project(_ id: String?) -> Project? {
        projects.first { $0.id == id }
    }

    func model(_ provider: String?, _ id: String?) -> Model? {
        models.first { $0.provider == provider && $0.id == id }
    }
}
