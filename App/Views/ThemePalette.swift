import SwiftUI

public struct ThemePalette {
    public let colorScheme: ColorScheme
    public let preference: ThemePreference

    public init(colorScheme: ColorScheme, preference: ThemePreference) {
        self.colorScheme = colorScheme
        self.preference = preference
    }

    public static let wifiBlue = Color(red: 0.04, green: 0.52, blue: 1.00)      // #0A84FF
    public static let wifiCyan = Color(red: 0.20, green: 0.78, blue: 0.98)
    public static let cellularGreen = Color(red: 0.19, green: 0.82, blue: 0.35) // #30D158
    public static let warningAmber = Color(red: 1.00, green: 0.62, blue: 0.04)  // #FF9F0A
    public static let dangerRed = Color(red: 1.00, green: 0.27, blue: 0.23)     // #FF453A

    public var isDarkAppearance: Bool {
        switch preference {
        case .oledBlack, .dark:
            return true
        case .light:
            return false
        case .system:
            return colorScheme == .dark
        }
    }

    public var pageBackground: Color {
        if preference == .oledBlack {
            return .black
        }
        return isDarkAppearance
            ? Color(red: 0.04, green: 0.04, blue: 0.05)
            : Color(red: 0.95, green: 0.95, blue: 0.97)
    }

    public var cardBackground: Color {
        if preference == .oledBlack {
            return Color(red: 0.08, green: 0.08, blue: 0.10)
        }
        return isDarkAppearance
            ? Color(red: 0.11, green: 0.11, blue: 0.13)
            : .white
    }

    public var secondaryCardBackground: Color {
        if preference == .oledBlack {
            return Color(red: 0.12, green: 0.12, blue: 0.15)
        }
        return isDarkAppearance
            ? Color(red: 0.15, green: 0.15, blue: 0.18)
            : Color(red: 0.96, green: 0.97, blue: 0.99)
    }

    public var wifiCardSurface: Color {
        isDarkAppearance
            ? Color(red: 0.07, green: 0.14, blue: 0.24)
            : Color(red: 0.91, green: 0.96, blue: 1.00)
    }

    public var cellularCardSurface: Color {
        isDarkAppearance
            ? Color(red: 0.07, green: 0.19, blue: 0.12)
            : Color(red: 0.91, green: 0.98, blue: 0.93)
    }

    public var cardBorder: Color {
        isDarkAppearance
            ? Color.white.opacity(0.07)
            : Color.black.opacity(0.06)
    }

    public static func quotaColor(ratio: Double, warnAtPercent: Int) -> Color {
        let warnRatio = Double(warnAtPercent) / 100.0
        if ratio >= 1.0 {
            return dangerRed
        } else if ratio >= warnRatio {
            return warningAmber
        } else {
            return wifiBlue
        }
    }
}
