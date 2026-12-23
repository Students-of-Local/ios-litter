import SwiftUI

private struct License: Decodable, Identifiable, Sendable {
    let title: String
    let packages: [String]
    let text: String

    var id: String { title + (packages.first ?? "") }

    @concurrent
    static func load() async throws -> [License] {
        guard let file = Bundle.main.url(forResource: "licenses", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try JSONDecoder().decode([License].self, from: Data(contentsOf: file))
    }
}

struct LicensesView: View {
    @State private var licenses = Loading<[License]>.waiting

    var body: some View {
        List {
            switch licenses {
            case .waiting:
                WaitingLine()
            case .failed(let message):
                FailureLine(message: message)
            case .ready(let licenses):
                ForEach(licenses) { license in
                    NavigationLink {
                        LicenseText(license: license)
                    } label: {
                        LicenseRow(license: license)
                    }
                }
            }
        }
        .navigationTitle("Licenses")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            do {
                licenses = .ready(try await License.load())
            } catch {
                licenses = .failed(error.localizedDescription)
            }
        }
    }
}

private struct LicenseRow: View {
    let license: License

    var body: some View {
        VStack(alignment: .leading, spacing: Design.Space.hair) {
            Text(verbatim: license.packages.joined(separator: ", "))
                .font(Design.Face.body)
                .lineLimit(3)
            Text(verbatim: license.title)
                .font(Design.Face.caption)
                .foregroundStyle(.secondary)
        }
    }
}

private struct LicenseText: View {
    let license: License

    var body: some View {
        ScrollView {
            LongText(text: license.text)
                .padding(Design.Space.large)
                .readingColumn()
        }
        .navigationTitle(license.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
