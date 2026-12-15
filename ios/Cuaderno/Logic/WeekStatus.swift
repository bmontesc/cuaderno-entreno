import Foundation

/// Cómo va cada sesión del plan: hecha, cambiada, no hecha, hoy o pendiente.
enum SessionStatus: Equatable {
    case done, changed(String), missed, today, pending, rest

    var label: String {
        switch self {
        case .done: "Hecha"
        case let .changed(how): "Cambiada (\(how))"
        case .missed: "No hecha"
        case .today: "Hoy"
        case .pending: "Pendiente"
        case .rest: "Descanso"
        }
    }

    var symbol: String {
        switch self {
        case .done: "checkmark.circle.fill"
        case .changed: "arrow.triangle.swap"
        case .missed: "xmark.circle"
        case .today: "smallcircle.filled.circle"
        case .pending: "circle"
        case .rest: "moon.zzz"
        }
    }

    static func of(_ p: PlanSession, date: String, log: Logbook, today: String) -> SessionStatus {
        if let s = log.session(Logbook.id(date: date, planSession: p.id)), s.isFinished || s.exercises.count > 0 {
            let variant = s.variant ?? "normal"
            if s.type != p.type { return .changed(s.type.name.lowercased()) }
            return variant == "normal" ? .done : .changed("versión \(variant)")
        }
        if p.type == .rest { return .rest }
        if date < today { return .missed }
        return date == today ? .today : .pending
    }
}
