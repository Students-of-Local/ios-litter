import UniformTypeIdentifiers
import SwiftUI
import WebKit

struct CodeBlockView: View {
    let language: String
    let code: String
    var fontSize: CGFloat = LitterFont.conversationBodyPointSize

    var allowsPreview = false
    @State private var document: String?

    var body: some View {
        if allowsPreview, let kind = previewKind(language, code) {
            VStack(spacing: 0) {
                HStack {
                    Text(kind)
                        .litterFont(.caption, weight: .semibold)
                        .foregroundStyle(LitterTheme.textSecondary)
                    Spacer()
                    Button {
                        document = document == nil
                            ? MessageParser().previewDocument(source: code, svg: kind == "SVG")
                            : nil
                    } label: {
                        Label(document == nil ? "Preview" : "Code",
                              systemImage: document == nil ? "eye" : "chevron.left.forwardslash.chevron.right")
                            .litterFont(.subheadline, weight: .medium)
                            .frame(minHeight: 44)
                    }
                    let icon = Image(systemName: "square.and.arrow.up")
                        .frame(width: 44, height: 44)
                    if kind == "SVG" {
                        SVGShare(code: code, icon: icon)
                    } else {
                        ShareLink(item: code) { icon }
                            .accessibilityLabel("Share source")
                    }
                }
                .padding(.leading, 12)
                .tint(LitterTheme.accent)

                if let document {
                    InlinePreview(document: document)
                        .frame(height: 300)
                        .accessibilityLabel("Offline \(kind) preview")
                } else {
                    source
                }
            }
            .background(LitterTheme.codeBackground)
            .clipShape(RoundedRectangle(cornerRadius: LitterRadius.raised))
            .onChange(of: code) { document = nil }
            .onChange(of: language) { document = nil }
            .onDisappear { document = nil }
        } else {
            source
        }
    }

    private var source: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            if isDiffLanguage(language) {
                SyntaxHighlightedDiffText(
                    diff: code,
                    fontSize: LitterFont.conversationDiffPointSize
                )
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Text(code)
                    .litterMonoFont(size: fontSize)
                    .foregroundColor(LitterTheme.textBody)
                    .textSelection(.enabled)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(LitterTheme.codeBackground.opacity(0.8))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .modifier(GlassRectModifier(cornerRadius: 8))
    }
}

private struct SVGArtwork: Transferable {
    let source: String

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .svg) { Data($0.source.utf8) }
    }
}

private struct SVGShare<Icon: View>: View {
    let code: String
    let icon: Icon
    @State private var selection: SVGArtwork?
    @State private var confirming = false
    @State private var exporting = false
    @State private var failed = false

    var body: some View {
        Menu {
            ShareLink(item: code) { Label("Share source text", systemImage: "text.alignleft") }
            Button {
                selection = SVGArtwork(source: code)
                confirming = true
            } label: {
                Label("Save SVG…", systemImage: "arrow.down.doc")
            }
        } label: { icon }
        .accessibilityLabel("Share source")
        .accessibilityHint("Share text or save the SVG file")
        .confirmationDialog("Save SVG source?", isPresented: $confirming, titleVisibility: .visible) {
            Button("Save SVG…") { exporting = true }
            Button("Cancel", role: .cancel) { selection = nil }
        } message: {
            Text("Opening the file outside Preview can run scripts or load external content.")
        }
        .fileExporter(isPresented: $exporting, item: selection, contentTypes: [.svg], defaultFilename: "Artwork.svg") { result in
            selection = nil
            if case .failure = result { failed = true }
        } onCancellation: {
            selection = nil
        }
        .alert("Couldn’t save SVG", isPresented: $failed) {
            Button("OK", role: .cancel) {}
        }
    }
}

private func previewKind(_ language: String, _ code: String) -> String? {
    let kind = language.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    guard kind == "html" || kind == "svg", code.utf16.count <= 131_072,
          code.contains(where: { !$0.isWhitespace }) else { return nil }
    return kind.uppercased()
}

private struct InlinePreview: UIViewRepresentable {
    let document: String

    final class Coordinator: NSObject, WKNavigationDelegate {
        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            let url = action.request.url?.absoluteString ?? ""
            decisionHandler(url == "about:blank" || url == "about:srcdoc" ? .allow : .cancel)
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false
        let web = WKWebView(frame: .zero, configuration: configuration)
        web.navigationDelegate = context.coordinator
        web.isUserInteractionEnabled = false
        web.allowsLinkPreview = false
        let rules = #"[{"trigger":{"url-filter":"^[a-z][a-z0-9+.-]*://"},"action":{"type":"block"}}]"#
        WKContentRuleListStore.default().compileContentRuleList(
            forIdentifier: "OfflineCodePreview", encodedContentRuleList: rules
        ) { [weak web, document] list, _ in
            guard let web, web.navigationDelegate != nil else { return }
            guard let list else {
                web.loadHTMLString("<p>Preview unavailable</p>", baseURL: nil)
                return
            }
            web.configuration.userContentController.add(list)
            web.loadHTMLString(document, baseURL: nil)
        }
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {}

    static func dismantleUIView(_ web: WKWebView, coordinator: Coordinator) {
        web.navigationDelegate = nil
        web.stopLoading()
        web.loadHTMLString("", baseURL: nil)
    }
}
