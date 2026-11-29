import SwiftUI

// MARK: - Aero Background

struct AeroBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        StaticAeroGradientLayer(isDark: colorScheme == .dark)
            .drawingGroup()
            .ignoresSafeArea()
            .animation(.snappy(duration: 0.25), value: colorScheme)
    }
}

private struct StaticAeroGradientLayer: View {
    let isDark: Bool

    var body: some View {
        LinearGradient(
            colors: isDark ? darkColors : lightColors,
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var darkColors: [Color] {
        [
            Color(hex: 0x12071F),
            Color(hex: 0x240E40),
            Color(hex: 0x150826)
        ]
    }

    private var lightColors: [Color] {
        [
            Color(hex: 0xF3EEFA),
            Color(hex: 0xE4D7F5),
            Color(hex: 0xEDE5F8)
        ]
    }
}

// MARK: - Original Aero Surface Modifier (with Isolated Background Layer)

struct AeroGlassModifier<S: InsettableShape>: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    let shape: S
    var tintColor: Color? = nil
    var tintOpacity: Double = 0.72
    var glowColor: Color? = nil
    var glowRadius: CGFloat = 10
    var shadowOpacity: Double? = nil
    var usesMaterial: Bool = true

    func body(content: Content) -> some View {
        let resolvedShadowOpacity = shadowOpacity ?? 0

        content
            .background {
                ZStack {
                    if usesMaterial {
                        shape
                            .fill(.ultraThinMaterial.opacity(colorScheme == .dark ? 0.72 : 0.78))
                            .conditionalShadow(
                                color: resolvedShadowOpacity > 0 ? .black.opacity(resolvedShadowOpacity) : nil,
                                radius: 10,
                                y: 4
                            )
                    } else {
                        shape
                            .fill(Color.white.opacity(colorScheme == .dark ? 0.08 : 0.22))
                    }

                    if let tintColor {
                        shape.fill(
                            LinearGradient(
                                colors: [
                                    tintColor.opacity(min(0.90, tintOpacity)),
                                    tintColor.opacity(max(0.10, tintOpacity * 0.78))
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    } else {
                        shape.fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(colorScheme == .dark ? 0.06 : 0.28),
                                    Color.white.opacity(0.01)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    }
                }
                .overlay {
                    shape.strokeBorder(specularBorder, lineWidth: 1)
                }
                .conditionalShadow(
                    color: glowColor.map { $0.opacity(0.26) },
                    radius: glowRadius,
                    y: 4
                )
                .allowsHitTesting(false)
            }
            .contentShape(shape)
    }

    private var specularBorder: LinearGradient {
        let topLeadingOpacity = colorScheme == .dark ? 0.35 : 0.75
        return LinearGradient(
            stops: [
                .init(color: .white.opacity(topLeadingOpacity), location: 0.0),
                .init(color: .white.opacity(0.05), location: 0.5),
                .init(color: .white.opacity(0.15), location: 1.0)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

// MARK: - Aero Card Modifier

struct AeroCardModifier: ViewModifier {
    var verticalPadding: CGFloat = 16
    var horizontalPadding: CGFloat = 16
    var tintColor: Color? = nil
    var tintOpacity: Double = 0.72
    var glowColor: Color? = nil
    var shadowOpacity: Double? = nil
    var usesMaterial: Bool = true

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)

        content
            .padding(.vertical, verticalPadding)
            .padding(.horizontal, horizontalPadding)
            .frame(maxWidth: .infinity)
            .aeroGlass(
                in: shape,
                tintColor: tintColor,
                tintOpacity: tintOpacity,
                glowColor: glowColor,
                shadowOpacity: shadowOpacity,
                usesMaterial: usesMaterial
            )
    }
}

extension View {
    func aeroGlass<S: InsettableShape>(
        in shape: S,
        tintColor: Color? = nil,
        tintOpacity: Double = 0.72,
        glowColor: Color? = nil,
        glowRadius: CGFloat = 10,
        shadowOpacity: Double? = nil,
        usesMaterial: Bool = true
    ) -> some View {
        modifier(
            AeroGlassModifier(
                shape: shape,
                tintColor: tintColor,
                tintOpacity: tintOpacity,
                glowColor: glowColor,
                glowRadius: glowRadius,
                shadowOpacity: shadowOpacity,
                usesMaterial: usesMaterial
            )
        )
    }

    func aeroCard(
        verticalPadding: CGFloat = 16,
        horizontalPadding: CGFloat = 16,
        tintColor: Color? = nil,
        tintOpacity: Double = 0.72,
        glowColor: Color? = nil,
        shadowOpacity: Double? = nil,
        usesMaterial: Bool = true
    ) -> some View {
        modifier(
            AeroCardModifier(
                verticalPadding: verticalPadding,
                horizontalPadding: horizontalPadding,
                tintColor: tintColor,
                tintOpacity: tintOpacity,
                glowColor: glowColor,
                shadowOpacity: shadowOpacity,
                usesMaterial: usesMaterial
            )
        )
    }

    @ViewBuilder
    fileprivate func conditionalShadow(
        color: Color?,
        radius: CGFloat,
        y: CGFloat
    ) -> some View {
        if let color {
            shadow(color: color, radius: radius, x: 0, y: y)
        } else {
            self
        }
    }
}

// MARK: - Color Hex Helper

extension Color {
    init(hex: UInt, alpha: Double = 1.0) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }

    init(hex: String) {
        let cleaned = hex
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        if cleaned.count == 6, let hexValue = UInt(cleaned, radix: 16) {
            self.init(hex: hexValue)
        } else {
            self.init(hex: 0xA855F7)
        }
    }
}
