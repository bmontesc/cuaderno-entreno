import Foundation

/// Todo lo apuntado (log/sessions) y la lógica de las propuestas en gris y del resumen.
struct Logbook: Equatable {
    /// Del más reciente al más antiguo.
    private(set) var sessions: [LogSession] = []

    init(_ sessions: [LogSession] = []) {
        self.sessions = sessions
        sort()
    }

    func session(_ id: String) -> LogSession? { sessions.first { $0.id == id } }

    mutating func put(_ s: LogSession) {
        sessions.removeAll { $0.id == s.id }
        sessions.append(s)
        sort()
    }

    mutating func delete(_ id: String) { sessions.removeAll { $0.id == id } }

    private mutating func sort() {
        sessions.sort { $0.date != $1.date ? $0.date > $1.date : $0.id > $1.id }
    }

    static func id(date: String, planSession: String) -> String { "\(date)-\(planSession)" }

    /// El registro de una sesión del plan en esa semana, sea cual sea el día en que se hizo.
    /// Si hay varios (por ejemplo, uno vacío de antes de moverla), gana el que tiene datos.
    func entry(planSession: String, week: String) -> LogSession? {
        let all = sessions.filter { $0.planSession == planSession && Format.week($0.date) == week }
        return all.first(where: \.hasData) ?? all.first
    }

    // MARK: - Última vez y propuestas

    /// El entreno más reciente (que no sea el abierto) donde se apuntó este ejercicio.
    func lastTime(_ exerciseId: String, excluding currentId: String?) -> (date: String, exercise: LoggedExercise)? {
        for s in sessions where s.id != currentId {
            if let ex = s.exercise(exerciseId), ex.sets.contains(where: \.isFilled) { return (s.date, ex) }
        }
        return nil
    }

    /// Lo que sale en gris: lo que manda el plan; si no, lo de la última vez.
    func suggestion(_ item: ResolvedItem, _ i: Int, _ field: Field, excluding currentId: String?) -> String {
        if let rx = item.prescribed(field), !rx.isEmpty { return rx }
        let sets = lastTime(item.exercise.id, excluding: currentId)?.exercise.sets ?? []
        return i < sets.count ? sets[i][field] : ""
    }

    /// Lo que no se rellena se guarda con lo que estaba en gris (como fillSuggestions() en la web).
    func fillSuggestions(_ s: inout LogSession, _ resolved: ResolvedSession) {
        for block in resolved.blocks {
            for item in block.items {
                for i in 0..<item.sets {
                    for f in item.fields {
                        let sets = s.exercise(item.exercise.id)?.sets ?? []
                        if i < sets.count, !sets[i][f].isEmpty { continue }
                        let v = suggestion(item, i, f, excluding: s.id)
                        if !v.isEmpty { s.set(item.exercise.id, i, f, v, info: item.exercise) }
                    }
                }
            }
        }
        guard resolved.type == .run || resolved.type == .bike, let target = resolved.target else { return }
        if s.distanceKm == nil, let km = target.km { s.distanceKm = km }
        if (s.time ?? "").isEmpty, let min = target.minutes { s.time = Format.duration(min * 60) }
    }

    // MARK: - Resumen

    static let feel = Format.feel

    /// El texto que se comparte con el coach al terminar.
    static func summary(_ s: LogSession, checkin: Checkin?) -> String {
        var head = "\(s.title) · \(Format.date(s.date))"
        if let v = s.variant, v != "normal" { head += " (versión \(v))" }
        var lines = [head]
        lines += s.exercises.filter { $0.sets.contains(where: \.isFilled) }.map { "\($0.name): \(Format.sets($0))" }
        if s.distanceKm != nil || !(s.time ?? "").isEmpty {
            let km = s.distanceKm.map { Format.decimal($0) } ?? ""
            lines.append("\(s.type.name): \(Format.run(km: km, time: s.time ?? ""))")
        }
        if let w = s.watch { lines.append(w.text) }
        if let checkin { lines.append(checkinLine(checkin)) }
        if let v = s.variant, v != "normal", let why = s.variantWhy { lines.append("Por qué: \(why)") }
        if let f = s.feel, feel.indices.contains(f - 1) { lines.append("Sensación: \(feel[f - 1])") }
        if let n = s.notes, !n.isEmpty { lines.append("Notas: \(n)") }
        return lines.joined(separator: "\n")
    }

    static func checkinLine(_ k: Checkin) -> String {
        var parts = ["energía \(k.energy)/5", "sueño \(k.sleep)/5", "motivación \(k.motivation)/5"]
        parts += k.pain.filter { $0.level > 0 }.map { "dolor \($0.zone) \($0.level)/10" }
        if k.period { parts.append("regla") }
        if k.wantsBike { parts.append("quiere bici") }
        return "Check-in: " + parts.joined(separator: " · ")
    }
}
