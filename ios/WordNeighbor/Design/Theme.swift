import SwiftUI
import UIKit

// MARK: - 颜色工具

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }
}

// MARK: - 调色板（对齐 Expo 版 theme.ts 的 LIGHT / DARK）

struct WNPalette {
    let isDark: Bool

    let text: Color
    let textSoft: Color
    let textDim: Color

    let accent: Color            // 系统蓝
    let accentBright: Color
    let accentSoft: Color
    let accentLine: Color
    let accentText: Color
    let sameLetter: Color

    let ink: Color
    let onAccent: Color
    let surface: Color
    let surfaceHover: Color
    let line: Color

    let cardSurface: Color
    let cardBorder: Color
    let cardInner: Color
    let subCardBorder: Color
    let glassBorder: Color
    let glassShadow: Color
    let focusShadow: Color

    let danger: Color
    let dangerText: Color
    let dangerBorder: Color
    let purple: Color

    let bg1: Color
    let bg2: Color
    let bg3: Color
    let glow1: Color
    let glow2: Color

    let sheet: Color
    let scrim: Color
    let input: Color
    let inputBorder: Color
    let tabDim: Color
    let success: Color
    let warning: Color

    static let light = WNPalette(
        isDark: false,
        text: Color(hex: 0x1C1C1E),
        textSoft: Color(hex: 0x3C3C43, alpha: 0.72),
        textDim: Color(hex: 0x3C3C43, alpha: 0.52),
        accent: Color(hex: 0x0A84FF),
        accentBright: Color(hex: 0x1C1C1E),
        accentSoft: Color(hex: 0x0A84FF, alpha: 0.12),
        accentLine: Color(hex: 0x0A84FF, alpha: 0.28),
        accentText: Color(hex: 0x3C3C43, alpha: 0.78),
        sameLetter: Color(hex: 0x0A6FE0),
        ink: Color.white,
        onAccent: Color.white,
        surface: Color(hex: 0x767680, alpha: 0.10),
        surfaceHover: Color(hex: 0x767680, alpha: 0.18),
        line: Color(hex: 0xE5E5EA),
        cardSurface: Color.white,
        cardBorder: Color(hex: 0xE5E5EA),
        cardInner: Color.white,
        subCardBorder: Color(hex: 0xE6E8EE),
        glassBorder: Color(hex: 0xE5E5EA),
        glassShadow: Color(hex: 0x1C1C1E, alpha: 0.10),
        focusShadow: Color.black.opacity(0.14),
        danger: Color(hex: 0xE08E8E, alpha: 0.18),
        dangerText: Color(hex: 0xC2544F),
        dangerBorder: Color(hex: 0xC2544F, alpha: 0.55),
        purple: Color(hex: 0x8E8299),
        bg1: Color(hex: 0xF7F7FA),
        bg2: Color(hex: 0xF2F2F7),
        bg3: Color(hex: 0xEFEFF4),
        glow1: Color(hex: 0xEAEAF0),
        glow2: Color(hex: 0xE9E7EF),
        sheet: Color.white,
        scrim: Color(hex: 0x141416, alpha: 0.34),
        input: Color(hex: 0xF4F5F8),
        inputBorder: Color(hex: 0xE4E8EF),
        tabDim: Color(hex: 0x3C3C43, alpha: 0.55),
        success: Color(hex: 0x2F9E62),
        warning: Color(hex: 0xD9822B)
    )

