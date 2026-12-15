import Foundation

enum Field: String, CaseIterable { case load, count }

/// Una serie apuntada: lo mismo que `{ load, count, done }` en la web.
struct Entry: Equatable, Codable {
    var load = ""
    var count = ""
    var done = false

    subscript(field: Field) -> String {
        get { field == .load ? load : count }
        set { if field == .load { load = newValue } else { count = newValue } }
    }

    /// Como `filled()` en la web: cuenta si tiene carga o repeticiones.
    var isFilled: Bool { !load.isEmpty || !count.isEmpty }
}

/// Un entreno de la web (v0), con la misma forma que `cuaderno.sessions.v1`. Solo se usa para importar.
struct LegacySession: Equatable {
    var date: String
    var day: String
    /// En el orden en que se apuntaron, como las claves de un objeto de JavaScript.
    var log: [(id: String, entries: [Entry])] = []
    var feel: Int?
    var notes = ""
    var startedAt: String?
    var finishedAt: String?
    var updatedAt: String?
    /// Claves que no conocemos: se conservan tal cual al exportar.
    var extra: [(String, JSON)] = []

    static func == (a: LegacySession, b: LegacySession) -> Bool { a.json == b.json }

    init(date: String, day: String) {
        self.date = date
        self.day = day
    }

    func entries(_ itemId: String) -> [Entry]? { log.first { $0.id == itemId }?.entries }

    mutating func set(_ itemId: String, _ i: Int, _ field: Field, _ value: String) {
        updateEntry(itemId, i) { $0[field] = value }
    }

    mutating func setDone(_ itemId: String, _ i: Int, _ done: Bool) {
        updateEntry(itemId, i) { $0.done = done }
    }

    private mutating func updateEntry(_ itemId: String, _ i: Int, _ change: (inout Entry) -> Void) {
        var at = log.firstIndex { $0.id == itemId }
        if at == nil {
            log.append((itemId, []))
            at = log.count - 1
        }
        while log[at!].entries.count <= i { log[at!].entries.append(Entry()) }
        change(&log[at!].entries[i])
    }
}

// MARK: - JSON

extension LegacySession {
    private static let known: Set = [
        "date", "day", "log", "feel", "notes", "startedAt", "finishedAt", "updatedAt",
    ]

    /// Solo acepta lo que acepta Importar en la web: fecha AAAA-MM-DD, día y log.
    init?(json: JSON) {
        guard case let .object(pairs) = json,
              let date = json["date"]?.string,
              date.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil,
              let day = json["day"], day.truthy, let dayText = day.text,
              let log = json["log"], log.truthy
        else { return nil }
        self.init(date: date, day: dayText)
        if case let .object(items) = log {
            self.log = items.map { id, value in
                guard case let .array(raw) = value else { return (id, []) }
                return (id, raw.map(Entry.init(json:)))
            }
        }
        if case let .number(n) = json["feel"] { feel = Int(n) }
        notes = json["notes"]?.text ?? ""
        startedAt = json["startedAt"]?.string
        finishedAt = json["finishedAt"]?.string
        updatedAt = json["updatedAt"]?.string
        extra = pairs.filter { !LegacySession.known.contains($0.0) }
    }

    var json: JSON {
        var pairs: [(String, JSON)] = [
            ("date", .string(date)),
            ("day", .string(day)),
            ("log", .object(log.map { ($0.id, .array($0.entries.map(\.json))) })),
            ("feel", feel.map { .number(Double($0)) } ?? .null),
            ("notes", .string(notes)),
            ("startedAt", startedAt.map(JSON.string) ?? .null),
            ("finishedAt", finishedAt.map(JSON.string) ?? .null),
        ]
        if let updatedAt { pairs.append(("updatedAt", .string(updatedAt))) }
        return .object(pairs + extra)
    }
}

extension Entry {
    init(json: JSON) {
        load = json["load"]?.text ?? ""
        count = json["count"]?.text ?? ""
        done = json["done"]?.truthy ?? false
    }

    var json: JSON { .object([("load", .string(load)), ("count", .string(count)), ("done", .bool(done))]) }
}

extension Entry {
    private enum CodingKeys: String, CodingKey { case load, count, done }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        load = try c.decodeIfPresent(String.self, forKey: .load) ?? ""
        count = try c.decodeIfPresent(String.self, forKey: .count) ?? ""
        done = try c.decodeIfPresent(Bool.self, forKey: .done) ?? false
    }
}
