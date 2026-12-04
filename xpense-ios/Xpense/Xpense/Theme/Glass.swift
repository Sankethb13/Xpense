import SwiftUI

/// Soft gradient background with color "blobs" so the glass material has
/// something to refract — this is what makes Liquid Glass look like glass
/// on iOS 26 (it refracts whatever is behind it).
struct GlassBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(uiColor: .systemGroupedBackground), Color(uiColor: .secondarySystemGroupedBackground)],
                startPoint: .top,
                endPoint: .bottom
            )
            Circle()
                .fill(Color.blue.opacity(0.28))
                .frame(width: 280, height: 280)
                .blur(radius: 90)
                .offset(x: -110, y: -260)
            Circle()
                .fill(Color.pink.opacity(0.22))
                .frame(width: 260, height: 260)
                .blur(radius: 90)
                .offset(x: 120, y: 140)
            Circle()
                .fill(Color.cyan.opacity(0.18))
                .frame(width: 240, height: 240)
                .blur(radius: 90)
                .offset(x: 40, y: 320)
        }
        .ignoresSafeArea()
    }
}

extension View {
    /// Liquid Glass card. The system glass material blurs and refracts the
    /// background; the fill + shadow underneath are a fallback that still
    /// looks glassy if the glassEffect line is removed (see README).
    func glassCard(cornerRadius: CGFloat = 24) -> some View {
        modifier(GlassCardModifier(cornerRadius: cornerRadius))
    }
}

private struct GlassCardModifier: ViewModifier {
    let cornerRadius: CGFloat
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content
            .padding(16)
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(scheme == .dark ? Color.white.opacity(0.08) : Color.white.opacity(0.45))
                    .shadow(color: .black.opacity(0.08), radius: 14, y: 8)
            }
            .glassEffect(.regular, in: .rect(cornerRadius: cornerRadius)) // GLASS: iOS 26
    }
}

// MARK: - Prominent (blue→indigo) CTA button

extension ButtonStyle where Self == GlassProminentButtonStyle {
    static var glassProminent: GlassProminentButtonStyle { .init() }
}

struct GlassProminentButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background {
                LinearGradient(
                    colors: [.blue, .indigo],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .glassEffect(.prominent, in: .rect(cornerRadius: 22)) // GLASS: iOS 26
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
