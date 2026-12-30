import SwiftUI

// MARK: - Design system (monochrome, with one soft light source)

enum Theme {
    static let background = Color.black
    static let card = Color(white: 0.065)
    static let cardRaised = Color(white: 0.105)
    static let cardStroke = Color(white: 0.15)
    static let accent = Color.white
    static let secondary = Color(white: 0.60)
    static let tertiary = Color(white: 0.40)
    static let toggleOn = Color(white: 0.42)
    static let radius: CGFloat = 24
    static let hPad: CGFloat = 20

    /// Top-lit hairline: brighter at the top edge, so cards read as lifted surfaces.
    static let rim = LinearGradient(
        colors: [Color.white.opacity(0.18), Color.white.opacity(0.05)],
        startPoint: .top,
        endPoint: .bottom
    )

    /// Shared spring for selections, reveals and state changes, so motion feels like one system.
    static let spring = Animation.spring(response: 0.45, dampingFraction: 0.82)
}

/// Warm light for the breathing flower: a golden core fading to deep amber, like a lit lantern.
enum Ember {
    static let gold = Color(red: 1.0, green: 0.84, blue: 0.52)
    static let amber = Color(red: 0.97, green: 0.56, blue: 0.27)
    static let deep = Color(red: 0.62, green: 0.24, blue: 0.10)
}

/// Rounded display face for headings: friendlier and more refined than the default.
func display(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font {
    .system(size: size, weight: weight, design: .rounded)
}

extension View {
    /// Standard rounded card with a top-lit rim.
    func card(padding: CGFloat = 18, radius: CGFloat = Theme.radius) -> some View {
        self
            .padding(padding)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Theme.rim, lineWidth: 1)
            )
    }
}

/// Small uppercase section heading.
struct SectionLabel: View {
    let text: String
    var color: Color = Theme.tertiary

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 11, weight: .semibold))
            .tracking(1.1)
            .foregroundStyle(color)
    }
}

/// Press feedback: a quick squeeze that springs back with a touch of overshoot.
struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .opacity(configuration.isPressed ? 0.88 : 1.0)
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PressableButtonStyle {
    static var pressable: PressableButtonStyle { PressableButtonStyle() }
}

/// White capsule, black text. One per screen.
struct PrimaryButtonLabel: View {
    let title: String
    var icon: String? = nil

    var body: some View {
        HStack(spacing: 8) {
            if let icon {
                Image(systemName: icon)
            }
            Text(title)
        }
        .font(.system(size: 16, weight: .semibold, design: .rounded))
        .foregroundStyle(Color.black)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(Color.white, in: Capsule())
        .shadow(color: Color.white.opacity(0.12), radius: 18, y: 4)
    }
}

/// Dark capsule, white text.
struct SecondaryButtonLabel: View {
    let title: String
    var icon: String? = nil

    var body: some View {
        HStack(spacing: 8) {
            if let icon {
                Image(systemName: icon)
            }
            Text(title)
        }
        .font(.system(size: 15, weight: .medium, design: .rounded))
        .foregroundStyle(Color.white)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(Theme.cardRaised, in: Capsule())
        .overlay(Capsule().strokeBorder(Theme.rim, lineWidth: 1))
    }
}
