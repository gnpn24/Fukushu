import SwiftUI

extension Color {
    static let fukushuAccent = Color(hex: 0x4756D8)
    static let fukushuAccentSoft = Color(hex: 0xEEF0FF)
    static let fukushuMint = Color(hex: 0x51B79D)
    static let fukushuMintSoft = Color(hex: 0xE8F7F2)
    static let fukushuOrange = Color(hex: 0xF39B63)
    static let fukushuOrangeSoft = Color(hex: 0xFFF1E8)
    static let fukushuInk = Color(hex: 0x20233A)
    static let fukushuSecondary = Color(hex: 0x686B7A)
    static let fukushuBackground = Color(light: 0xF7F7FB, dark: 0x11121A)
    static let fukushuSurface = Color(light: 0xFFFFFF, dark: 0x1C1E29)

    init(hex: UInt, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xff) / 255,
            green: Double((hex >> 8) & 0xff) / 255,
            blue: Double(hex & 0xff) / 255,
            opacity: alpha
        )
    }

    init(light: UInt, dark: UInt) {
        self.init(
            UIColor { traits in
                let value = traits.userInterfaceStyle == .dark ? dark : light
                return UIColor(
                    red: CGFloat((value >> 16) & 0xff) / 255,
                    green: CGFloat((value >> 8) & 0xff) / 255,
                    blue: CGFloat(value & 0xff) / 255,
                    alpha: 1
                )
            }
        )
    }
}

extension StudyTagColor {
    var color: Color {
        switch self {
        case .indigo: .fukushuAccent
        case .mint: .fukushuMint
        case .orange: .fukushuOrange
        case .rose: Color(hex: 0xDD6B8B)
        case .sky: Color(hex: 0x4698D8)
        case .violet: Color(hex: 0x8967CF)
        }
    }
}

struct CardSurface: ViewModifier {
    var padding: CGFloat = 18

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(Color.fukushuSurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: Color.black.opacity(0.045), radius: 14, y: 6)
    }
}

extension View {
    func cardSurface(padding: CGFloat = 18) -> some View {
        modifier(CardSurface(padding: padding))
    }
}

enum DurationText {
    static func compact(_ seconds: Int) -> String {
        guard seconds > 0 else { return "0分" }
        let totalMinutes = max(1, seconds / 60)
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        if hours == 0 { return "\(minutes)分" }
        if minutes == 0 { return "\(hours)時間" }
        return "\(hours)時間\(minutes)分"
    }

    static func timer(_ seconds: Int) -> String {
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        let remaining = seconds % 60
        if hours > 0 {
            return String(format: "%02d:%02d:%02d", hours, minutes, remaining)
        }
        return String(format: "%02d:%02d", minutes, remaining)
    }
}

enum JapaneseDateText {
    static func monthDayWeekday(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ja_JP")
        formatter.dateFormat = "M月d日 EEEE"
        return formatter.string(from: date)
    }

    static func short(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ja_JP")
        formatter.dateFormat = "M月d日"
        return formatter.string(from: date)
    }

    static func schedule(_ date: Date, unit: StudyPlanScheduleUnit) -> String {
        switch unit {
        case .day:
            return short(date)
        case .week:
            let start = StudyPlanScheduler.startOfWeek(for: date)
            let end = StudyPlanScheduler.endOfWeek(for: date)
            return "\(short(start))〜\(short(end))"
        }
    }
}
