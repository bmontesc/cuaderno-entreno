import Foundation

/// Todo lo que hay en la carpeta, ya leído. Lo que no se entiende se apunta en `warnings`.
struct DataSet: Equatable {
    var profile: Profile?
    var goals: [Goal] = []
    var rules = Rules()
    var library = ExerciseLibrary()
    var templates = TemplateLibrary()
    /// Por semana ISO ("2026-W51").
    var plans: [String: WeekPlan] = [:]
    /// Textos del coach (coach/*.md), del más nuevo al más viejo por nombre.
    var coachTexts: [CoachNote] = []
    var logbook = Logbook()
    /// Por fecha.
    var checkins: [String: Checkin] = [:]
    var notes: [CoachNote] = []
    /// coros/activities.json, de la más nueva a la más vieja.
    var activities: [Activity] = []
    var warnings: [String] = []

    static func load(_ repo: Repository) -> DataSet {
        var d = DataSet()
        d.profile = d.decode(Profile.self, "profile.json", repo)
        d.goals = d.decode(GoalsFile.self, "goals.json", repo)?.goals ?? []
        d.rules = d.decode(Rules.self, "rules.json", repo) ?? Seed.defaultRules
        d.library = d.decode(ExerciseLibrary.self, "library/exercises.json", repo) ?? ExerciseLibrary()
        d.templates = d.decode(TemplateLibrary.self, "library/templates.json", repo) ?? TemplateLibrary()
        for name in repo.list("plan") where name.hasSuffix(".json") {
            if let p = d.decode(WeekPlan.self, "plan/\(name)", repo) { d.plans[p.week] = p }
        }
        d.logbook = Logbook(repo.list("log/sessions").filter { $0.hasSuffix(".json") }
            .compactMap { d.decode(LogSession.self, "log/sessions/\($0)", repo) })
        for name in repo.list("log/checkins") where name.hasSuffix(".json") {
            if let c = d.decode(Checkin.self, "log/checkins/\(name)", repo) { d.checkins[c.date] = c }
        }
        d.coachTexts = texts("coach", repo)
        d.notes = texts("log/notes", repo)
        d.activities = (d.decode(ActivityFile.self, "coros/activities.json", repo)?.activities ?? [])
            .sorted { $0.start > $1.start }
        return d
    }

    private mutating func decode<T: Decodable>(_ type: T.Type, _ path: String, _ repo: Repository) -> T? {
        guard let data = repo.read(path) else { return nil }
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            warnings.append("\(path) no se puede leer: \(Self.describe(error))")
            return nil
        }
    }

    private static func texts(_ dir: String, _ repo: Repository) -> [CoachNote] {
        repo.list(dir).filter { $0.hasSuffix(".md") }.sorted(by: >).compactMap { name in
            repo.read("\(dir)/\(name)").map { CoachNote(id: name, text: String(decoding: $0, as: UTF8.self)) }
        }
    }

    /// Error de JSON en palabras, con la clave que falla, para que el coach lo pueda arreglar.
    static func describe(_ error: Error) -> String {
        guard let e = error as? DecodingError else { return error.localizedDescription }
        let path = { (c: DecodingError.Context) in c.codingPath.map(\.stringValue).joined(separator: ".") }
        switch e {
        case let .keyNotFound(key, c): return "falta «\(key.stringValue)» en \(path(c))"
        case let .typeMismatch(_, c), let .valueNotFound(_, c): return "valor no válido en \(path(c))"
        case let .dataCorrupted(c): return "JSON roto (\(c.debugDescription))"
        @unknown default: return error.localizedDescription
        }
    }

    // MARK: - Consultas

    func plan(forDate date: String) -> WeekPlan? { plans[Format.week(date)] }
    func sessions(on date: String) -> [PlanSession] { plan(forDate: date)?.day(date)?.sessions ?? [] }
}

/// Cómo se escriben los JSON: legibles y con las claves ordenadas, para que el coach vea los cambios.
enum DataWriter {
    static func encode<T: Encodable>(_ value: T) throws -> Data {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try e.encode(value)
    }

    static func sessionPath(_ s: LogSession) -> String { "log/sessions/\(s.id).json" }
    static func checkinPath(_ c: Checkin) -> String { "log/checkins/\(c.date).json" }
}
