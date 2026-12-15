import Foundation

/// Importa el código de la web antigua (v0, `cuaderno.sessions.v1`) y exporta una copia de todo.
enum LegacyImport {
    static let runItem = "R-run"

    /// Convierte los entrenos válidos. Lanza error si el texto no es JSON.
    static func sessions(fromCode text: String, library: ExerciseLibrary) throws -> [LogSession] {
        guard case let .object(pairs) = try JSON.parse(text) else { return [] }
        return pairs.compactMap { id, value in LegacySession(json: value).map { convert(id, $0, library) } }
    }

    static func convert(_ id: String, _ s: LegacySession, _ library: ExerciseLibrary) -> LogSession {
        let isRun = s.day == "R"
        var out = LogSession(
            id: id, date: s.date, week: Format.week(s.date), planSession: "v0-\(s.day)",
            type: isRun ? .run : .strength, variant: "normal", title: isRun ? "Carrera" : "Día \(s.day)",
            feel: s.feel, notes: s.notes, startedAt: s.startedAt, finishedAt: s.finishedAt,
            updatedAt: s.updatedAt, source: "v0")
        for (itemId, entries) in s.log {
            if itemId == runItem, let e = entries.first {
                out.distanceKm = Format.number(e.load)
                out.time = e.count.isEmpty ? nil : e.count
                continue
            }
            let ex = library.exercise(itemId)
            let hasLoad = entries.contains { !$0.load.isEmpty }
            out.exercises.append(LoggedExercise(
                id: itemId, name: ex?.short ?? ex?.name ?? itemId,
                load: ex?.load ?? (hasLoad ? "kg" : nil), count: ex?.count ?? "reps", sets: entries))
        }
        return out
    }

    /// Copia de seguridad: todo lo de la carpeta que escribe la app, en un solo JSON.
    static func backup(_ d: DataSet) throws -> String {
        struct Backup: Encodable {
            var profile: Profile?
            var goals: [Goal]
            var sessions: [LogSession]
            var checkins: [Checkin]
        }
        let b = Backup(profile: d.profile, goals: d.goals, sessions: d.logbook.sessions,
                       checkins: d.checkins.values.sorted { $0.date < $1.date })
        return String(decoding: try DataWriter.encode(b), as: UTF8.self)
    }
}
