import SwiftUI

// MARK: - Aero Background

struct AeroBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        LinearGradient(
            colors: colorScheme == .dark ? darkColors : lightColors,
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 0.4), value: colorScheme)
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

// MARK: - Aero Glass Surface & Double-Bevel Modifier

struct AeroGlassModifier<S: InsettableShape>: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    let shape: S
    var tintColor: Color? = nil
    var tintOpacity: Double = 0.72
    var glowColor: Color? = nil
    var glowRadius: CGFloat = 12
    var shadowOpacity: Double = 0.18

    func body(content: Content) -> some View {
        content
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)

                    if let tintColor {
                        shape.fill(
                            LinearGradient(
                                colors: [
                                    tintColor.opacity(min(1, tintOpacity + 0.12)),
                                    tintColor.opacity(max(0.10, tintOpacity - 0.10))
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    } else {
                        // Frosted white/ice-blue sheen over ultraThinMaterial for crisp surface contrast
                        shape.fill(
                            LinearGradient(
                                colors: [
                                    Color(hex: 0xE6F6FF).opacity(colorScheme == .dark ? 0.15 : 0.22),
                                    Color.white.opacity(colorScheme == .dark ? 0.05 : 0.14)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    }

                    // Frutiger Aero top-half specular gloss layer
                    shape.fill(topGlossGradient)
                }
                .clipShape(shape)
            }
            .overlay {
                // Double-bevel edge: crisp outer contour + bright inner specular highlight
                ZStack {
                    shape
                        .strokeBorder(outerContourColor, lineWidth: 0.75)

                    shape
                        .inset(by: 0.75)
                        .strokeBorder(innerHighlightGradient, lineWidth: 1.25)
                }
                .allowsHitTesting(false)
            }
            .contentShape(shape)
            .shadow(color: .black.opacity(shadowOpacity), radius: 10, x: 0, y: 5)
            .shadow(
                color: (glowColor ?? .clear).opacity(glowColor == nil ? 0 : 0.42),
                radius: glowRadius,
                x: 0,
                y: 4
            )
    }

    private var topGlossGradient: LinearGradient {
        let topStrength: Double
        if tintColor != nil {
            topStrength = 0.46
        } else {
            topStrength = colorScheme == .dark ? 0.40 : 0.55
        }

        return LinearGradient(
            stops: [
                .init(color: .white.opacity(topStrength), location: 0.0),
                .init(color: .white.opacity(0.16), location: 0.24),
                .init(color: .white.opacity(0.08), location: 0.48),
                .init(color: .clear, location: 0.56)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private var outerContourColor: Color {
        if let tintColor {
            return tintColor.opacity(colorScheme == .dark ? 0.75 : 0.55)
        }
        return Color.black.opacity(colorScheme == .dark ? 0.45 : 0.16)
    }

    private var innerHighlightGradient: LinearGradient {
        let topOpacity: Double = (colorScheme == .dark && tintColor == nil) ? 0.76 : 0.90
        let midOpacity: Double = 0.35
        let bottomOpacity: Double = (colorScheme == .dark && tintColor == nil) ? 0.26 : 0.40

        return LinearGradient(
            stops: [
                .init(color: .white.opacity(topOpacity), location: 0.0),
                .init(color: .white.opacity(midOpacity), location: 0.50),
                .init(color: .white.opacity(bottomOpacity), location: 1.0)
            ],
            startPoint: .top,
            endPoint: .bottom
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
                glowColor: glowColor
            )
    }
}

extension View {
    func aeroGlass<S: InsettableShape>(
        in shape: S,
        tintColor: Color? = nil,
        tintOpacity: Double = 0.72,
        glowColor: Color? = nil,
        glowRadius: CGFloat = 12,
        shadowOpacity: Double = 0.18
    ) -> some View {
        modifier(
            AeroGlassModifier(
                shape: shape,
                tintColor: tintColor,
                tintOpacity: tintOpacity,
                glowColor: glowColor,
                glowRadius: glowRadius,
                shadowOpacity: shadowOpacity
            )
        )
    }

    func aeroCard(
        verticalPadding: CGFloat = 16,
        horizontalPadding: CGFloat = 16,
        tintColor: Color? = nil,
        tintOpacity: Double = 0.72,
        glowColor: Color? = nil
    ) -> some View {
        modifier(
            AeroCardModifier(
                verticalPadding: verticalPadding,
                horizontalPadding: horizontalPadding,
                tintColor: tintColor,
                tintOpacity: tintOpacity,
                glowColor: glowColor
            )
        )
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
