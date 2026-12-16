import Foundation

/// Lo que se copia a una carpeta nueva: COACH.md, schemas/, rules.json y un catálogo de ejercicios.
/// Vive en ios/Template (y los datos de ejemplo de una usuaria ficticia en ios/Examples).
enum Seed {
    static var templateRoot: URL? { Bundle.main.url(forResource: "Template", withExtension: nil) }
    static var examplesRoot: URL? { Bundle.main.url(forResource: "Examples", withExtension: nil) }

    static var defaultRules: Rules {
        guard let url = templateRoot?.appendingPathComponent("rules.json"), let data = try? Data(contentsOf: url),
              let rules = try? JSONDecoder().decode(Rules.self, from: data)
        else { return Rules() }
        return rules
    }

    /// Copia los archivos de base que falten. Nunca pisa lo que ya hay.
    static func prepare(_ repo: Repository, folder: FolderStore?) throws {
        guard let root = templateRoot else { return }
        for path in files(under: root) where !(folder?.exists(path) ?? repo.mirror.exists(path)) {
            try repo.write(path, Data(contentsOf: root.appendingPathComponent(path)))
        }
    }

    /// Añade los esquemas nuevos de esta versión de la app a una carpeta que ya existía. No pisa
    /// ninguno.
    static func addMissingSchemas(_ repo: Repository) {
        guard let root = templateRoot, let folder = repo.folder else { return }
        for path in files(under: root) where path.hasPrefix("schemas/") && !folder.exists(path) {
            guard let data = try? Data(contentsOf: root.appendingPathComponent(path)) else { continue }
            try? repo.write(path, data)
        }
    }

    /// Copia los datos de ejemplo a una carpeta local (para probar la app sin datos propios).
    static func exampleFolder() throws -> URL {
        let dest = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Ejemplo", isDirectory: true)
        try? FileManager.default.removeItem(at: dest)
        guard let src = examplesRoot else { throw CocoaError(.fileNoSuchFile) }
        try FileManager.default.copyItem(at: src, to: dest)
        return dest
    }

    /// Rutas relativas de todos los archivos de una carpeta.
    static func files(under root: URL) -> [String] {
        let base = root.standardizedFileURL.path
        let e = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.isRegularFileKey])
        return (e?.allObjects as? [URL] ?? []).compactMap { url in
            guard (try? url.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true else { return nil }
            return String(url.standardizedFileURL.path.dropFirst(base.count + 1))
        }
    }
}