    static let dark = WNPalette(
        isDark: true,
        text: Color(hex: 0xF3F5F6),
        textSoft: Color(hex: 0xF3F5F6, alpha: 0.80),
        textDim: Color(hex: 0xF3F5F6, alpha: 0.55),
        accent: Color(hex: 0x0A84FF),
        accentBright: Color.white,
        accentSoft: Color(hex: 0x0A84FF, alpha: 0.14),
        accentLine: Color(hex: 0x0A84FF, alpha: 0.30),
        accentText: Color(hex: 0xFFFFFF, alpha: 0.92),
        sameLetter: Color(hex: 0x4DA2FF),
        ink: Color.white,
        onAccent: Color.white,
        surface: Color(hex: 0xFFFFFF, alpha: 0.08),
        surfaceHover: Color(hex: 0xFFFFFF, alpha: 0.15),
        line: Color(hex: 0xFFFFFF, alpha: 0.14),
        cardSurface: Color(hex: 0x1C1C1E),
        cardBorder: Color(hex: 0xFFFFFF, alpha: 0.18),
        cardInner: Color(hex: 0xFFFFFF, alpha: 0.07),
        subCardBorder: Color(hex: 0xFFFFFF, alpha: 0.10),
        glassBorder: Color(hex: 0xFFFFFF, alpha: 0.18),
        glassShadow: Color.black.opacity(0.34),
        focusShadow: Color.black.opacity(0.62),
        danger: Color(hex: 0xFF453A, alpha: 0.18),
        dangerText: Color(hex: 0xFF6961),
        dangerBorder: Color(hex: 0xFF453A, alpha: 0.55),
        purple: Color(hex: 0xA493B8),
        bg1: Color(hex: 0x000000),
        bg2: Color(hex: 0x000000),
        bg3: Color(hex: 0x000000),
        glow1: Color(hex: 0x2A2A2E),
        glow2: Color(hex: 0x202024),
        sheet: Color(hex: 0x1C1C1E),
        scrim: Color.black.opacity(0.55),
        input: Color(hex: 0xFFFFFF, alpha: 0.06),
        inputBorder: Color(hex: 0xFFFFFF, alpha: 0.12),
        tabDim: Color(hex: 0xFFFFFF, alpha: 0.50),
        success: Color(hex: 0x32D74B),
        warning: Color(hex: 0xFF9F0A)
    )
}

// MARK: - 主题环境

struct WNTheme {
    let isDark: Bool
    let pal: WNPalette
}

private struct WNThemeKey: EnvironmentKey {
    static let defaultValue = WNTheme(isDark: false, pal: .light)
}

extension EnvironmentValues {
    var wn: WNTheme {
        get { self[WNThemeKey.self] }
        set { self[WNThemeKey.self] = newValue }
    }
}

// MARK: - 背景预设

struct WNBackgroundPreset: Identifiable {
    let id: String
    let label: String
    let desc: String
    let dark: [Color]
    let darkGlow1: Color
    let darkGlow2: Color
    let light: [Color]
    let lightGlow1: Color
    let lightGlow2: Color
}

let WN_BACKGROUND_PRESETS: [WNBackgroundPreset] = [
    WNBackgroundPreset(id: "graphite", label: "石墨", desc: "纯黑 · 中性深灰",
                       dark: [Color(hex: 0x000000), Color(hex: 0x000000), Color(hex: 0x000000)],
                       darkGlow1: Color(hex: 0x2A2A2E), darkGlow2: Color(hex: 0x202024),
                       light: [Color(hex: 0xF7F7FA), Color(hex: 0xF2F2F7), Color(hex: 0xEFEFF4)],
                       lightGlow1: Color(hex: 0xEAEAF0), lightGlow2: Color(hex: 0xE9E7EF)),
    WNBackgroundPreset(id: "ink", label: "纯墨", desc: "更纯粹的近黑",
                       dark: [Color(hex: 0x16191F), Color(hex: 0x1D222A), Color(hex: 0x101318)],
                       darkGlow1: Color(hex: 0x6C7D8A), darkGlow2: Color(hex: 0x807C93),
                       light: [Color(hex: 0xF7F7FA), Color(hex: 0xF2F2F7), Color(hex: 0xEFEFF4)],
                       lightGlow1: Color(hex: 0xEAEAF0), lightGlow2: Color(hex: 0xE9E7EF)),
    WNBackgroundPreset(id: "midnight", label: "午夜蓝", desc: "沉静的蓝调夜色",
                       dark: [Color(hex: 0x172034), Color(hex: 0x1F2C42), Color(hex: 0x121826)],
                       darkGlow1: Color(hex: 0x5D88B8), darkGlow2: Color(hex: 0x6C81AE),
                       light: [Color(hex: 0xF7F7FA), Color(hex: 0xF2F2F7), Color(hex: 0xEFEFF4)],
                       lightGlow1: Color(hex: 0xEAEAF0), lightGlow2: Color(hex: 0xE9E7EF)),
    WNBackgroundPreset(id: "forest", label: "松林", desc: "低饱和青绿",
                       dark: [Color(hex: 0x16221F), Color(hex: 0x1D302B), Color(hex: 0x111B19)],
                       darkGlow1: Color(hex: 0x5F9587), darkGlow2: Color(hex: 0x76978E),
                       light: [Color(hex: 0xF7F7FA), Color(hex: 0xF2F2F7), Color(hex: 0xEFEFF4)],
                       lightGlow1: Color(hex: 0xEAEAF0), lightGlow2: Color(hex: 0xE9E7EF)),
    WNBackgroundPreset(id: "plum", label: "暮紫", desc: "柔和的紫灰调",
                       dark: [Color(hex: 0x1F1A29), Color(hex: 0x2C2439), Color(hex: 0x16121D)],
                       darkGlow1: Color(hex: 0x907BAE), darkGlow2: Color(hex: 0x9A83A6),
                       light: [Color(hex: 0xF7F7FA), Color(hex: 0xF2F2F7), Color(hex: 0xEFEFF4)],
                       lightGlow1: Color(hex: 0xEAEAF0), lightGlow2: Color(hex: 0xE9E7EF)),
]

