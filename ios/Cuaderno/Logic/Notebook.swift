import Foundation

/// Todos los entrenos guardados, con la lógica de index.html que no depende de la pantalla.
struct Notebook: Equatable {
    /// En el orden en que se guardaron (como las claves en localStorage).
    private(set) var stored: [(id: String, session: Session)] = []

    static func == (a: Notebook, b: Notebook) -> Bool { a.json == b.json }

    static func id(date: String, day: String) -> String { "\(date)-\(day)" }

    /// Del más reciente al más antiguo, como `S.sessions` en la web.
    var sessions: [(id: String, session: Session)] {
        stored.sorted { a, b in
            a.session.date != b.session.date ? a.session.date > b.session.date : a.id > b.id
        }
    }

    func session(_ id: String) -> Session? { stored.first { $0.id == id }?.session }

    mutating func put(_ id: String, _ session: Session) {
        if let at = stored.firstIndex(where: { $0.id == id }) {
            stored[at].session = session
        } else {
            stored.append((id, session))
        }
    }

    mutating func delete(_ id: String) { stored.removeAll { $0.id == id } }

    // MARK: - Última vez y propuestas

    struct LastTime: Equatable {
        var date: String
        var entries: [Entry]
        var text: String
    }

    /// El entreno más reciente (que no sea el abierto) donde se apuntó este ejercicio.
    func lastTime(_ item: Item, excluding currentId: String?) -> LastTime? {
        for (id, s) in sessions where id != currentId {
            guard let entries = s.entries(item.id), entries.contains(where: \.isFilled) else { continue }
            return LastTime(date: s.date, entries: entries, text: Format.entries(item, entries))
        }
        return nil
    }

    /// Lo que sale en gris: la propuesta de Ester; si no hay, lo de la última vez; si no, la pista del plan.
    func suggestion(_ item: Item, _ i: Int, _ field: Field, excluding currentId: String?) -> String {
        if let rec = item.rec?[field] { return rec }
        let entries = lastTime(item, excluding: currentId)?.entries ?? []
        let prev = i < entries.count ? entries[i][field] : ""
        if !prev.isEmpty { return prev }
        return (field == .load ? item.loadHint : item.reps) ?? ""
    }

    /// Lo que no se rellena se guarda con lo que estaba en gris. Como fillSuggestions() en la web.
    func fillSuggestions(_ session: inout Session, plan: Plan) {
        guard let day = plan.day(session.day) else { return }
        let currentId = Notebook.id(date: session.date, day: session.day)
        for block in day.blocks {
            for item in block.items {
                for i in 0..<max(item.sets, 0) {
                    for f in item.fields {
                        let entries = session.entries(item.id) ?? []
                        if i < entries.count, !entries[i][f].isEmpty { continue }
                        let v = suggestion(item, i, f, excluding: currentId)
                        if !v.isEmpty { session.set(item.id, i, f, v) }
                    }
                }
            }
        }
    }

    // MARK: - Enviar a Ester

    /// El texto que se manda a Ester. Como summary() en la web.
    static func summary(_ s: Session, plan: Plan) -> String {
        let byId = plan.itemsById
        let lines = s.log.filter { $0.entries.contains(where: \.isFilled) }.map { id, entries in
            "\(byId[id]?.short ?? id): \(Format.entries(byId[id], entries))"
        }
        let head = "\(plan.day(s.day)?.name ?? s.day) · \(Format.date(s.date))"
        let feel = s.feel.flatMap { Format.feel.indices.contains($0 - 1) ? "Sensación: \(Format.feel[$0 - 1])" : nil }
        let notes = s.notes.isEmpty ? nil : "Notas: \(s.notes)"
        return ([head] + lines + [feel, notes].compactMap { $0 }).joined(separator: "\n")
    }

    /// Los entrenos de los últimos 7 días, separados por una línea en blanco.
    func weekSummary(plan: Plan, today: String = Format.today()) -> String {
        let recent = sessions.filter { Format.daysAgo($0.session.date, today: today) <= 7 }
        if recent.isEmpty { return "Esta semana no he apuntado nada." }
        return recent.map { Notebook.summary($0.session, plan: plan) }.joined(separator: "\n\n")
    }

    // MARK: - Importar y copia de seguridad

    /// El mismo objeto que `cuaderno.sessions.v1`: `{ "2026-12-15-B": {...}, ... }`.
    var json: JSON { .object(stored.map { ($0.id, $0.session.json) }) }

    init() {}

    /// Lee el archivo guardado o una copia de seguridad entera.
    init(json: JSON) {
        _ = merge(json)
    }

    /// Añade los entrenos válidos del código pegado y devuelve cuántos. Lanza error si no es JSON.
    mutating func importCode(_ text: String) throws -> Int {
        merge(try JSON.parse(text))
    }

    private mutating func merge(_ json: JSON) -> Int {
        guard case let .object(pairs) = json else { return 0 }
        var n = 0
        for (id, value) in pairs {
            guard let s = Session(json: value) else { continue }
            put(id, s)
            n += 1
        }
        return n
    }
}
