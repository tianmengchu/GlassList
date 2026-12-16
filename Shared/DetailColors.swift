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

    var body: some View {
        let radius: CGFloat = compact ? 4 : 5
        Text(priority.label)
            .font(.system(size: compact ? 9 : 11, weight: .bold, design: .monospaced))
            .foregroundStyle(isDone ? Color.secondary : priority.tint)
            .padding(.horizontal, compact ? 4 : 5.5)
            .padding(.vertical, compact ? 1.5 : 2)
            .background(priority.tint.opacity(isDone ? 0.08 : 0.15), in: .rect(cornerRadius: radius))
            .overlay {
                RoundedRectangle(cornerRadius: radius)
                    .strokeBorder(priority.tint.opacity(isDone ? 0.18 : 0.46), lineWidth: 0.75)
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

    var body: some View {
        let radius: CGFloat = compact ? 6 : 8
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: 0,
            bottomLeadingRadius: 0,
            bottomTrailingRadius: radius,
            topTrailingRadius: radius
        )
        Text(priority.label)
            .font(.system(size: compact ? 9.5 : 11, weight: .bold, design: .monospaced))
            .foregroundStyle(.white.opacity(isDone ? 0.82 : 1))
            .frame(width: Self.width(compact: compact), height: compact ? 22 : 26)
            .background(priority.tint.opacity(isDone ? 0.40 : 0.94), in: shape)
            .overlay {
                shape.strokeBorder(.white.opacity(0.22), lineWidth: 0.6)
            }
            .shadow(color: priority.tint.opacity(isDone ? 0 : 0.25), radius: 3, x: 1, y: 1)
            .accessibilityLabel("优先级 \(priority.title)")
    }
}
