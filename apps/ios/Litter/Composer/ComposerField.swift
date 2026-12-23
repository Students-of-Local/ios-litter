import SwiftUI

struct ComposerField: UIViewRepresentable {
    @Binding var text: String
    let focusesOnAppear: Bool
    let send: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text)
    }

    func makeUIView(context: Context) -> ComposerTextView {
        let view = ComposerTextView(focusesOnAppear: focusesOnAppear)
        view.delegate = context.coordinator
        view.text = text
        view.send = send
        return view
    }

    func updateUIView(_ view: ComposerTextView, context: Context) {
        context.coordinator.text = $text
        view.send = send
        if view.text != text {
            view.text = text
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: ComposerTextView, context: Context) -> CGSize? {
        guard let width = proposal.width, width.isFinite, width > 0 else { return nil }
        let fitted = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: width, height: min(fitted.height, uiView.tallest))
    }

    @MainActor
    final class Coordinator: NSObject, UITextViewDelegate {
        var text: Binding<String>

        init(text: Binding<String>) {
            self.text = text
        }

        func textViewDidChange(_ textView: UITextView) {
            text.wrappedValue = textView.text
        }
    }
}

final class ComposerTextView: UITextView {
    var send: () -> Void = {}
    private var focusesOnAppear: Bool

    private static let mostLines: CGFloat = 8

    init(focusesOnAppear: Bool) {
        self.focusesOnAppear = focusesOnAppear
        super.init(frame: .zero, textContainer: nil)
        font = .preferredFont(forTextStyle: .body)
        adjustsFontForContentSizeCategory = true
        backgroundColor = .clear
        textContainerInset = UIEdgeInsets(top: 11, left: 4, bottom: 11, right: 4)
        accessibilityLabel = "Message"
        accessibilityIdentifier = "composer"
        setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        nil
    }

    var tallest: CGFloat {
        let line = font?.lineHeight ?? 0
        return line * Self.mostLines + textContainerInset.top + textContainerInset.bottom
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if focusesOnAppear, window != nil {
            focusesOnAppear = false
            becomeFirstResponder()
        }
    }

    override var keyCommands: [UIKeyCommand]? {
        guard markedTextRange == nil else { return super.keyCommands }
        let command = UIKeyCommand(input: "\r", modifierFlags: [], action: #selector(sendFromKeyboard))
        command.wantsPriorityOverSystemBehavior = true
        return (super.keyCommands ?? []) + [command]
    }

    @objc private func sendFromKeyboard() {
        send()
    }
}
