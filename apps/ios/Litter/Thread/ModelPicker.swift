import SwiftUI

struct ModelPicker: View {
    let models: [Model]
    let provider: String?
    let model: String?
    let choose: (Model) -> Void
    @State private var query = ""

    var body: some View {
        List {
            section("Favorites", matches.filter(\.favorite))
            ForEach(providers, id: \.self) { provider in
                section(provider, matches.filter { $0.provider == provider && !$0.favorite })
            }
        }
        .overlay {
            if models.isEmpty {
                ContentUnavailableView(
                    "No Models",
                    systemImage: "cpu",
                    description: Text("Add a provider in Local Studio on the computer.")
                )
            } else if matches.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .searchable(text: $query, prompt: "Search models")
        .navigationTitle("Model")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var matches: [Model] {
        guard !query.isEmpty else { return models }
        return models.filter {
            $0.name.localizedCaseInsensitiveContains(query) || $0.id.localizedCaseInsensitiveContains(query)
        }
    }

    private var providers: [String] {
        var seen: Set<String> = []
        return matches.map(\.provider).filter { seen.insert($0).inserted }
    }

    @ViewBuilder private func section(_ title: String, _ models: [Model]) -> some View {
        if !models.isEmpty {
            Section {
                ForEach(models, id: \.self) { option in
                    row(option)
                }
            } header: {
                Text(verbatim: title)
            }
        }
    }

    private func row(_ option: Model) -> some View {
        let isChosen = option.provider == provider && option.id == model
        return Button {
            choose(option)
        } label: {
            HStack {
                Text(verbatim: option.name)
                Spacer()
                if isChosen {
                    Image(systemName: "checkmark")
                        .accessibilityHidden(true)
                }
            }
            .frame(minHeight: Design.Size.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}
