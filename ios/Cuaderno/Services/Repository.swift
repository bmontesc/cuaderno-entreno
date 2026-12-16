import Foundation

/// La carpeta de datos (iCloud Drive o donde elija la usuaria) más una copia local para usar la app
/// sin
/// conexión. La app siempre lee de la copia; `sync()` la pone al día con la carpeta.
///
/// Conflictos: lo que se escribe sin conexión queda pendiente y se sube en el siguiente `sync()`.
/// Si mientras tanto el coach cambió ese mismo archivo (perfil, objetivos…), gana la carpeta.
/// Los registros (log/) los escribe solo la app, así que siempre gana la copia del iPhone.
struct Repository: Sendable {
    static let rootFiles = ["profile.json", "goals.json", "rules.json", "COACH.md"]
    static let dirs = ["plan", "coach", "library", "log/sessions", "log/checkins", "log/notes",
                       "log/changes", "schemas", "coros", "coros/activities"]
    private static let pendingFile = ".pendientes.json"

    var folder: FolderStore?
    var mirror: FolderStore

    static var mirrorRoot: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Datos", isDirectory: true)
    }

    init(folder: URL?, mirrorRoot: URL = Repository.mirrorRoot) {
        self.folder = folder.map { FolderStore(root: $0, coordinated: true) }
        mirror = FolderStore(root: mirrorRoot)
    }

    func read(_ path: String) -> Data? { mirror.read(path) }
    func list(_ dir: String) -> [String] { mirror.list(dir) }

    /// Guarda en la copia local y en la carpeta. Si la carpeta no está disponible, queda pendiente.
    func write(_ path: String, _ data: Data) throws {
        try mirror.write(path, data)
        guard let folder else { return }
        do {
            try folder.write(path, data)
            setPending(path, nil)
        } catch {
            setPending(path, Date())
        }
    }

    func delete(_ path: String) throws {
        try mirror.delete(path)
        try folder?.delete(path)
        setPending(path, nil)
    }

    /// Sube lo pendiente y baja todo lo de la carpeta. Devuelve avisos para Ajustes.
    func sync() -> [String] {
        guard let folder else { return [] }
        guard FileManager.default.fileExists(atPath: folder.root.path) else {
            return ["No encuentro la carpeta de datos. Uso la copia del iPhone."]
        }
        var warnings = flushPending(to: folder)
        let pending = Set(self.pending.keys)
        for name in Self.rootFiles where !pending.contains(name) { copy(name, from: folder) }
        for dir in Self.dirs {
            let remote = folder.list(dir)
            for name in remote where !pending.contains("\(dir)/\(name)") { copy("\(dir)/\(name)", from: folder) }
            for name in mirror.list(dir) where !remote.contains(name) && !pending.contains("\(dir)/\(name)") {
                try? mirror.delete("\(dir)/\(name)")
            }
        }
        if !warnings.isEmpty { warnings.insert("Sincronizado con avisos:", at: 0) }
        return warnings
    }

    private func copy(_ path: String, from folder: FolderStore) {
        guard let data = folder.read(path), data != mirror.read(path) else { return }
        try? mirror.write(path, data)
    }

    private func flushPending(to folder: FolderStore) -> [String] {
        var warnings: [String] = []
        for (path, edited) in pending {
            let appOwned = path.hasPrefix("log/")
            if !appOwned, let changed = folder.modified(path), changed > edited {
                warnings.append("\(path) cambió en la carpeta mientras no había conexión: me quedo con esa versión.")
                setPending(path, nil)
                continue
            }
            guard let data = mirror.read(path) else { setPending(path, nil); continue }
            if (try? folder.write(path, data)) != nil { setPending(path, nil) }
        }
        return warnings
    }

    // MARK: - Pendientes

    private var pending: [String: Date] {
        guard let data = mirror.read(Self.pendingFile),
              let raw = try? JSONDecoder().decode([String: Double].self, from: data)
        else { return [:] }
        return raw.mapValues { Date(timeIntervalSince1970: $0) }
    }

    private func setPending(_ path: String, _ date: Date?) {
        var all = pending
        all[path] = date
        let raw = all.mapValues(\.timeIntervalSince1970)
        if let data = try? JSONEncoder().encode(raw) { try? mirror.write(Self.pendingFile, data) }
    }

    /// Borra la copia local (al cambiar de carpeta).
    static func resetMirror(_ root: URL = Repository.mirrorRoot) {
        try? FileManager.default.removeItem(at: root)
    }
}
