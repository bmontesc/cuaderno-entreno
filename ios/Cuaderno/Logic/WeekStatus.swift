import Foundation

/// Cómo va cada sesión del plan: hecha, cambiada, saltada, no hecha, hoy o pendiente.
enum SessionStatus: Equatable {
    case done, changed(String), skipped(String?), missed, today, pending, rest

    var label: String {
        switch self {
        case .done: "Hecha"
        case let .changed(how): "Cambiada (\(how))"
        case .skipped: "Saltada"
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
        case .skipped: "forward.end"
        case .missed: "xmark.circle"
        case .today: "smallcircle.filled.circle"
        case .pending: "circle"
        case .rest: "moon.zzz"
        }
    }

    /// Hecha o cambiada (cuenta como hecha).
    var isDone: Bool {
        switch self {
        case .done, .changed: true
        default: false
        }
    }

    /// El estado en el día en que toca ahora. El registro se busca en toda la semana: si se hizo
    /// otro día, vale.
    static func of(_ s: ScheduledSession, week: String, log: Logbook, today: String)
        -> SessionStatus
    {
        let p = s.session
        if let e = log.entry(planSession: p.id, week: week), e.hasData {
            if e.type != p.type { return .changed(e.type.name.lowercased()) }
            let variant = e.variant ?? "normal"
            return variant == "normal" ? .done : .changed("versión \(variant)")
        }
        if s.skipped { return .skipped(s.reason) }
        if p.type == .rest { return .rest }
        if s.date < today { return .missed }
        return s.date == today ? .today : .pending
    }

    /// Sin cambios de la persona: la sesión en el día que puso el coach.
    static func of(_ p: PlanSession, date: String, log: Logbook, today: String) -> SessionStatus {
        let s = ScheduledSession(session: p, plannedDate: date, date: date)
        return of(s, week: Format.week(date), log: log, today: today)
    }
}
