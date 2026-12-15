import Foundation
import Observation

enum Tab: String { case train, hist, stretch, plan }

/// Estado de la app: el plan, los entrenos guardados y el entreno abierto.
@MainActor @Observable
final class AppModel {
    var plan: Plan?
    var planMessage = "Cargando tu rutina…"
    var notebook = Notebook()
    var date = Format.today() { didSet { if date != oldValue { reopen() } } }
    private(set) var dayId: String?
    private(set) var session = Session(date: Format.today(), day: "")
    private(set) var saveStatus = ""
    var tab: Tab = Tab(rawValue: UserDefaults.standard.string(forKey: "tab") ?? "") ?? .train {
        didSet { UserDefaults.standard.set(tab.rawValue, forKey: "tab") }
    }
    let timer = RestTimer()

    private(set) var touched = false
    let storage: Storage
    private let loader: PlanLoader

    init(storage: Storage = Storage(), loader: PlanLoader = PlanLoader()) {
        self.storage = storage
        self.loader = loader
        notebook = storage.load()
        plan = loader.local()
    }

    /// Descarga la rutina de la web; si no hay internet, se queda con la copia local.
    func refreshPlan() async {
        do {
            plan = try await loader.fetch()
        } catch {
            if plan == nil { planMessage = "No se pudo cargar la rutina. Abre la app con internet." }
        }
    }

    var currentId: String? { dayId.map { Notebook.id(date: date, day: $0) } }
    var day: Day? { plan?.day(dayId) }

    // MARK: - Entrenar

    func selectDay(_ id: String) {
        if touched { save() }
        dayId = id
        loadSession()
    }

    private func reopen() {
        if touched { save() }
        if dayId != nil { loadSession() }
    }

    func loadSession() {
        guard let dayId, let id = currentId else { return }
        session = notebook.session(id) ?? Session(date: date, day: dayId)
        touched = false
        saveStatus = sessionState
    }

    var sessionState: String {
        session.finishedAt != nil ? "Terminado y guardado" : session.startedAt != nil ? "Guardado" : "Sin empezar"
    }

    func value(_ item: Item, _ i: Int, _ field: Field) -> String {
        let entries = session.entries(item.id) ?? []
        return i < entries.count ? entries[i][field] : ""
    }

    func isDone(_ item: Item, _ i: Int) -> Bool {
        let entries = session.entries(item.id) ?? []
        return i < entries.count && entries[i].done
    }

    func suggestion(_ item: Item, _ i: Int, _ field: Field) -> String {
        notebook.suggestion(item, i, field, excluding: currentId)
    }

    func lastTime(_ item: Item) -> Notebook.LastTime? { notebook.lastTime(item, excluding: currentId) }

    func setValue(_ item: Item, _ i: Int, _ field: Field, _ v: String) {
        session.set(item.id, i, field, v)
        changed()
    }

    /// Marca la serie como hecha. Lo vacío se rellena con lo que estaba en gris y,
    /// si es el último ejercicio del bloque, arranca el descanso.
    func toggleDone(_ item: Item, _ i: Int, block: Block) {
        let on = !isDone(item, i)
        if on {
            for f in item.fields where value(item, i, f).isEmpty {
                let hint = suggestion(item, i, f)
                if !hint.isEmpty { session.set(item.id, i, f, hint) }
            }
        }
        session.setDone(item.id, i, on)
        changed()
        if on, block.items.last?.id == item.id { timer.start("Descanso", seconds: block.rest ?? 0) }
    }

    func setFeel(_ feel: Int) {
        session.feel = session.feel == feel ? nil : feel
        changed()
    }

    func setNotes(_ notes: String) {
        session.notes = notes
        changed()
    }

    /// Guarda con lo que estaba en gris y marca el entreno como terminado.
    func finish() {
        fillSuggestions()
        session.finishedAt = Format.timestamp()
        save()
    }

    /// El resumen para Ester, después de guardar lo que estaba en gris.
    func summaryToSend() -> String {
        fillSuggestions()
        save()
        return plan.map { Notebook.summary(session, plan: $0) } ?? ""
    }

    private func fillSuggestions() {
        guard let plan else { return }
        notebook.fillSuggestions(&session, plan: plan)
    }

    private func changed() {
        touched = true
        save()
    }

    func save() {
        guard let id = currentId else { return }
        let now = Format.timestamp()
        if session.startedAt == nil { session.startedAt = now }
        session.updatedAt = now
        notebook.put(id, session)
        do {
            try storage.save(notebook)
            saveStatus = "Guardado " + Date().formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
        } catch {
            saveStatus = "No se pudo guardar en el móvil. Toca Terminar para reintentar"
        }
    }
}
