import SwiftUI

/// Muelles de la app. Con Reducir movimiento, un fundido corto en su lugar.
enum Motion {
    /// Para cambios de estado (mover, seleccionar): sin rebote.
    static func snappy(_ reduce: Bool) -> Animation {
        reduce ? .easeInOut(duration: 0.2) : .spring(response: 0.35, dampingFraction: 1)
    }

    /// Para lo que llega con impulso (soltar al arrastrar, la celebración): un poco de rebote.
    static func bouncy(_ reduce: Bool) -> Animation {
        reduce ? .easeInOut(duration: 0.2) : .spring(response: 0.4, dampingFraction: 0.72)
    }

    /// Lo que aparece: deslizar desde abajo, o solo fundido con Reducir movimiento.
    static func rise(_ reduce: Bool) -> AnyTransition {
        reduce ? .opacity : .move(edge: .bottom).combined(with: .opacity)
    }
}

/// Encoge un poco al pulsar, al instante (respuesta en el toque, no al soltar).
struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.2, dampingFraction: 1), value: configuration.isPressed)
    }
}
