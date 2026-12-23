import SwiftUI

enum Design {
    static let surface = Color(uiColor: .secondarySystemBackground)
    static let fill = Color(uiColor: .tertiarySystemFill)
    static let hairline = Color(uiColor: .separator)
    static let selection = Color(uiColor: .secondarySystemFill)
    static let running = Color.accentColor
    static let good = adaptive(
        light: UIColor(red: 0.09, green: 0.46, blue: 0.20, alpha: 1),
        dark: UIColor(red: 0.35, green: 0.80, blue: 0.46, alpha: 1)
    )
    static let bad = adaptive(
        light: UIColor(red: 0.76, green: 0.13, blue: 0.12, alpha: 1),
        dark: UIColor(red: 1.00, green: 0.47, blue: 0.44, alpha: 1)
    )
    static let caution = adaptive(
        light: UIColor(red: 0.62, green: 0.35, blue: 0.00, alpha: 1),
        dark: UIColor(red: 1.00, green: 0.72, blue: 0.30, alpha: 1)
    )
    static let addedSurface = Color(uiColor: .systemGreen).opacity(0.14)
    static let removedSurface = Color(uiColor: .systemRed).opacity(0.14)

    enum Space {
        static let hair: CGFloat = 2
        static let tight: CGFloat = 4
        static let small: CGFloat = 8
        static let medium: CGFloat = 12
        static let large: CGFloat = 16
        static let wide: CGFloat = 24
    }

    enum Size {
        static let touch: CGFloat = 44
        static let mark: CGFloat = 20
        static let readingColumn: CGFloat = 760
        static let thumbnail: CGFloat = 120
        static let attachment: CGFloat = 64
        static let wideCell: CGFloat = 260
        static let bubbleRadius: CGFloat = 18
        static let cardRadius: CGFloat = 12
        static let chipRadius: CGFloat = 8
    }

    enum Face {
        static let title = Font.body
        static let body = Font.body
        static let detail = Font.subheadline
        static let caption = Font.caption
        static let code = Font.system(.footnote, design: .monospaced)
        static let numbers = Font.caption.monospacedDigit()

        static func heading(_ level: Int) -> Font {
            switch level {
            case 1: .title2.bold()
            case 2: .title3.bold()
            case 3: .headline
            default: .subheadline.bold()
            }
        }
    }

    private static func adaptive(light: UIColor, dark: UIColor) -> Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }
}

extension View {
    func touchTarget() -> some View {
        frame(minWidth: Design.Size.touch, minHeight: Design.Size.touch)
            .contentShape(Rectangle())
    }

    func readingColumn() -> some View {
        frame(maxWidth: Design.Size.readingColumn, alignment: .leading)
            .frame(maxWidth: .infinity)
    }
}

struct LineCounts: View {
    let additions: UInt32
    let deletions: UInt32

    var body: some View {
        HStack(spacing: Design.Space.tight) {
            Text(verbatim: "+\(additions)")
                .foregroundStyle(Design.good)
            Text(verbatim: "\u{2212}\(deletions)")
                .foregroundStyle(Design.bad)
        }
        .font(Design.Face.numbers)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(additions) added, \(deletions) removed"))
    }
}

struct MessageLine: View {
    let text: String
    let symbol: String
    var color: Color = .secondary

    var body: some View {
        Label {
            Text(verbatim: text)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: symbol)
                .accessibilityHidden(true)
        }
        .font(Design.Face.detail)
        .foregroundStyle(color)
    }
}
