import Foundation
import Observation

enum Tab: String { case today, week, goals, activities, insights, notes, settings }

/// Estado de la app: la carpeta de datos, lo leído de ella y el entreno abierto.
@MainActor @Observable
final class AppModel {
    var data = DataSet()
    private(set) var repo: Repository?
    private(set) var folderName: String?
    var syncing = false
    var syncMessage = ""
    var tab: Tab = .today
    let timer = RestTimer()

    // COROS
    var corosEmail: String? = Keychain().load()?.email
    var corosSyncing = false
    var corosMessage = ""
    var corosLastSync: Date?
    var corosSession: URLSession = .shared
    var healthMessage = ""

    // Hoy
    var today = AppModel.currentDay()
    var selectedPlanSession: String?
    var variantOverride: [String: String] = [:]
    var current: LogSession?
    var resolved: ResolvedSession?
    var choice: RuleEngine.Choice?
    var touched = false
    var saveStatus = ""
    var saveTask: Task<Void, Never>?

    // Semana: el día que se mira en la tira, el último cambio (para deshacer) y la celebración
    var shownDay: String?
    var undo: UndoStep?
    var celebration: Celebration?
    /// La sesión que se va a saltar (abre la hoja para escribir el motivo).
    var skipping: ScheduledSession?
    /// Sube con cada cambio de la semana, para los hápticos.
    var changeTick = 0

    init() {
        if let url = FolderAccess.restore() { open(url) }
    }

    /// Con una carpeta ya abierta y sin sincronizar (para las pruebas).
    init(repo: Repository, today: String) {
        self.repo = repo
        self.today = today
        reload()
    }

    /// Hoy, salvo que las pruebas fijen otro día con CUADERNO_HOY.
    static func currentDay() -> String { ProcessInfo.processInfo.environment["CUADERNO_HOY"] ?? Format.today() }

    var hasFolder: Bool { repo != nil }
    var needsProfile: Bool { hasFolder && data.profile == nil }

    // MARK: - Carpeta

    /// Carpeta elegida con el selector (iCloud Drive u otra).
    func choose(folder url: URL) {
        do {
            try FolderAccess.remember(url)
        } catch {
            syncMessage = "No puedo guardar el acceso a esa carpeta (\(error.localizedDescription))."
            return
        }
        Repository.resetMirror()
        open(FolderAccess.restore() ?? url)
        prepareFolder()
    }

    /// Una carpeta dentro de la app (se ve en Archivos → En mi iPhone → Cuaderno).
    func useLocalFolder() {
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Cuaderno", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        choose(folder: url)
    }

    /// Datos de una persona ficticia para probar la app.
    func useExample() {
        do { choose(folder: try Seed.exampleFolder()) } catch {
            syncMessage = "No se pudieron copiar los datos de ejemplo."
        }
    }

    func forgetFolder() {
        FolderAccess.forget()
        Repository.resetMirror()
        repo = nil
        folderName = nil
        data = DataSet()
        current = nil
    }

    private func open(_ url: URL) {
        repo = Repository(folder: url)
        folderName = url.lastPathComponent
        reload()
        Task {
            await sync()
            if let repo { Seed.addMissingSchemas(repo) }
        }
    }

    private func prepareFolder() {
        guard let repo else { return }
        do { try Seed.prepare(repo, folder: repo.folder) } catch {
            syncMessage = "No pude preparar la carpeta (\(error.localizedDescription))."
        }
        reload()
    }

    // MARK: - Leer y guardar

    /// Pone la copia del iPhone al día con la carpeta (en segundo plano) y vuelve a leer.
    func sync() async {
        guard let repo, !syncing else { return }
        if touched { saveNow() }
        syncing = true
        let warnings = await Task.detached { repo.sync() }.value
        syncing = false
        reload()
        let time = Date().formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
        syncMessage = (["Sincronizado a las \(time)."] + warnings).joined(separator: "\n")
        await syncCoros()
        await syncHealth()
    }

    func reload() {
        guard let repo else { return }
        data = DataSet.load(repo)
        refreshToday()
    }

    func write<T: Encodable>(_ value: T, to path: String) throws {
        guard let repo else { return }
        try repo.write(path, DataWriter.encode(value))
    }

    func saveProfile(_ p: Profile) throws {
        var p = p
        p.updatedAt = Format.timestamp()
        try write(p, to: "profile.json")
        data.profile = p
    }

    func saveGoals(_ goals: [Goal]) throws {
        try write(GoalsFile(goals: goals), to: "goals.json")
        data.goals = goals
    }

    func saveCheckin(_ c: Checkin) throws {
        var c = c
        c.updatedAt = Format.timestamp()
        try write(c, to: DataWriter.checkinPath(c))
        data.checkins[c.date] = c
        refreshToday()
    }

    func addNote(_ text: String) throws {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd'T'HH-mm-ss"
        let name = f.string(from: Date()) + ".md"
        try repo?.write("log/notes/\(name)", Data(text.utf8))
        data.notes.insert(CoachNote(id: name, text: text), at: 0)
    }

    func deleteNote(_ note: CoachNote) throws {
        try repo?.delete("log/notes/\(note.id)")
        data.notes.removeAll { $0.id == note.id }
    }

    /// Importa el código de la web antigua y devuelve el mensaje para la pantalla.
    func importLegacy(_ code: String) -> String {
        guard let sessions = try? LegacyImport.sessions(fromCode: code, library: data.library) else {
            return "Ese código no es válido. Cópialo entero otra vez."
        }
        do {
            for s in sessions { try write(s, to: DataWriter.sessionPath(s)) }
        } catch {
            return "No se pudo guardar: \(error.localizedDescription)"
        }
        reload()
        return "Importados \(sessions.count) entrenos."
    }

    func backupText() -> String { (try? LegacyImport.backup(data)) ?? "{}" }
}
