import Foundation

/// Tarjetas automáticas con los umbrales de rules.json. Sin IA: cuentas sencillas sobre lo
/// apuntado.
struct Insight: Equatable, Identifiable {
    enum Level: Equatable { case good, info, warn }
    var id: String
    var level: Level
    var title: String
    var text: String
}

enum Insights {
    static func all(_ d: DataSet, today: String) -> [Insight] {
        let r = d.rules.insights ?? Rules.InsightRules()
        var out: [Insight] = []
        out += kmRamp(d.logbook, today: today, max: r.weeklyKmRampMax ?? 0.12)
        out += easyRunsTooHard(d, today: today, ceiling: r.easyRunZoneCeiling ?? 2)
        out += lowSleep(d.checkins, today: today, atMost: r.lowSleepAtMost ?? 2, days: r.lowSleepDays ?? 3)
        out += streak(d, today: today, minWeeks: r.streakMinWeeks ?? 3)
        out += records(d.logbook, today: today)
        out += goals(d, today: today)
        return out
    }

    /// Subida de km de una semana a otra por encima del límite.
    static func kmRamp(_ log: Logbook, today: String, max: Double) -> [Insight] {
        let weeks = GoalProgress.weekly(log, today: today, weeks: 3) { $0.type == .run ? $0.distanceKm ?? 0 : 0 }
        guard weeks.count == 3 else { return [] }
        let (prev, last, now) = (weeks[0].value, weeks[1].value, weeks[2].value)
        var out: [Insight] = []
        for (from, to, label) in [(prev, last, "la semana pasada"), (last, now, "esta semana")] where from > 0 {
            let ramp = (to - from) / from
            if ramp > max {
                out.append(Insight(id: "ramp-\(label)", level: .warn, title: "Subida de km fuerte",
                                   text: "\(label.capitalized): \(Format.decimal(from, digits: 1)) → \(Format.decimal(to, digits: 1)) km "
                                       + "(+\(Int((ramp * 100).rounded())) %). Tu límite es un \(Int(max * 100)) %."))
            }
        }
        return out
    }

    /// Rodajes que debían ser suaves con la FC media por encima del techo de zona.
    static func easyRunsTooHard(_ d: DataSet, today: String, ceiling: Int) -> [Insight] {
        guard let limit = d.profile?.hrZones?.first(where: { $0.zone == ceiling })?.max else { return [] }
        return d.logbook.sessions.filter { Format.daysAgo($0.date, today: today) <= 14 && $0.type == .run }
            .compactMap { s -> Insight? in
                guard let hr = s.watch?.avgHR, hr > limit, let zone = plannedZone(s, d), zone <= ceiling else { return nil }
                return Insight(id: "easy-\(s.id)", level: .warn, title: "Rodaje suave demasiado rápido",
                               text: "\(Format.date(s.date)): FC media \(hr), por encima de tu zona \(ceiling) (hasta \(limit)). "
                                   + "Baja el ritmo para que sea de verdad suave.")
            }
    }

    private static func plannedZone(_ s: LogSession, _ d: DataSet) -> Int? {
        let week = d.schedule(week: Format.week(s.date))
        guard let id = s.planSession, let p = week?.session(id)?.session else { return nil }
        return p.variants[s.variant ?? "normal"]?.target?.zone
    }

    /// Varias noches malas en la última semana.
    static func lowSleep(_ checkins: [String: Checkin], today: String, atMost: Int, days: Int) -> [Insight] {
        let bad = checkins.values.filter { Format.daysAgo($0.date, today: today) < 7 && $0.sleep <= atMost }
        guard bad.count >= days else { return [] }
        return [Insight(id: "sleep", level: .warn, title: "Duermes poco",
                        text: "\(bad.count) días de los últimos 7 con sueño ≤ \(atMost)/5. Prioriza descansar; "
                            + "la app elegirá versiones suaves esos días.")]
    }

    /// Semanas seguidas cumpliendo lo planificado.
    static func streak(_ d: DataSet, today: String, minWeeks: Int) -> [Insight] {
        let weeks = GoalProgress.consistency(log: d.logbook, plans: d.plans, today: today, weeks: 12).dropLast()
        let target = d.goals.first { $0.category == .consistency && $0.isActive }?.target
        var n = 0
        for w in weeks.reversed() {
            guard let need = w.planned ?? target, need > 0, w.done >= need else { break }
            n += 1
        }
        guard n >= minWeeks else { return [] }
        return [Insight(id: "streak", level: .good, title: "Racha de \(n) semanas",
                        text: "Llevas \(n) semanas seguidas cumpliendo todo lo planificado.")]
    }

