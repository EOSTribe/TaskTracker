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

    static let appBackground = Color.dynamic(light: 0xF6F4EF, dark: 0x15130F)
    static let card = Color.dynamic(light: 0xFFFFFF, dark: 0x25211C)
    static let ink = Color.dynamic(light: 0x3A2F27, dark: 0xF2ECE4)
    static let inkSecondary = Color.dynamic(light: 0x8A7F75, dark: 0xA99D91)
    static let pill = Color.dynamic(light: 0xE8E3DB, dark: 0x3A342D)
    static let gold = Color(hex: 0xC9A876)
    static let cardBorder = Color.dynamic(light: 0xE6E0D6, dark: 0x3A342D)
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
