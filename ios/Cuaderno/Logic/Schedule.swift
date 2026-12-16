import Foundation

/// Una sesión del plan en el día en que toca de verdad, después de los cambios de la persona.
struct ScheduledSession: Equatable, Identifiable {
    var session: PlanSession
    /// El día en que la puso el coach.
    var plannedDate: String
    /// El día en que toca ahora (igual a `plannedDate` si no se movió).
    var date: String
    var skipped = false
    var reason: String?

    var id: String { session.id }
    var isMoved: Bool { date != plannedDate }
    var isRest: Bool { session.type == .rest }
}

struct ScheduledDay: Equatable, Identifiable {
    var date: String
    var sessions: [ScheduledSession]

    var id: String { date }
}

/// La semana tal como queda: el plan del coach con los cambios de log/changes encima.
struct WeekSchedule: Equatable {
    var week: String
    /// Los 7 días, de lunes a domingo.
    var days: [ScheduledDay]

    var all: [ScheduledSession] { days.flatMap(\.sessions) }
    func day(_ date: String) -> ScheduledDay? { days.first { $0.date == date } }
    func session(_ id: String) -> ScheduledSession? { all.first { $0.id == id } }
}

enum Schedule {
    /// Aplica los cambios al plan. Un cambio a un día fuera de la semana se ignora (la sesión sigue
    /// en su día).
    static func build(_ plan: WeekPlan, _ changes: WeekChanges?) -> WeekSchedule {
        let monday = Format.weekStart(plan.start)
        let dates = (0..<7).map { Format.addDays(monday, $0) }
        var placed: [String: [ScheduledSession]] = [:]
        for day in plan.days {
            for s in day.sessions {
                let c = changes?.change(s.id)
                let target = c?.date.flatMap { dates.contains($0) ? $0 : nil } ?? day.date
                let item = ScheduledSession(
                    session: s, plannedDate: day.date, date: target,
                    skipped: c?.isSkipped ?? false, reason: c?.reason)
                placed[target, default: []].append(item)
            }
        }
        // Dentro de un día: primero lo que ya estaba, luego lo que llegó, en el orden del plan.
        let days = dates.map { date in
            let list = placed[date] ?? []
            return ScheduledDay(
                date: date, sessions: list.filter { !$0.isMoved } + list.filter(\.isMoved))
        }
        return WeekSchedule(week: plan.week, days: days)
    }

    /// Sesiones de días anteriores que se quedaron sin hacer (ni hechas ni saltadas).
    static func leftovers(_ w: WeekSchedule, log: Logbook, today: String) -> [ScheduledSession] {
        w.all.filter { $0.date < today && isOpen($0, w, log) }
    }

    /// Lo que se puede hacer hoy en lugar de lo planificado: lo pendiente de otros días de la
    /// semana.
    static func alternatives(_ w: WeekSchedule, log: Logbook, today: String) -> [ScheduledSession] {
        w.all.filter { $0.date != today && isOpen($0, w, log) }
    }

    /// Sin hacer, sin saltar y sin ser descanso.
    static func isOpen(_ s: ScheduledSession, _ w: WeekSchedule, _ log: Logbook) -> Bool {
        !s.skipped && !s.isRest && !(log.entry(planSession: s.id, week: w.week)?.hasData ?? false)
    }

    /// Solo se mueve lo que no se ha empezado: lo apuntado ya tiene su fecha.
    static func canMove(_ s: ScheduledSession, _ w: WeekSchedule, _ log: Logbook) -> Bool {
        !(log.entry(planSession: s.id, week: w.week)?.hasData ?? false)
    }
}

// MARK: - Cambios

extension WeekChanges {
    /// Pasa la sesión a otro día. Si vuelve a su día, deja de contar como movida. Mover quita el
    /// «saltada».
    mutating func move(_ s: ScheduledSession, to date: String, at: String) {
        update(s, at: at) { c in
            c.date = date == s.plannedDate ? nil : date
            c.skipped = nil
            c.reason = nil
        }
    }

    /// Cada sesión pasa al día de la otra.
    mutating func swap(_ a: ScheduledSession, _ b: ScheduledSession, at: String) {
        move(a, to: b.date, at: at)
        move(b, to: a.date, at: at)
    }

    /// Lo que hay en un día pasa al otro y al revés. `sessions` son las que se pueden mover.
    mutating func swapDays(_ x: String, _ y: String, sessions: [ScheduledSession], at: String) {
        for s in sessions where s.date == x || s.date == y {
            move(s, to: s.date == x ? y : x, at: at)
        }
    }

    mutating func skip(_ s: ScheduledSession, reason: String?, at: String) {
        let text = reason?.trimmingCharacters(in: .whitespacesAndNewlines)
        update(s, at: at) { c in
            c.skipped = true
            c.reason = (text?.isEmpty ?? true) ? nil : text
        }
    }

    mutating func unskip(_ s: ScheduledSession, at: String) {
        update(s, at: at) { c in
            c.skipped = nil
            c.reason = nil
        }
    }

    /// Vuelve a como la puso el coach.
    mutating func restore(_ id: String) { sessions.removeAll { $0.id == id } }

    private mutating func update(
        _ s: ScheduledSession, at: String, _ change: (inout SessionChange) -> Void
    ) {
        var c =
            self.change(s.id)
            ?? SessionChange(
                id: s.id, plannedDate: s.plannedDate, date: s.isMoved ? s.date : nil, at: at)
        change(&c)
        c.at = at
        sessions.removeAll { $0.id == s.id }
        if c.isMoved || c.isSkipped { sessions.append(c) }
        sessions.sort {
            $0.plannedDate != $1.plannedDate ? $0.plannedDate < $1.plannedDate : $0.id < $1.id
        }
        updatedAt = at
    }
}
