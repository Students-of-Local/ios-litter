import Foundation
import Observation

struct Attachment: Identifiable, Equatable, Sendable {
    let id: UUID
    let jpeg: Data

    init(jpeg: Data) {
        id = UUID()
        self.jpeg = jpeg
    }
}

struct DraftContent: Codable, Sendable {
    var text: String
    var images: [Data]

    var isEmpty: Bool { text.isEmpty && images.isEmpty }
}

enum DraftFile {
    static func read(_ file: URL) throws -> DraftContent? {
        guard FileManager.default.fileExists(atPath: file.path(percentEncoded: false)) else { return nil }
        return try PropertyListDecoder().decode(DraftContent.self, from: Data(contentsOf: file))
    }

    static func write(_ content: DraftContent, to file: URL) throws {
        if content.isEmpty {
            if FileManager.default.fileExists(atPath: file.path(percentEncoded: false)) {
                try FileManager.default.removeItem(at: file)
            }
            return
        }
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        try encoder.encode(content).write(to: file, options: .atomic)
    }
}

private actor DraftWriter {
    static let shared = DraftWriter()

    func write(_ content: DraftContent, to file: URL) throws {
        try DraftFile.write(content, to: file)
    }
}

@MainActor
@Observable
final class Draft {
    var text: String {
        didSet {
            if text != oldValue { saveSoon() }
        }
    }
    private(set) var images: [Attachment]

    @ObservationIgnored private let file: URL
    @ObservationIgnored private let complain: (String) -> Void
    @ObservationIgnored private var unsaved = false
    @ObservationIgnored private var saver: Task<Void, Never>?

    init(file: URL, complain: @escaping (String) -> Void) {
        self.file = file
        self.complain = complain
        var saved: DraftContent?
        do {
            saved = try DraftFile.read(file)
        } catch {
            complain("Could not read a saved draft: \(error.localizedDescription)")
        }
        text = saved?.text ?? ""
        images = (saved?.images ?? []).map(Attachment.init(jpeg:))
    }

    var isSendable: Bool {
        !images.isEmpty || !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var prompt: Prompt {
        Prompt(text: text, images: images.map { Picture(mimeType: "image/jpeg", data: $0.jpeg) })
    }

    func attach(_ jpeg: Data) {
        images.append(Attachment(jpeg: jpeg))
        saveSoon()
    }

    func remove(_ attachment: Attachment) {
        images.removeAll { $0.id == attachment.id }
        saveSoon()
    }

    func bringBack(_ prompt: Prompt) {
        text = [prompt.text, text].filter { !$0.isEmpty }.joined(separator: "\n\n")
        images = prompt.images.map { Attachment(jpeg: $0.data) } + images
        saveSoon()
    }

    func clear() {
        text = ""
        images = []
        saveSoon()
    }

    func saveNow() {
        guard unsaved else { return }
        do {
            try DraftFile.write(content, to: file)
        } catch {
            complain("Could not save the draft: \(error.localizedDescription)")
        }
    }

    private var content: DraftContent {
        DraftContent(text: text, images: images.map(\.jpeg))
    }

    private func saveSoon() {
        unsaved = true
        guard saver == nil else { return }
        saver = Task {
            await save()
            saver = nil
        }
    }

    private func save() async {
        while unsaved {
            do {
                try await Task.sleep(for: .milliseconds(400))
                unsaved = false
                try await DraftWriter.shared.write(content, to: file)
            } catch {
                unsaved = false
                complain("Could not save the draft: \(error.localizedDescription)")
            }
        }
    }
}

@MainActor
final class Drafts {
    private let folder: URL
    private let complain: (String) -> Void
    private var open: [String: Draft] = [:]

    init(folder: URL, complain: @escaping (String) -> Void) {
        self.folder = folder
        self.complain = complain
    }

    func draft(for key: ThreadKey) -> Draft {
        draft(named: "\(key.host) \(key.thread)")
    }

    func newThread() -> Draft {
        draft(named: "new")
    }

    func saveNow() {
        open.values.forEach { $0.saveNow() }
    }

    func forget(_ host: String) {
        for (name, draft) in open where name.hasPrefix("\(host) ") {
            draft.clear()
            open[name] = nil
        }
        do {
            let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            for file in files where file.lastPathComponent.hasPrefix(Self.fileName("\(host) ")) {
                try FileManager.default.removeItem(at: file)
            }
        } catch {
            complain("Could not remove the drafts: \(error.localizedDescription)")
        }
    }

    private func draft(named name: String) -> Draft {
        if let known = open[name] {
            return known
        }
        let file = folder.appending(path: Self.fileName(name), directoryHint: .notDirectory)
        let draft = Draft(file: file, complain: complain)
        open[name] = draft
        return draft
    }

    private static func fileName(_ name: String) -> String {
        name.unicodeScalars.map { scalar in
            let isPlain = scalar.isASCII && scalar.properties.isAlphabetic || ("0"..."9").contains(scalar)
            return isPlain ? String(scalar) : "_\(String(scalar.value, radix: 16))_"
        }.joined()
    }
}
