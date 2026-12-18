import SwiftUI
import Foundation

// MARK: - 主题偏好：跟随系统 / 浅色 / 深色
enum ThemePreference: String, CaseIterable, Identifiable {
    case system = "跟随系统"
    case light = "浅色"
    case dark = "深色"
    var id: String { rawValue }
}

// MARK: - 十六进制颜色
extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a: UInt64, r: UInt64, g: UInt64, b: UInt64
        switch hex.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(.sRGB, red: Double(r) / 255, green: Double(g) / 255, blue: Double(b) / 255, opacity: Double(a) / 255)
    }
}

// MARK: - 自适应色板（随 colorScheme 变化）
struct Palette {
    let scheme: ColorScheme
    var isDark: Bool { scheme == .dark }

    // 首页背景渐变
    var homeBg: LinearGradient {
        isDark
        ? LinearGradient(colors: [Color(hex: "0c1424"), Color(hex: "111c30"), Color(hex: "0a1120")], startPoint: .top, endPoint: .bottom)
        : LinearGradient(colors: [Color(hex: "dbe9f7"), Color(hex: "eaf1fa"), Color(hex: "f4f7fb")], startPoint: .top, endPoint: .bottom)
    }
    // 能源页背景
    var energyBg: LinearGradient {
        isDark
        ? LinearGradient(colors: [Color(hex: "0e1a17"), Color(hex: "12241d"), Color(hex: "0a1410")], startPoint: .top, endPoint: .bottom)
        : LinearGradient(colors: [Color(hex: "dfeee6"), Color(hex: "eaf5ee"), Color(hex: "f4faf6")], startPoint: .top, endPoint: .bottom)
    }
    // 状态页背景
    var statusBg: LinearGradient {
        isDark
        ? LinearGradient(colors: [Color(hex: "0c1424"), Color(hex: "111c30"), Color(hex: "0a1120")], startPoint: .top, endPoint: .bottom)
        : LinearGradient(colors: [Color(hex: "dfe9fb"), Color(hex: "eaf1fc"), Color(hex: "f4f7fd")], startPoint: .top, endPoint: .bottom)
    }
    // 场景页背景（暖色，深浅通用）
    var sceneBg: LinearGradient {
        isDark
        ? LinearGradient(colors: [Color(hex: "2b241a"), Color(hex: "241d16"), Color(hex: "1a1510")], startPoint: .top, endPoint: .bottom)
        : LinearGradient(colors: [Color(hex: "f7e3c8"), Color(hex: "fbeddb"), Color(hex: "fdf6ee")], startPoint: .top, endPoint: .bottom)
    }

    var text: Color { isDark ? Color(hex: "eef3fb") : Color(hex: "1b2637") }
    var textSecondary: Color { isDark ? Color(hex: "8b97a8") : Color(hex: "98a2b3") }
    var card: Color { isDark ? Color(hex: "1a2638") : .white }
    var cardShadow: Color { isDark ? Color.clear : Color(hex: "1e3c6e").opacity(0.06) }
    var divider: Color { isDark ? Color(hex: "2b3a50") : Color(hex: "eceff4") }
    var chipBg: Color { isDark ? Color(hex: "26364e").opacity(0.9) : Color.white.opacity(0.86) }
    var chipText: Color { isDark ? Color(hex: "dbe6f5") : Color(hex: "334455") }
    var tipBg: Color { isDark ? Color(hex: "18283e") : Color(hex: "eef5ff") }
    var tipIconBg: Color { isDark ? Color(hex: "21385c") : Color(hex: "dbeaff") }
    var accent: Color { isDark ? Color(hex: "6aa5ff") : Color(hex: "2a64d6") }
    var blue: Color { isDark ? Color(hex: "6aa5ff") : Color(hex: "3f7bf0") }
    var green: Color { isDark ? Color(hex: "3fd17f") : Color(hex: "1aa75a") }
    var warning: Color { isDark ? Color(hex: "f0a24a") : Color(hex: "c47a10") }

    // 功能图标色调：(底色, 前景色)
    func tone(_ name: String) -> (Color, Color) {
        switch name {
        case "blue":   return isDark ? (Color(hex: "1c3050"), Color(hex: "6aa5ff")) : (Color(hex: "e8f0ff"), Color(hex: "3f7bf0"))
        case "green":  return isDark ? (Color(hex: "173a2b"), Color(hex: "3fd17f")) : (Color(hex: "e4f8ed"), Color(hex: "1fa85c"))
        case "cyan":   return isDark ? (Color(hex: "15383c"), Color(hex: "3fd0dd")) : (Color(hex: "e2f6f8"), Color(hex: "1aa7b5"))
        case "orange": return isDark ? (Color(hex: "3d2c18"), Color(hex: "f0a24a")) : (Color(hex: "fff1e2"), Color(hex: "ef8b2c"))
        case "purple": return isDark ? (Color(hex: "2e2547"), Color(hex: "a98af0")) : (Color(hex: "efe9ff"), Color(hex: "8a63e0"))
        case "red":    return isDark ? (Color(hex: "3d2020"), Color(hex: "f07a7a")) : (Color(hex: "ffeaea"), Color(hex: "e35b5b"))
        default:       return isDark ? (Color(hex: "1c3050"), Color(hex: "6aa5ff")) : (Color(hex: "e8f0ff"), Color(hex: "3f7bf0"))
        }
    }
}
