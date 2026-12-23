import Foundation

struct Folders: Sendable {
    let phone: URL
    let drafts: URL

    static func prepare() throws -> Folders {
        var root = URL.applicationSupportDirectory.appending(path: "Litter", directoryHint: .isDirectory)
        let folders = Folders(
            phone: root.appending(path: "phone", directoryHint: .isDirectory),
            drafts: root.appending(path: "drafts", directoryHint: .isDirectory)
        )
        for folder in [folders.phone, folders.drafts] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try root.setResourceValues(values)
        return folders
    }
}
