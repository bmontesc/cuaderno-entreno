import Foundation

/// Hoy: elegir la sesión, la variante según el check-in, apuntar series y terminar.
extension AppModel {
    var todaySessions: [PlanSession] { data.sessions(on: today) }
    var checkin: Checkin? { data.checkins[today] }

    var selected: PlanSession? {
        todaySessions.first { $0.id == selectedPlanSession }
            ?? todaySessions.first { $0.type != .rest } ?? todaySessions.first
    }

    func select(_ id: String) {
        if touched { saveNow() }
        selectedPlanSession = id
        refreshToday()
    }

    /// Cambia la variante a mano (por ejemplo, de normal a suave).
    func setVariant(_ key: String) {
        guard let p = selected else { return }
        variantOverride[p.id] = key
        refreshToday()
        guard var s = current, let r = resolved else { return }
        s.variant = key
        s.variantWhy = choice?.why
        s.type = r.type
        s.title = r.title
        current = s
        if touched { scheduleSave() }
    }

    /// Recalcula variante, sesión resuelta y registro abierto.
    func refreshToday() {
        guard let p = selected else {
            choice = nil
            resolved = nil
            current = nil
            return
        }
        let id = Logbook.id(date: today, planSession: p.id)
        let existing = data.logbook.session(id)
        if let key = variantOverride[p.id] {
            choice = RuleEngine.Choice(variant: key, why: "Elegida a mano.", rule: nil)
        } else if let key = existing?.variant, p.variants[key] != nil {
            choice = RuleEngine.Choice(variant: key, why: existing?.variantWhy ?? "", rule: nil)
        } else {
            choice = RuleEngine.choose(p, checkin: checkin, rules: data.rules)
        }
        let r = SessionBuilder.resolve(p, variant: choice!.variant, library: data.library, templates: data.templates)
        resolved = r
        if current?.id != id || !touched {
            current = existing ?? LogSession(
                id: id, date: today, week: Format.week(today), planSession: p.id, type: r.type,
                variant: r.variantKey, variantWhy: choice?.why, title: r.title, source: "app")
            touched = false
        }
        saveStatus = sessionState
    }

    var sessionState: String {
        guard let s = current else { return "" }
        return s.isFinished ? "Terminado y guardado" : s.startedAt != nil ? "Guardado" : "Sin empezar"
    }

    // MARK: - Series

    func value(_ item: ResolvedItem, _ i: Int, _ f: Field) -> String {
        let sets = current?.exercise(item.exercise.id)?.sets ?? []
        return i < sets.count ? sets[i][f] : ""
    }

    func isDone(_ item: ResolvedItem, _ i: Int) -> Bool {
        let sets = current?.exercise(item.exercise.id)?.sets ?? []
        return i < sets.count && sets[i].done
    }

    func suggestion(_ item: ResolvedItem, _ i: Int, _ f: Field) -> String {
        data.logbook.suggestion(item, i, f, excluding: current?.id)
    }

    func lastTime(_ item: ResolvedItem) -> (date: String, exercise: LoggedExercise)? {
        data.logbook.lastTime(item.exercise.id, excluding: current?.id)
    }

    func setValue(_ item: ResolvedItem, _ i: Int, _ f: Field, _ v: String) {
        current?.set(item.exercise.id, i, f, v, info: item.exercise)
        changed()
    }

    /// Marca la serie: lo vacío se rellena con lo que estaba en gris y, al acabar el bloque,
    /// descanso.
    func toggleDone(_ item: ResolvedItem, _ i: Int, block: ResolvedBlock) {
        let on = !isDone(item, i)
        if on {
            for f in item.fields where value(item, i, f).isEmpty {
                let hint = suggestion(item, i, f)
                if !hint.isEmpty { current?.set(item.exercise.id, i, f, hint, info: item.exercise) }
            }
        }
        current?.setDone(item.exercise.id, i, on, info: item.exercise)
        changed()
        if on, block.items.last?.id == item.id { timer.start("Descanso", seconds: block.rest) }
    }

    func setRun(km: String) {
        current?.distanceKm = km.isEmpty ? nil : Format.number(km)
        changed()
    }

    func setRun(time: String) {
        current?.time = time.isEmpty ? nil : time
        changed()
    }

    func setFeel(_ f: Int) {
        let now = current?.feel
        current?.feel = now == f ? nil : f
        changed()
    }

    func setNotes(_ n: String) {
        current?.notes = n
        changed()
    }

    // MARK: - Terminar y enviar

    func finish() {
        let first = current?.isFinished == false
        fillSuggestions()
        current?.finishedAt = Format.timestamp()
        saveNow()
        guard let s = current else { return }
        if first { celebration = Celebration.make(s, data: data, today: today) }
        Task { await saveFinishedToHealth(s) }
    }

    func summaryToSend() -> String {
        fillSuggestions()
        saveNow()
        return current.map { Logbook.summary($0, checkin: checkin) } ?? ""
    }

    private func fillSuggestions() {
        guard var s = current, let r = resolved else { return }
        data.logbook.fillSuggestions(&s, r)
        current = s
    }

    private func changed() {
        touched = true
        scheduleSave()
    }

    /// Guarda a los 0,7 s del último cambio (como la web), para no escribir en cada tecla.
    func scheduleSave() {
        saveStatus = "Guardando…"
        saveTask?.cancel()
        saveTask = Task {
            try? await Task.sleep(for: .milliseconds(700))
            if !Task.isCancelled { saveNow() }
        }
    }

    func saveNow() {
        saveTask?.cancel()
        guard var s = current else { return }
        let now = Format.timestamp()
        if s.startedAt == nil { s.startedAt = now }
        s.updatedAt = now
        current = s
        do {
            try write(s, to: DataWriter.sessionPath(s))
            data.logbook.put(s)
            touched = false
            saveStatus = "Guardado " + Date().formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
        } catch {
            saveStatus = "No se pudo guardar en el móvil. Toca Terminar para reintentar"
        }
    }
}
