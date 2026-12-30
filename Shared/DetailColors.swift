import SwiftUI

struct DetailColor: Codable, Equatable, Sendable {
    var red: Double
    var green: Double
    var blue: Double

    var swatch: Color { Color(.sRGB, red: red, green: green, blue: blue) }
}

struct DetailColors: Codable, Equatable, Sendable {
    var time = DetailColor(red: 0.12, green: 0.51, blue: 0.80)
    var note = DetailColor(red: 0.59, green: 0.33, blue: 0.76)
}

struct AppPalette: Codable, Equatable, Sendable {
    var background: DetailColor
    var sidebar: DetailColor
    var surface: DetailColor
    var text: DetailColor
    var accent: DetailColor

    var secondaryText: Color { text.swatch.opacity(0.72) }

    var accentText: Color {
        func linear(_ component: Double) -> Double {
            component <= 0.04045 ? component / 12.92 : pow((component + 0.055) / 1.055, 2.4)
        }
        let luminance = 0.2126 * linear(accent.red) + 0.7152 * linear(accent.green) + 0.0722 * linear(accent.blue)
        return luminance > 0.179 ? .black : .white
    }

    init(background: UInt32, sidebar: UInt32, surface: UInt32, text: UInt32, accent: UInt32) {
        self.background = DetailColor(hex: background)
        self.sidebar = DetailColor(hex: sidebar)
        self.surface = DetailColor(hex: surface)
        self.text = DetailColor(hex: text)
        self.accent = DetailColor(hex: accent)
    }
}

private extension DetailColor {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xff) / 255,
                  green: Double((hex >> 8) & 0xff) / 255,
                  blue: Double(hex & 0xff) / 255)
    }
}

enum ThemePreset: String, CaseIterable, Identifiable, Codable, Sendable {
    case standard, ocean, lilac, sand, rose, graphite

    var id: Self { self }

    var title: String {
        switch self {
        case .standard: "默认青绿"
        case .ocean: "晴海"
        case .lilac: "紫雾"
        case .sand: "暖沙"
        case .rose: "落日玫瑰"
        case .graphite: "石墨"
        }
    }

    func palette(for scheme: ColorScheme) -> AppPalette {
        switch (self, scheme == .dark) {
        case (.standard, false): AppPalette(background: 0xF7FAFA, sidebar: 0xEBF0F0, surface: 0xFFFFFF, text: 0x1C2728, accent: 0x21695C)
        case (.standard, true): AppPalette(background: 0x141A1F, sidebar: 0x1C2129, surface: 0x242C34, text: 0xE8EFEE, accent: 0xA6E0CC)
        case (.ocean, false): AppPalette(background: 0xF0F7FF, sidebar: 0xDCEBFC, surface: 0xFAFDFF, text: 0x19364D, accent: 0x125DA1)
        case (.ocean, true): AppPalette(background: 0x101E2E, sidebar: 0x17283E, surface: 0x1E344E, text: 0xDCEEFF, accent: 0x91CBFF)
        case (.lilac, false): AppPalette(background: 0xF6F1FC, sidebar: 0xEBE0F7, surface: 0xFDF9FF, text: 0x39254F, accent: 0x70449B)
        case (.lilac, true): AppPalette(background: 0x21182F, sidebar: 0x2D203E, surface: 0x36274A, text: 0xF2E6FF, accent: 0xD8B4FF)
        case (.sand, false): AppPalette(background: 0xFCF5E8, sidebar: 0xF1E4CE, surface: 0xFFFAF0, text: 0x43351F, accent: 0x81561F)
        case (.sand, true): AppPalette(background: 0x251D15, sidebar: 0x31261B, surface: 0x3B2F22, text: 0xFAECD8, accent: 0xF1C07E)
        case (.rose, false): AppPalette(background: 0xFFF2EF, sidebar: 0xF8DFD9, surface: 0xFFF9F7, text: 0x512F35, accent: 0xA83754)
        case (.rose, true): AppPalette(background: 0x291920, sidebar: 0x39232E, surface: 0x452B38, text: 0xFFE6EC, accent: 0xFFA7B9)
        case (.graphite, false): AppPalette(background: 0xF1F2F4, sidebar: 0xE0E3E8, surface: 0xFAFBFC, text: 0x242933, accent: 0x4D5A6B)
        case (.graphite, true): AppPalette(background: 0x17191D, sidebar: 0x21242A, surface: 0x2B2F36, text: 0xF0F2F4, accent: 0xBFCFE4)
        }
    }
}

