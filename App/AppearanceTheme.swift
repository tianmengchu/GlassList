import SwiftUI

extension EnvironmentValues {
    @Entry var appPalette: AppPalette? = nil
}

struct ThemeButtonStyle: ButtonStyle {
    var prominent = false
    @Environment(\.appPalette) private var appPalette
    @Environment(\.colorScheme) private var scheme
    @Environment(\.controlSize) private var controlSize
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let palette = appPalette ?? ThemePreset.standard.palette(for: scheme)
        let compact = controlSize == .small || controlSize == .mini
        let border = palette.text.swatch.opacity(prominent ? 0 : 0.11)
        let shape = RoundedRectangle(cornerRadius: compact ? 7 : 9)
        return configuration.label
            .foregroundStyle(prominent ? palette.accentText : palette.text.swatch)
            .padding(.horizontal, compact ? 8 : 11)
            .padding(.vertical, compact ? 4 : 6)
            .background(prominent ? palette.accent.swatch : palette.surface.swatch, in: shape)
            .overlay { shape.strokeBorder(border).allowsHitTesting(false) }
            .contentShape(shape)
            .opacity(!isEnabled ? 0.46 : configuration.isPressed ? 0.78 : 1)
    }
}

struct ThemeGallery: View {
    let theme: AppTheme
    let scheme: ColorScheme
    let select: (ThemePreset) -> Void

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 9), count: 3), spacing: 10) {
            ForEach(ThemePreset.allCases) { preset in
                let selected = preset == theme.preset
                let preview = selected ? theme.palette(for: scheme) : preset.palette(for: scheme)
                Button { select(preset) } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        themePreview(preview)
                        HStack(spacing: 4) {
                            Text(preset.title)
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                            Spacer(minLength: 0)
                            if selected {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.tint)
                                    .font(.caption)
                                    .accessibilityHidden(true)
                            }
                        }
                    }
                    .padding(6)
                    .background(.primary.opacity(selected ? 0.08 : 0.035), in: .rect(cornerRadius: 10))
                    .overlay {
                        RoundedRectangle(cornerRadius: 10)
                            .strokeBorder(.tint.opacity(selected ? 0.7 : 0.14))
                            .allowsHitTesting(false)
                    }
                    .contentShape(.rect(cornerRadius: 10))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(.vertical, 4)
    }

    private func themePreview(_ palette: AppPalette) -> some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 5) {
                Circle().fill(palette.accent.swatch).frame(width: 7, height: 7)
                Capsule().fill(palette.text.swatch.opacity(0.55)).frame(width: 12, height: 2)
                Capsule().fill(palette.text.swatch.opacity(0.3)).frame(width: 8, height: 2)
                Spacer(minLength: 0)
            }
            .frame(width: 25)
            .padding(.top, 7)
            .frame(maxHeight: .infinity)
            .background(palette.sidebar.swatch)

            VStack(alignment: .leading, spacing: 5) {
                Capsule().fill(palette.text.swatch).frame(width: 25, height: 3)
                HStack(spacing: 4) {
                    Circle().strokeBorder(palette.accent.swatch, lineWidth: 1).frame(width: 6, height: 6)
                    Capsule().fill(palette.text.swatch.opacity(0.55)).frame(width: 16, height: 2)
                    Spacer(minLength: 0)
                }
                .padding(5)
                .background(palette.surface.swatch, in: .rect(cornerRadius: 4))
                Spacer(minLength: 0)
            }
            .padding(7)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(palette.background.swatch)
        }
        .frame(height: 40)
        .clipShape(.rect(cornerRadius: 6))
        .accessibilityHidden(true)
    }
}
