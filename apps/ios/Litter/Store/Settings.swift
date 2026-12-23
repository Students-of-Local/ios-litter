import SwiftUI

enum Setting {
    static let appearance = "appearance"
    static let notifies = "notifies"
    static let steers = "steersWhileBusy"
    static let newThread = "newThread"

    static var notificationsOn: Bool {
        UserDefaults.standard.object(forKey: notifies) as? Bool ?? true
    }
}

enum Appearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    var scheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}
