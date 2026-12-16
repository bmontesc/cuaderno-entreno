import Foundation

/// El último cambio de la semana, para poder deshacerlo.
struct UndoStep: Equatable, Identifiable {
    var id = UUID()
    var message: String
    var week: String
    /// Cómo estaba log/changes antes del cambio.
    var previous: WeekChanges?
}

/// La semana de Hoy: verla, mover, intercambiar y saltar sesiones (en log/changes, nunca en plan/).
extension AppModel {
    var week: String { Format.week(today) }
    var schedule: WeekSchedule? { data.schedule(week: week) }
    /// El día que se ve en la tira (hoy si no se ha tocado otro).
    var dayShown: String { shownDay ?? today }

    func show(day: String) {
        shownDay = day == today ? nil : day
    }

    func status(_ s: ScheduledSession) -> SessionStatus {
        SessionStatus.of(s, week: week, log: data.logbook, today: today)
    }

    func canMove(_ s: ScheduledSession) -> Bool {
        schedule.map { Schedule.canMove(s, $0, data.logbook) } ?? false
    }

    /// Sin hacer, sin saltar y sin ser descanso.
    func isOpen(_ s: ScheduledSession) -> Bool {
        schedule.map { Schedule.isOpen(s, $0, data.logbook) } ?? false
    }

    var leftovers: [ScheduledSession] {
        schedule.map { Schedule.leftovers($0, log: data.logbook, today: today) } ?? []
    }

    var alternatives: [ScheduledSession] {
        schedule.map { Schedule.alternatives($0, log: data.logbook, today: today) } ?? []
    }

    /// Las de hoy, también las saltadas (para poder deshacerlo).
    var todayScheduled: [ScheduledSession] { data.scheduled(on: today) }

    // MARK: - Cambios

    func move(_ s: ScheduledSession, to date: String) {
        guard canMove(s), date != s.date else { return }
        apply("«\(s.session.title)» pasa al \(Format.dayName(date))") {
            $0.move(s, to: date, at: $1)
        }
    }

    func swap(_ a: ScheduledSession, _ b: ScheduledSession) {
        guard canMove(a), canMove(b) else { return }
        apply("Cambiadas «\(a.session.title)» y «\(b.session.title)»") { $0.swap(a, b, at: $1) }
    }

    /// Lo de un día pasa al otro y al revés (lo ya hecho se queda donde está).
    func swapDays(_ x: String, _ y: String) {
        guard x != y, let w = schedule else { return }
        let movable = w.all.filter { canMove($0) }
        apply("Cambiados el \(Format.dayName(x)) y el \(Format.dayName(y))") {
            $0.swapDays(x, y, sessions: movable, at: $1)
        }
    }

    func skip(_ s: ScheduledSession, reason: String?) {
        apply("Saltada «\(s.session.title)»") { $0.skip(s, reason: reason, at: $1) }
    }

    func unskip(_ s: ScheduledSession) {
        apply("«\(s.session.title)» vuelve al plan") { $0.unskip(s, at: $1) }
    }

    /// Vuelve al día y al estado que puso el coach.
    func restore(_ s: ScheduledSession) {
        apply("«\(s.session.title)» vuelve al \(Format.dayName(s.plannedDate))") { c, _ in
            c.restore(s.id)
        }
    }

    /// Hacer hoy otra sesión. Si es de un día que aún no ha llegado, la de hoy ocupa su sitio;
    /// si se quedó atrás, se suma a hoy.
    func doToday(_ s: ScheduledSession) {
        guard s.date != today else { return select(s.id) }
        let current = todayScheduled.first {
            !$0.skipped && !$0.isRest && canMove($0) && $0.id == selected?.id
        }
        if s.date > today, let current {
            let later = "«\(current.session.title)» pasa al \(Format.dayName(s.date))"
            apply("Hoy toca «\(s.session.title)»; \(later)") { $0.swap(s, current, at: $1) }
        } else {
            apply("Hoy toca «\(s.session.title)»") { $0.move(s, to: today, at: $1) }
        }
        shownDay = nil
        select(s.id)
    }

    func undoLast() {
        guard let step = undo else { return }
        save(step.previous ?? WeekChanges(week: step.week), week: step.week)
        undo = nil
    }

    private func apply(_ message: String, _ change: (inout WeekChanges, String) -> Void) {
        if touched { saveNow() }
        let before = data.changes[week]
        var after = before ?? WeekChanges(week: week)
        change(&after, Format.timestamp())
        guard after != before else { return }
        save(after, week: week)
        undo = UndoStep(message: message, week: week, previous: before)
    }

    private func save(_ c: WeekChanges, week: String) {
        do {
            try write(c, to: DataWriter.changesPath(c))
            data.changes[week] = c
            changeTick += 1
            refreshToday()
        } catch {
            syncMessage = "No se pudo guardar el cambio (\(error.localizedDescription))."
        }
    }
}