struct AppTheme: Codable, Equatable, Sendable {
    var preset: ThemePreset = .standard
    private(set) var day: AppPalette?
    private(set) var night: AppPalette?

    var hasCustomColors: Bool { day != nil || night != nil }

    func palette(for scheme: ColorScheme) -> AppPalette {
        (scheme == .dark ? night : day) ?? preset.palette(for: scheme)
    }

    mutating func setColor(_ color: DetailColor, at keyPath: WritableKeyPath<AppPalette, DetailColor>, for scheme: ColorScheme) {
        var palette = palette(for: scheme)
        palette[keyPath: keyPath] = color
        let custom = palette == preset.palette(for: scheme) ? nil : palette
        if scheme == .dark { night = custom } else { day = custom }
    }
}

struct DetailTag<Content: View>: View {
    let symbol: String
    let tint: Color
    var compact = false
    var lineLimit = 1
    var stretchesVertically = false
    @ViewBuilder let content: () -> Content

    var body: some View {
        HStack(spacing: compact ? 3 : 5) {
            Image(systemName: symbol)
                .fontWeight(.semibold)
                .accessibilityHidden(true)
            content()
                .lineLimit(lineLimit)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: compact ? 9 : 11))
        .foregroundStyle(.primary)
        .padding(.horizontal, compact ? 4 : 7)
        .padding(.vertical, compact ? 2 : 4)
        .frame(maxHeight: stretchesVertically ? .infinity : nil)
        .background(tint.opacity(compact ? 0.17 : 0.16), in: .rect(cornerRadius: 5))
        .overlay {
            RoundedRectangle(cornerRadius: 5).strokeBorder(tint.opacity(0.42), lineWidth: 0.7)
        }
        .accessibilityElement(children: .combine)
    }
}

extension TaskPriority {
    var tint: Color {
        switch self {
        case .p0: Color(.sRGB, red: 0.88, green: 0.24, blue: 0.24)
        case .p1: Color(.sRGB, red: 0.90, green: 0.50, blue: 0.12)
        case .p2: Color(.sRGB, red: 0.16, green: 0.49, blue: 0.84)
        }
    }
}

struct PriorityInlineBadge: View {
    let priority: TaskPriority
    var isDone = false
    var compact = false
    var monochrome = false

    var body: some View {
        let radius: CGFloat = compact ? 4 : 5
        let foreground: Color = monochrome ? .primary : (isDone ? Color.secondary : priority.tint)
        let fill: Color = monochrome ? .primary.opacity(0.10) : priority.tint.opacity(isDone ? 0.08 : 0.15)
        let stroke: Color = monochrome ? .primary.opacity(0.30) : priority.tint.opacity(isDone ? 0.18 : 0.46)
        Text(priority.label)
            .font(.system(size: compact ? 9 : 11, weight: .bold, design: .monospaced))
            .foregroundStyle(foreground)
            .padding(.horizontal, compact ? 4 : 5.5)
            .padding(.vertical, compact ? 1.5 : 2)
            .background(fill, in: .rect(cornerRadius: radius))
            .overlay {
                RoundedRectangle(cornerRadius: radius)
                    .strokeBorder(stroke, lineWidth: 0.75)
            }
            .accessibilityLabel("优先级 \(priority.title)")
    }
}

/// A bookmark-like index tab protruding from the trailing edge of a task card.
struct PriorityEdgeTab: View {
    static func width(compact: Bool) -> CGFloat { compact ? 24 : 30 }

    let priority: TaskPriority
    var isDone = false
    var compact = false
    var monochrome = false

    var body: some View {
        let radius: CGFloat = compact ? 6 : 8
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: 0,
            bottomLeadingRadius: 0,
            bottomTrailingRadius: radius,
            topTrailingRadius: radius
        )
        let foreground: Color = monochrome ? .primary : .white.opacity(isDone ? 0.82 : 1)
        let fill: Color = monochrome ? .primary.opacity(0.16) : priority.tint.opacity(isDone ? 0.40 : 0.94)
        let stroke: Color = monochrome ? .primary.opacity(0.32) : .white.opacity(0.22)
        Text(priority.label)
            .font(.system(size: compact ? 9.5 : 11, weight: .bold, design: .monospaced))
            .foregroundStyle(foreground)
            .frame(width: Self.width(compact: compact), height: compact ? 22 : 26)
            .background(fill, in: shape)
            .overlay {
                shape.strokeBorder(stroke, lineWidth: 0.6)
            }
            .shadow(color: (monochrome || isDone) ? .clear : priority.tint.opacity(0.25), radius: 3, x: 1, y: 1)
            .accessibilityLabel("优先级 \(priority.title)")
    }
}
