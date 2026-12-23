import Foundation

extension AskFailure {
    static let unexpected = AskFailure(message: "The computer sent an answer to another question.")
}

@MainActor
func askEach(_ hosts: [String], _ ask: @escaping @MainActor (String) async -> Void) async {
    await withTaskGroup(of: Void.self) { group in
        for host in hosts {
            group.addTask { await ask(host) }
        }
    }
}

struct ItemText: Sendable {
    let arguments: String
    let output: String
    let diff: String?
}

extension Store {
    func text(of index: UInt64, in key: ThreadKey) async throws -> ItemText {
        let answer = try await ask(key.host, .item(thread: key.thread, index: index))
        guard case .item(let arguments, let output, let diff) = answer else { throw AskFailure.unexpected }
        return ItemText(arguments: arguments, output: output, diff: diff)
    }

    func picture(_ source: ImageSource, in key: ThreadKey) async throws -> Data {
        let answer = try await ask(key.host, .image(thread: key.thread, source: source))
        guard case .image(let image) = answer else { throw AskFailure.unexpected }
        return image.data
    }

    func diff(_ changes: Changes, in key: ThreadKey) async throws -> [DiffFile] {
        let answer = try await ask(key.host, .diff(thread: key.thread, changes: changes))
        guard case .diff(let files) = answer else { throw AskFailure.unexpected }
        return files
    }

    func hits(for text: String, on host: String) async throws -> [Hit] {
        let answer = try await ask(host, .search(text: text))
        guard case .search(let hits) = answer else { throw AskFailure.unexpected }
        return hits
    }

    func commands(for project: String?, on host: String) async throws -> [Slash] {
        let answer = try await ask(host, .commands(project: project))
        guard case .commands(let commands) = answer else { throw AskFailure.unexpected }
        return commands
    }

    func machines(on host: String) async throws -> [Machine] {
        let answer = try await ask(host, .fleet)
        guard case .fleet(let machines) = answer else { throw AskFailure.unexpected }
        return machines
    }
}
