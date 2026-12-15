import Foundation

/// Los entrenos se guardan en un archivo JSON dentro de la app, en el propio móvil.
struct Storage {
    static var directory: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    var fileURL: URL = Storage.directory.appendingPathComponent("sessions.json")

    func load() -> Notebook {
        guard let text = try? String(contentsOf: fileURL, encoding: .utf8),
              let json = try? JSON.parse(text)
        else { return Notebook() }
        return Notebook(json: json)
    }

    func save(_ notebook: Notebook) throws {
        try notebook.json.stringify().write(to: fileURL, atomically: true, encoding: .utf8)
    }
}
