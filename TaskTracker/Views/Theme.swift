import SwiftUI
import UIKit

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }

    static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255,
                           green: CGFloat((hex >> 8) & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255,
                           alpha: 1)
        })
    }

    // Lavender palette.
    static let appBackground = Color.dynamic(light: 0xF6F3FB, dark: 0x15121C)
    static let card = Color.dynamic(light: 0xFFFFFF, dark: 0x241F2E)
    static let ink = Color.dynamic(light: 0x3B3152, dark: 0xEEE9F8)
    static let inkSecondary = Color.dynamic(light: 0x857B98, dark: 0xA89FBB)
    static let pill = Color.dynamic(light: 0xE8E2F3, dark: 0x383147)
    /// Main accent.
    static let lavender = Color.dynamic(light: 0x9481CC, dark: 0xB3A3E3)
    static let lavenderLight = Color.dynamic(light: 0xE4DCF6, dark: 0x3E3556)
    static let cardBorder = Color.dynamic(light: 0xE5DFF0, dark: 0x383147)
}

struct CardBackground: ViewModifier {
    var radius: CGFloat = 20
    var padding: CGFloat = 16
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(Color.card, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

extension View {
    func card(radius: CGFloat = 20, padding: CGFloat = 16) -> some View {
        modifier(CardBackground(radius: radius, padding: padding))
    }
}

/// Rounded square with a white SF Symbol, like iOS settings rows.
struct IconTile: View {
    let symbol: String
    let color: Color
    var size: CGFloat = 36

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.48, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(color.gradient, in: RoundedRectangle(cornerRadius: size * 0.26, style: .continuous))
    }
}

/// Section title in serif style.
struct SerifTitle: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(.title2, design: .serif).weight(.semibold))
            .foregroundStyle(Color.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
