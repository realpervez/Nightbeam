import SwiftUI

/// Liquid Glass where the system has it, a frosted material before iOS 26.
/// Both follow Reduce Transparency on their own.
extension View {
    @ViewBuilder
    func glassSurface(_ shape: some InsettableShape, tint: Color? = nil, interactive: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            glassEffect(.regular.tint(tint).interactive(interactive), in: shape)
        } else {
            background {
                ZStack {
                    shape.fill(.regularMaterial)
                    if let tint { shape.fill(tint) }
                }
                .compositingGroup()
                .shadow(color: .black.opacity(0.18), radius: 16, y: 6)
            }
            .overlay(shape.strokeBorder(.white.opacity(0.22), lineWidth: 0.7))
        }
    }

    /// Bike and History: a calm backdrop with translucent cards on it.
    func rideListStyle() -> some View {
        scrollContentBackground(.hidden).background(RideBackdrop())
    }
}

/// Neighbouring glass shapes must share one container to blend and render cheaply.
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = 12
    @ViewBuilder let content: Content

    var body: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
    }
}

struct RideBackdrop: View {
    @Environment(\.colorScheme) private var colorScheme

    /// Ambient colours after n160tbt's, in the app's red: amber, red and pink on cream, or red and amber on near black.
    var body: some View {
        let dark = colorScheme == .dark
        ZStack {
            LinearGradient(colors: dark ? [Color(red: 0.016, green: 0.024, blue: 0.039), Color(red: 0.035, green: 0.051, blue: 0.086)]
                                        : [Color(red: 0.973, green: 0.965, blue: 0.945), Color(red: 0.937, green: 0.918, blue: 0.878)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            glow(dark ? .red.opacity(0.20) : .yellow.opacity(0.20), at: UnitPoint(x: 0.15, y: 0.12))
            glow(dark ? .orange.opacity(0.12) : .red.opacity(0.10), at: UnitPoint(x: 0.86, y: 0.22))
            glow(dark ? .red.opacity(0.12) : .pink.opacity(0.10), at: UnitPoint(x: 0.5, y: 0.85))
        }
        .ignoresSafeArea()
    }

    private func glow(_ color: Color, at center: UnitPoint) -> some View {
        RadialGradient(colors: [color, .clear], center: center, startRadius: 0, endRadius: 380)
    }
}

/// Round glass control floating over the map.
struct GlassCircleButton: View {
    let systemImage: String
    var size: CGFloat = 48
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.title3.weight(.semibold))
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .foregroundStyle(.primary)
                .frame(width: size, height: size)
                .contentShape(Circle())
        }
        .buttonStyle(PressStyle())
        .glassSurface(Circle(), interactive: true)
    }
}

/// Gives every custom control the same soft press response.
struct PressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.45)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// Quick-action pill used inside a glass panel, where nested glass would turn muddy.
struct PillStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(Color.primary.opacity(configuration.isPressed ? 0.16 : 0.08), in: Capsule())
            .contentShape(Capsule())
            .opacity(isEnabled ? 1 : 0.45)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// The one main action on a screen.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.title3.weight(.bold))
            .foregroundStyle(RideTheme.onAccent)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(RideTheme.accent.gradient, in: Capsule())
            .contentShape(Capsule())
            .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.45)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// The visible way to change or remove a saved row; swiping alone is easy to miss.
struct RowMenu<Items: View>: View {
    let name: String
    @ViewBuilder let items: Items

    var body: some View {
        Menu {
            items
        } label: {
            Image(systemName: "ellipsis.circle")
                .font(.title3)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Options for \(name)")
        .accessibilityIdentifier("options-\(name)")
    }
}
