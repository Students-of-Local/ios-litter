import SwiftUI

struct ToolCall {
    let call: String
    let name: String
    let kind: ToolKind
    let summary: String
    let arguments: Clip
    let state: ToolState
    let output: Clip
    let thumbnails: [Thumbnail]
    let images: UInt32
    let file: FileStat?
    let startedAt: Int64?
    let endedAt: Int64?

    init?(_ item: Item) {
        guard case .tool(
            let call, let name, let kind, let summary, let arguments, let state,
            let output, let thumbnails, let images, let file, let startedAt, let endedAt
        ) = item.kind else { return nil }
        self.call = call
        self.name = name
        self.kind = kind
        self.summary = summary
        self.arguments = arguments
        self.state = state
        self.output = output
        self.thumbnails = thumbnails
        self.images = images
        self.file = file
        self.startedAt = startedAt
        self.endedAt = endedAt
    }

    var title: String { summary.isEmpty ? name : summary }

    var isRunning: Bool { state == .running || state == .pending }

    var isClipped: Bool { arguments.isClipped || output.isClipped }

    var pictures: [PictureRequest] {
        PictureRequest.list(count: images, thumbnails: thumbnails) { .tool(call: call, index: $0) }
    }
}

extension Clip {
    var isClipped: Bool { size > UInt64(text.utf8.count) }
}

extension PictureRequest {
    static func list(
        count: UInt32,
        thumbnails: [Thumbnail],
        source: (UInt32) -> ImageSource?
    ) -> [PictureRequest] {
        let isWhole = thumbnails.count == Int(count)
        return (0..<count).map { index in
            PictureRequest(source: source(index), thumbnail: isWhole ? thumbnails[Int(index)].data : nil)
        }
    }
}

enum ToolSummary {
    static func text(_ calls: [ToolCall]) -> String {
        let text = calls.map(\.kind).uniqued(by: \.self).map { kind in
            kind.phrase(count(calls.filter { $0.kind == kind }, of: kind))
        }.joined(separator: ", ")
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    private static func count(_ calls: [ToolCall], of kind: ToolKind) -> Int {
        let files = kind == .edit ? calls.compactMap { $0.file?.path } : []
        return calls.count - files.count + Set(files).count
    }
}

extension ToolKind {
    var symbol: String {
        switch self {
        case .read: "eye"
        case .edit: "pencil"
        case .command: "terminal"
        case .search: "magnifyingglass"
        case .web: "globe"
        case .agent: "person"
        case .computer: "desktopcomputer"
        case .other: "wrench"
        }
    }

    fileprivate func phrase(_ count: Int) -> String {
        switch self {
        case .read: "read \(Format.count(count, "file"))"
        case .edit: "edited \(Format.count(count, "file"))"
        case .command: "ran \(Format.count(count, "command"))"
        case .search: "searched \(Format.count(count, "time"))"
        case .web: "opened \(Format.count(count, "page"))"
        case .agent: "started \(Format.count(count, "agent"))"
        case .computer: "used the computer \(Format.count(count, "time"))"
        case .other: "used \(Format.count(count, "tool"))"
        }
    }
}

extension ToolState {
    var mark: StatusMark? {
        switch self {
        case .pending, .running: StatusMark(symbol: "hourglass", title: "Running", color: Design.running)
        case .succeeded: nil
        case .failed: StatusMark(symbol: "xmark", title: "Failed", color: Design.bad)
        case .aborted: StatusMark(symbol: "stop", title: "Stopped", color: .secondary)
        }
    }
}
