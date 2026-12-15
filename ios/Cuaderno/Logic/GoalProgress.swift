import Foundation

/// Cálculos de progreso de cada tipo de objetivo, a partir de lo apuntado. Sin IA: fórmulas conocidas.
enum GoalProgress {
    struct Point: Equatable, Identifiable {
        var id: String { label + date }
        var date: String
        var label: String
        var value: Double
    }

    // MARK: - Carrera

    struct RunStatus: Equatable {
        /// Tiempo previsto en segundos para la distancia del objetivo (fórmula de Riegel).
        var predicted: Double?
        var predictions: [Point]
        var weeklyKm: [Point]
        var longestRecentKm: Double
        var requiredLongKm: Double?
        var daysLeft: Int?
    }

    /// Riegel: T2 = T1 × (D2 / D1)^1,06.
    static func riegel(seconds: Double, km: Double, toKm: Double) -> Double {
        seconds * pow(toKm / km, 1.06)
    }

    static func runs(_ log: Logbook) -> [(date: String, km: Double, seconds: Double)] {
        log.sessions.compactMap { s in
            guard s.type == .run, let km = s.distanceKm, km > 0, let t = s.time else { return nil }
            let min = Format.minutes(t)
            return min > 0 && min.isFinite ? (s.date, km, min * 60) : nil
        }
    }

    static func run(_ goal: Goal, log: Logbook, today: String) -> RunStatus {
        let distance = goal.distanceKm ?? 10
        let all = runs(log).filter { $0.km >= min(3, distance) }.sorted { $0.date < $1.date }
        let predictions = all.map {
            Point(date: $0.date, label: "Previsión", value: riegel(seconds: $0.seconds, km: $0.km, toKm: distance))
        }
        let recent = predictions.filter { Format.daysAgo($0.date, today: today) <= 42 }
        let longest = runs(log).filter { Format.daysAgo($0.date, today: today) <= 28 }.map(\.km).max() ?? 0
        return RunStatus(
            predicted: recent.map(\.value).min(), predictions: predictions,
            weeklyKm: weekly(log, today: today) { $0.type == .run ? $0.distanceKm ?? 0 : 0 },
            longestRecentKm: longest, requiredLongKm: goal.longRunKm ?? goal.distanceKm,
            daysLeft: goal.deadline.map { -Format.daysAgo($0, today: today) })
    }

    /// Ritmo (s/km) de las carreras con la FC media dentro de una zona: si baja, mejoras la forma aeróbica.
    static func paceAtHR(_ log: Logbook, zone: Profile.HRZone?) -> [Point] {
        guard let zone else { return [] }
        return log.sessions.reversed().compactMap { s in
            guard s.type == .run, let hr = s.watch?.avgHR, hr >= zone.min, hr <= zone.max,
                  let km = s.distanceKm, km > 0, let t = s.time else { return nil }
            let min = Format.minutes(t)
            return min > 0 && min.isFinite ? Point(date: s.date, label: "Ritmo", value: min * 60 / km) : nil
        }
    }

    // MARK: - Fuerza

    /// Epley: 1RM ≈ carga × (1 + reps / 30).
    static func e1rm(load: Double, reps: Double) -> Double { reps <= 1 ? load : load * (1 + reps / 30) }

    /// Mejor valor por entreno para los ejercicios del objetivo (1RM estimado o repes con la carga fija).
    static func strength(_ goal: Goal, log: Logbook) -> [Point] {
        let ids = Set(goal.exercises ?? [])
        return log.sessions.reversed().compactMap { s in
            let values = s.exercises.filter { ids.contains($0.id) }.flatMap(\.sets).compactMap { e -> Double? in
                guard let reps = Format.number(e.count), reps > 0 else { return nil }
                let load = Format.number(e.load) ?? 0
                if goal.metric == "reps_at_load" { return load >= (goal.load ?? 0) ? reps : nil }
                return load > 0 ? e1rm(load: load, reps: reps) : nil
            }
            return values.max().map { Point(date: s.date, label: goal.unit ?? "", value: $0) }
        }
    }

    // MARK: - Habilidad

    struct MilestoneState: Equatable, Identifiable {
        var id: String { milestone.id }
        var milestone: Goal.Milestone
        /// Fecha en que se consiguió según los registros (o "" si se marcó a mano).
        var achievedOn: String?
        var achieved: Bool { achievedOn != nil }
    }

    static func milestones(_ goal: Goal, log: Logbook) -> [MilestoneState] {
        (goal.milestones ?? []).map { m in
            if m.done == true { return MilestoneState(milestone: m, achievedOn: "") }
            guard let rule = m.rule else { return MilestoneState(milestone: m, achievedOn: nil) }
            let first = log.sessions.reversed().first { s in
                guard let ex = s.exercise(rule.exercise) else { return false }
                return ex.sets.filter { meets(rule, $0) }.count >= (rule.setsAtLeast ?? 1)
            }
            return MilestoneState(milestone: m, achievedOn: first?.date)
        }
    }

    static func meets(_ r: Goal.MilestoneRule, _ e: Entry) -> Bool {
        guard let count = Format.number(e.count), count > 0 else { return false }
        let load = Format.number(e.load)
        if let min = r.countAtLeast, count < min { return false }
        if let max = r.loadAtMost, (load ?? .infinity) > max { return false }
        if let min = r.loadAtLeast, (load ?? 0) < min { return false }
        return true
    }

    // MARK: - Constancia y bici

    struct WeekCount: Equatable, Identifiable {
        var id: String { week }
        var week: String
        var done: Double
        var planned: Double?
    }

    /// Sesiones hechas por semana frente a las planificadas (sin contar descansos).
    static func consistency(log: Logbook, plans: [String: WeekPlan], today: String, weeks: Int = 8) -> [WeekCount] {
        weekStarts(today: today, count: weeks).map { start in
            let end = Format.addDays(start, 6)
            let done = log.sessions.filter { $0.date >= start && $0.date <= end && $0.isFinished && $0.type != .rest }
            let planned = plans[Format.week(start)]?.days.flatMap(\.sessions).filter { $0.type != .rest }.count
            return WeekCount(week: start, done: Double(done.count), planned: planned.map(Double.init))
        }
    }

    /// Minutos de bici por semana.
    static func bikeMinutes(log: Logbook, today: String) -> [Point] {
        weekly(log, today: today) { $0.type == .bike ? Format.minutes($0.time ?? "").nanToZero : 0 }
    }

    /// Suma por semana (lunes) de las últimas `weeks` semanas.
    static func weekly(_ log: Logbook, today: String, weeks: Int = 8, _ value: (LogSession) -> Double) -> [Point] {
        weekStarts(today: today, count: weeks).map { start in
            let end = Format.addDays(start, 6)
            let total = log.sessions.filter { $0.date >= start && $0.date <= end }.map(value).reduce(0, +)
            return Point(date: start, label: "Semana", value: total)
        }
    }

    static func weekStarts(today: String, count: Int) -> [String] {
        let monday = Format.weekStart(today)
        return (0..<count).reversed().map { Format.addDays(monday, -7 * $0) }
    }
}

extension Double {
    var nanToZero: Double { isFinite ? self : 0 }
}