    /// Récords de la última semana: 1RM estimado por ejercicio y tirada más larga.
    static func records(_ log: Logbook, today: String) -> [Insight] {
        var best: [String: (value: Double, date: String, name: String)] = [:]
        var out: [Insight] = []
        for s in log.sessions.reversed() {
            for ex in s.exercises where ex.load != nil {
                let top = ex.sets.compactMap { e -> Double? in
                    guard let l = Format.number(e.load), let r = Format.number(e.count), l > 0, r > 0 else { return nil }
                    return GoalProgress.e1rm(load: l, reps: r)
                }.max()
                guard let top else { continue }
                if let old = best[ex.id], top > old.value + 0.01, Format.daysAgo(s.date, today: today) < 7 {
                    out.removeAll { $0.id == "pr-\(ex.id)" }
                    out.append(Insight(id: "pr-\(ex.id)", level: .good, title: "Récord en \(ex.name)",
                                       text: "1RM estimado de \(Format.decimal(top, digits: 1)) kg (antes \(Format.decimal(old.value, digits: 1)))."))
                }
                if top > best[ex.id]?.value ?? 0 { best[ex.id] = (top, s.date, ex.name) }
            }
        }
        let runs = GoalProgress.runs(log)
        if let longest = runs.max(by: { $0.km < $1.km }), Format.daysAgo(longest.date, today: today) < 7,
           runs.filter({ $0.km >= longest.km }).count == 1, runs.count > 1 {
            out.append(Insight(id: "pr-long", level: .good, title: "Tu tirada más larga",
                               text: "\(Format.decimal(longest.km)) km el \(Format.date(longest.date))."))
        }
        return out
    }

    /// ¿Llega cada objetivo a tiempo? Tendencia de las últimas 8 semanas llevada a la fecha límite.
    static func goals(_ d: DataSet, today: String) -> [Insight] {
        d.goals.filter(\.isActive).compactMap { g in
            switch g.category {
            case .run:
                let s = GoalProgress.run(g, log: d.logbook, today: today)
                guard let p = s.predicted, let t = g.target else { return nil }
                if p <= t { return Insight(id: "goal-\(g.id)", level: .good, title: g.title, text: "Vas en camino: previsión \(Format.duration(Int(p))).") }
                let projected = project(s.predictions, today: today, deadline: g.deadline)
                let ok = projected.map { $0 <= t } ?? false
                return Insight(id: "goal-\(g.id)", level: ok ? .info : .warn, title: g.title,
                               text: "Previsión \(Format.duration(Int(p))) para \(Format.duration(Int(t))). "
                                   + (projected.map { "A este ritmo de mejora, el día de la carrera: \(Format.duration(Int($0)))." } ?? ""))
            case .strength:
                let points = GoalProgress.strength(g, log: d.logbook)
                guard let now = points.last?.value, let t = g.target else { return nil }
                if now >= t { return Insight(id: "goal-\(g.id)", level: .good, title: g.title, text: "¡Conseguido!") }
                let projected = project(points, today: today, deadline: g.deadline)
                let ok = projected.map { $0 >= t } ?? false
                return Insight(id: "goal-\(g.id)", level: ok ? .good : .warn, title: g.title,
                               text: ok ? "Vas en camino: a este ritmo llegas a \(Format.decimal(projected!, digits: 0)) \(g.unit ?? "")."
                                   : "A este ritmo no llegas a tiempo (\(Format.decimal(projected ?? now, digits: 0)) de \(Format.decimal(t)) \(g.unit ?? ""))."
                                   + " Coméntalo con tu coach.")
            default:
                return nil
            }
        }
    }

    /// Recta de mínimos cuadrados de las últimas 8 semanas, evaluada en la fecha límite.
    static func project(_ points: [GoalProgress.Point], today: String, deadline: String?) -> Double? {
        guard let deadline else { return nil }
        let recent = points.filter { Format.daysAgo($0.date, today: today) <= 56 }
        guard recent.count >= 3 else { return nil }
        let xs = recent.map { Double(-Format.daysAgo($0.date, today: today)) }, ys = recent.map(\.value)
        let mx = xs.reduce(0, +) / Double(xs.count), my = ys.reduce(0, +) / Double(ys.count)
        let sxx = xs.map { ($0 - mx) * ($0 - mx) }.reduce(0, +)
        guard sxx > 0 else { return nil }
        let slope = zip(xs, ys).map { ($0 - mx) * ($1 - my) }.reduce(0, +) / sxx
        return my + slope * (Double(-Format.daysAgo(deadline, today: today)) - mx)
    }
}
