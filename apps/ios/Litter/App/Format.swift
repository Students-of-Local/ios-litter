import Foundation

enum Format {
    static func age(_ millis: Int64, now: Date) -> String {
        let seconds = now.timeIntervalSince1970 - TimeInterval(millis) / 1_000
        switch seconds {
        case ..<60: return "now"
        case ..<3_600: return "\(Int(seconds / 60))m"
        case ..<86_400: return "\(Int(seconds / 3_600))h"
        default: return "\(Int(seconds / 86_400))d"
        }
    }

    static func remaining(until millis: Int64, now: Date) -> String {
        let seconds = TimeInterval(millis) / 1_000 - now.timeIntervalSince1970
        switch seconds {
        case ...0: return "now"
        case ..<3_600: return "in \(max(1, Int((seconds / 60).rounded(.up))))m"
        case ..<86_400: return "in \(Int((seconds / 3_600).rounded(.up)))h"
        default: return "in \(Int((seconds / 86_400).rounded(.up)))d"
        }
    }

    static func elapsed(since millis: Int64, now: Date) -> String {
        let passed = max(0, now.timeIntervalSince1970 - TimeInterval(millis) / 1_000)
        return clock(seconds: Int(passed))
    }

    static func duration(milliseconds: UInt64) -> String {
        guard milliseconds >= 1_000 else { return "\(milliseconds)ms" }
        return clock(seconds: Int(clamping: milliseconds / 1_000))
    }

    static func tokens(_ count: UInt64) -> String {
        switch count {
        case ..<1_000: return "\(count)"
        case ..<1_000_000: return "\(count / 1_000)k"
        default: return String(format: "%.1fM", Double(count) / 1_000_000)
        }
    }

    static func count(_ number: Int, _ noun: String) -> String {
        "\(number) \(noun)\(number == 1 ? "" : "s")"
    }

    static func millis(_ date: Date) -> Int64 {
        Int64(date.timeIntervalSince1970 * 1_000)
    }

    private static func clock(seconds: Int) -> String {
        switch seconds {
        case ..<60: return "\(seconds)s"
        case ..<3_600: return "\(seconds / 60)m \(seconds % 60)s"
        default: return "\(seconds / 3_600)h \(seconds % 3_600 / 60)m"
        }
    }
}
