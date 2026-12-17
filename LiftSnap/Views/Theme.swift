import SwiftUI

extension Color {
    /// LiftSnap teal, #4AD3CC.
    static let brand = Color(red: 74 / 255, green: 211 / 255, blue: 204 / 255)
    /// Dark ink for text and icons on teal.
    static let brandInk = Color(red: 0.03, green: 0.15, blue: 0.15)
}

/// Filled teal capsule button.
struct BrandButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .foregroundStyle(Color.brandInk)
            .background(Color.brand, in: Capsule())
            .opacity(configuration.isPressed ? 0.75 : 1)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
    }
}

/// Round frosted-glass icon button used over the camera.
struct GlassIconButton: View {
    let systemImage: String
    var label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 46, height: 46)
                .background(.ultraThinMaterial, in: Circle())
        }
        .accessibilityLabel(label)
    }
}
