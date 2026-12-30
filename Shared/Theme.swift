import SwiftUI

// MARK: - Design system (monochrome)

enum Theme {
    static let background = Color.black
    static let card = Color(white: 0.07)
    static let cardRaised = Color(white: 0.11)
    static let cardStroke = Color(white: 0.15)
    static let accent = Color.white
    static let secondary = Color(white: 0.58)
    static let tertiary = Color(white: 0.38)
    static let toggleOn = Color(white: 0.42)
    static let radius: CGFloat = 20
    static let hPad: CGFloat = 20
}

extension View {
    /// Standard rounded card.
    func card(padding: CGFloat = 18, radius: CGFloat = Theme.radius) -> some View {
        self
            .padding(padding)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Theme.cardStroke, lineWidth: 1)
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
            .tracking(0.9)
            .foregroundStyle(color)
    }
}

/// Subtle press feedback for custom buttons.
struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .opacity(configuration.isPressed ? 0.85 : 1.0)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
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
        .font(.system(size: 16, weight: .semibold))
        .foregroundStyle(Color.black)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 15)
        .background(Color.white, in: Capsule())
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
        .font(.system(size: 15, weight: .medium))
        .foregroundStyle(Color.white)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(Theme.cardRaised, in: Capsule())
        .overlay(Capsule().strokeBorder(Theme.cardStroke, lineWidth: 1))
    }
}