func wnBackgroundPreset(_ id: String?) -> WNBackgroundPreset {
    WN_BACKGROUND_PRESETS.first { $0.id == id } ?? WN_BACKGROUND_PRESETS[0]
}

// MARK: - 背景视图

struct WNBackgroundView: View {
    let preset: WNBackgroundPreset
    let isDark: Bool

    var body: some View {
        GeometryReader { geo in
            let colors = isDark ? preset.dark : preset.light
            let g1 = isDark ? preset.darkGlow1 : preset.lightGlow1
            let g2 = isDark ? preset.darkGlow2 : preset.lightGlow2
            ZStack {
                LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
                Circle().fill(g1).frame(width: 280, height: 280)
                    .blur(radius: 90)
                    .opacity(isDark ? 0.55 : 0.9)
                    .offset(x: -geo.size.width * 0.34, y: -geo.size.height * 0.32)
                Circle().fill(g2).frame(width: 240, height: 240)
                    .blur(radius: 90)
                    .opacity(isDark ? 0.5 : 0.9)
                    .offset(x: geo.size.width * 0.34, y: geo.size.height * 0.34)
            }
            .ignoresSafeArea()
        }
        .allowsHitTesting(false)
    }
}

// MARK: - 触觉反馈

enum WNHaptic {
    static func tap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
    static func select() {
        UISelectionFeedbackGenerator().selectionChanged()
    }
    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
    static func warning() {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }
    static func favorite(_ on: Bool) {
        UIImpactFeedbackGenerator(style: on ? .medium : .light).impactOccurred()
    }
}

// MARK: - 单词高亮工具

/// 最长公共子串（仅「长得像」卡片使用）：取首词所有子串，保留被全部单词包含、且最长的那段（≥2 字母）
func commonFragment(_ words: [String]) -> String {
    let lowers = words.filter { !$0.isEmpty }.map { $0.lowercased() }
    guard lowers.count >= 2, let first = lowers.first else { return "" }
    var best = ""
    let chars = Array(first)
    for i in 0..<chars.count {
        for j in (i + 2)...max(i + 2, chars.count) where j <= chars.count {
            let sub = String(chars[i..<j])
            if sub.count <= best.count { continue }
            if lowers.allSatisfy({ $0.contains(sub) }) { best = sub }
        }
    }
    return best
}

// MARK: - 间隔预测（与后端 applySM2 保持一致）

struct WNPredict {
    let again: Int
    let hard: Int
    let good: Int
}

func predictIntervals(reps: Int, interval: Int, ease: Double) -> WNPredict {
    func calc(_ quality: Int) -> Int {
        var iv = interval
        if quality >= 3 {
            if reps == 0 { iv = 1 }
            else if reps == 1 { iv = 6 }
            else { iv = Int((Double(interval) * ease).rounded()) }
        } else {
            iv = 1
        }
        return max(1, iv)
    }
    return WNPredict(again: calc(0), hard: calc(3), good: calc(5))
}

func formatDays(_ d: Int) -> String {
    if d < 30 { return "\(d) 天后" }
    if d < 365 { return "\(Int((Double(d) / 30).rounded())) 个月后" }
    return "\(Int((Double(d) / 365).rounded())) 年后"
}

func typeLabel(_ type: String) -> String {
    type == "meaning" ? "意思像" : "长得像"
}

/// 英文单词按长度动态取字号，避免长单词撑破词条行
func wordFontSize(_ word: String) -> CGFloat {
    let n = word.count
    if n > 16 { return 15 }
    if n > 12 { return 17 }
    if n > 9 { return 20 }
    if n > 6 { return 23 }
    return 26
}
