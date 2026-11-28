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
        ZStack {
            LinearGradient(
                colors: isDark ? darkColors : lightColors,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Soft static Aero ambient glows rasterized once via Metal (.drawingGroup)
            Circle()
                .fill(Color(hex: 0xA855F7).opacity(isDark ? 0.16 : 0.12))
                .frame(width: 320, height: 320)
                .blur(radius: 70)
                .offset(x: -110, y: -220)

            Circle()
                .fill(Color(hex: 0x38BDF8).opacity(isDark ? 0.10 : 0.12))
                .frame(width: 280, height: 280)
                .blur(radius: 70)
                .offset(x: 130, y: 240)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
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

// MARK: - Clear Aero Glass Surface Modifier

struct AeroGlassModifier<S: InsettableShape>: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    let shape: S
    var tintColor: Color? = nil
    var tintOpacity: Double = 0.55
    var glowColor: Color? = nil
    var glowRadius: CGFloat = 10
    var shadowOpacity: Double? = nil
    var usesMaterial: Bool = true

    func body(content: Content) -> some View {
        let resolvedShadowOpacity = shadowOpacity ?? (usesMaterial ? (colorScheme == .dark ? 0.12 : 0.08) : 0)

        content
            .background {
                ZStack {
                    if usesMaterial {
                        shape
                            .fill(.ultraThinMaterial)
                            .conditionalShadow(
                                color: resolvedShadowOpacity > 0 ? .black.opacity(resolvedShadowOpacity) : nil,
                                radius: 12,
                                y: 4
                            )
                    } else {
                        shape
                            .fill(Color.white.opacity(colorScheme == .dark ? 0.10 : 0.14))
                    }

                    if let tintColor {
                        shape.fill(
                            LinearGradient(
                                colors: [
                                    tintColor.opacity(min(0.85, tintOpacity)),
                                    tintColor.opacity(max(0.08, tintOpacity * 0.72))
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    } else if usesMaterial {
                        shape.fill(Color.white.opacity(colorScheme == .dark ? 0.05 : 0.08))
                    }

                    // Delicate, clear crystal top reflection fading quickly by 35%
                    shape.fill(topGlossGradient)
                }
                .overlay {
                    shape.strokeBorder(refractionBorderGradient, lineWidth: 0.85)
                }
                .conditionalShadow(
                    color: glowColor.map { $0.opacity(0.28) },
                    radius: glowRadius,
                    y: 4
                )
                .allowsHitTesting(false)
            }
            .contentShape(shape)
    }

    private var topGlossGradient: LinearGradient {
        let topStrength: Double = (colorScheme == .dark && tintColor == nil) ? 0.16 : 0.22
        return LinearGradient(
            stops: [
                .init(color: .white.opacity(topStrength), location: 0.0),
                .init(color: .clear, location: 0.35)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private var refractionBorderGradient: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: .white.opacity(0.65), location: 0.0),
                .init(color: .white.opacity(0.12), location: 0.50),
                .init(color: .white.opacity(0.30), location: 1.0)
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
    var tintOpacity: Double = 0.55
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
        tintOpacity: Double = 0.55,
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
        tintOpacity: Double = 0.55,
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
