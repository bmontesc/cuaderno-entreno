import Foundation

/// Lo que se celebra al terminar una sesión: lo hecho, cómo va la semana y la racha.
struct Celebration: Equatable, Identifiable {
    var id: String
    var title: String
    var planSession: String?
    var type: SessionType
    /// Kilos movidos (carga × repeticiones de las series con carga).
    var volumeKg: Double
    var sets: Int
    var km: Double?
    var weekDone: Int
    var weekPlanned: Int
    /// Semanas seguidas cumpliendo el plan, contando esta si ya está completa.
    var streakWeeks: Int
    /// La semana como una barra: primero los discos hechos (el de ahora, el último) y luego lo
    /// que falta.
    var plates: [Mark] = []

    struct Mark: Equatable, Identifiable {
        var id: String
        var type: SessionType
        var done: Bool
    }

    var weekComplete: Bool { weekPlanned > 0 && weekDone >= weekPlanned }

    static func make(_ s: LogSession, data d: DataSet, today: String) -> Celebration {
        let filled = s.exercises.flatMap(\.sets).filter(\.isFilled)
        let volume = s.exercises.filter { $0.load != nil }.flatMap(\.sets).reduce(0.0) { sum, e in
            let load = Format.number(e.load) ?? 0, reps = Format.number(e.count) ?? 0
            return sum + (load > 0 && reps > 0 ? load * reps : 0)
        }
        let weeks = GoalProgress.consistency(
            log: d.logbook, plans: d.plans, today: today, weeks: 12)
        let marks = plates(s, d)
        return Celebration(
            id: s.id, title: s.title, planSession: s.planSession, type: s.type, volumeKg: volume,
            sets: filled.count, km: s.distanceKm, weekDone: marks.filter(\.done).count,
            weekPlanned: marks.count, streakWeeks: streak(weeks), plates: marks)
    }

    /// Las sesiones de la semana (sin descansos), contadas igual que en la tira de Hoy.
    static func plates(_ s: LogSession, _ d: DataSet) -> [Mark] {
        let week = Format.week(s.date)
        guard let w = d.schedule(week: week) else { return [] }
        let marks = w.all.filter { !$0.isRest }.map { x in
            let status = SessionStatus.of(x, week: week, log: d.logbook, today: s.date)
            return Mark(id: x.id, type: x.session.type, done: status.isDone)
        }
        let isNow = { (m: Mark) in m.id == s.planSession }
        return marks.filter { $0.done && !isNow($0) } + marks.filter(isNow)
            + marks.filter { !$0.done && !isNow($0) }
    }

    /// Semanas completas seguidas hasta hoy. La semana en curso suma solo si ya está completa.
    static func streak(_ weeks: [GoalProgress.WeekCount]) -> Int {
        var list = weeks
        if let last = list.last, !complete(last) { list.removeLast() }
        var n = 0
        for w in list.reversed() {
            guard complete(w) else { break }
            n += 1
        }
        return n
    }

    private static func complete(_ w: GoalProgress.WeekCount) -> Bool {
        guard let need = w.planned, need > 0 else { return false }
        return w.done >= need
    }

    /// "1.414 kg" (con punto de miles también con 4 cifras, que es_ES no pone).
    var volumeText: String {
        let digits = String(Int(volumeKg.rounded()))
        var out = ""
        for (i, ch) in digits.reversed().enumerated() {
            if i > 0, i % 3 == 0 { out.append(".") }
            out.append(ch)
        }
        return String(out.reversed()) + " kg"
    }
}
