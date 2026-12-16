import SwiftUI
import UIKit

/// Los colores de la web, con su versión oscura.
enum Theme {
    static let bg = color(0xECEFF2, 0x0F151B)
    static let surface = color(0xFFFFFF, 0x18212A)
    static let sunk = color(0xF4F6F8, 0x131B22)
    static let ink = color(0x16212C, 0xE7ECF1)
    static let muted = color(0x5B6976, 0x98A6B3)
    static let line = color(0xD3D9DF, 0x2A3743)
    static let accent = color(0x2251C9, 0x7096F2)
    static let onAccent = color(0xFFFFFF, 0x0F151B)
    static let done = color(0x1C7F4E, 0x4CC98A)
    static let warn = color(0xB4441F, 0xF08A63)

    static func day(_ id: String) -> Color {
        switch id {
        case "A": color(0x2251C9, 0x7096F2)
        case "B": color(0xC8322B, 0xF0726B)
        case "C": color(0xB88C00, 0xE9C24A)
        case "R": color(0x2E8456, 0x5CC28C)
        default: accent
        }
    }

    /// Color de disco de gimnasio por tipo de sesión: 20 kg azul, 25 kg rojo, 15 kg amarillo, 10 kg
    /// verde.
    static func plate(_ type: SessionType) -> Color {
        switch type {
        case .strength: color(0x2251C9, 0x7096F2)
        case .run: color(0xC8322B, 0xF0726B)
        case .bike: color(0xB88C00, 0xE9C24A)
        case .mobility: color(0x2E8456, 0x5CC28C)
        case .rest: color(0xA9B3BC, 0x4A5764)
        }
    }

    /// Letra estrecha y gruesa, como Barlow Condensed en la web. Crece con el tamaño de texto del
    /// sistema.
    static func display(_ size: CGFloat) -> Font {
        let style: Font.TextStyle = switch size {
        case 34...: .largeTitle
        case 26..<34: .title
        case 21..<26: .title2
        case 19..<21: .title3
        default: .headline
        }
        return .system(style, weight: .bold).width(.condensed)
    }

    /// Para el número grande de la celebración.
    static let hero = Font.system(size: 72, weight: .black).width(.compressed)

    private static func color(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .dark ? uiColor(dark) : uiColor(light) })
    }

    private static func uiColor(_ hex: UInt32) -> UIColor {
        UIColor(red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

/// Tarjeta blanca con borde, como `.card` en la web.
struct CardStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: .rect(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line))
    }
}

/// Botón secundario a todo lo ancho.
struct GhostButtonStyle: ButtonStyle {
    var tint: Color = Theme.ink

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.medium))
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity, minHeight: 48)
            .padding(.horizontal, 10)
            .background(Theme.surface, in: .rect(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.line))
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// Botón principal azul, como `.primary` en la web.
struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.display(21))
            .textCase(.uppercase)
            .foregroundStyle(Theme.onAccent)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(Theme.accent, in: .rect(cornerRadius: 12))
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

extension View {
    func card() -> some View { modifier(CardStyle()) }
}

/// Texto pequeño en mayúsculas espaciadas.
struct Eyebrow: View {
    var text: String

    var body: some View {
        Text(text.uppercased())
            .font(.caption.weight(.semibold))
            .tracking(1)
            .foregroundStyle(Theme.muted)
    }
}
