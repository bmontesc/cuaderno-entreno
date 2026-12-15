import Foundation

/// Lee y escribe archivos dentro de una carpeta. Con `coordinated` usa NSFileCoordinator
/// (iCloud Drive), resuelve conflictos de versiones y pide descargar lo que aún no está en el iPhone.
struct FolderStore: Sendable {
    let root: URL
    var coordinated = false

    func url(_ path: String) -> URL { root.appendingPathComponent(path) }

    func read(_ path: String) -> Data? {
        let target = url(path)
        guard coordinated else { return try? Data(contentsOf: target) }
        if !FileManager.default.fileExists(atPath: target.path) {
            requestDownload(of: target)
            return nil
        }
        var data: Data?
        var error: NSError?
        NSFileCoordinator().coordinate(readingItemAt: target, options: [], error: &error) { url in
            resolveConflicts(at: url)
            data = try? Data(contentsOf: url)
        }
        return data
    }

    func write(_ path: String, _ data: Data) throws {
        let target = url(path)
        try FileManager.default.createDirectory(at: target.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        guard coordinated else { return try data.write(to: target, options: .atomic) }
        var failure: Error?
        var error: NSError?
        NSFileCoordinator().coordinate(writingItemAt: target, options: .forReplacing, error: &error) { url in
            do { try data.write(to: url, options: .atomic) } catch { failure = error }
        }
        if let e = error ?? failure { throw e }
    }

    func delete(_ path: String) throws {
        let target = url(path)
        guard FileManager.default.fileExists(atPath: target.path) else { return }
        guard coordinated else { return try FileManager.default.removeItem(at: target) }
        var failure: Error?
        var error: NSError?
        NSFileCoordinator().coordinate(writingItemAt: target, options: .forDeleting, error: &error) { url in
            do { try FileManager.default.removeItem(at: url) } catch { failure = error }
        }
        if let e = error ?? failure { throw e }
    }

    /// Nombres de archivo de una carpeta. Los que iCloud aún no ha bajado (".x.json.icloud") cuentan.
    func list(_ dir: String) -> [String] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: url(dir).path)) ?? []
        return names.compactMap { name in
            if name.hasPrefix("."), name.hasSuffix(".icloud") {
                let real = String(name.dropFirst().dropLast(".icloud".count))
                requestDownload(of: url(dir).appendingPathComponent(real))
                return real
            }
            return name.hasPrefix(".") ? nil : name
        }
        .sorted()
    }

    func modified(_ path: String) -> Date? {
        (try? FileManager.default.attributesOfItem(atPath: url(path).path))?[.modificationDate] as? Date
    }

    func exists(_ path: String) -> Bool { FileManager.default.fileExists(atPath: url(path).path) }

    private func requestDownload(of url: URL) {
        try? FileManager.default.startDownloadingUbiquitousItem(at: url)
    }

    /// iCloud puede dejar versiones en conflicto: gana la actual (la última que se sincronizó).
    private func resolveConflicts(at url: URL) {
        guard let versions = NSFileVersion.unresolvedConflictVersionsOfItem(at: url), !versions.isEmpty else { return }
        for v in versions { v.isResolved = true }
        try? NSFileVersion.removeOtherVersionsOfItem(at: url)
    }
}

/// Recuerda la carpeta elegida con el selector de documentos (marcador con permiso de seguridad).
enum FolderAccess {
    private static let key = "carpetaDatos"

    static func remember(_ url: URL) throws {
        let ok = url.startAccessingSecurityScopedResource()
        defer { if ok { url.stopAccessingSecurityScopedResource() } }
        let data = try url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
        UserDefaults.standard.set(data, forKey: key)
    }

    static func forget() { UserDefaults.standard.removeObject(forKey: key) }

    /// La carpeta guardada, ya con permiso de acceso. Si el marcador caducó, se renueva.
    static func restore() -> URL? {
        if let path = ProcessInfo.processInfo.environment["CUADERNO_CARPETA"] {
            return URL(fileURLWithPath: path, isDirectory: true)
        }
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: data, options: [], relativeTo: nil,
                                 bookmarkDataIsStale: &stale)
        else { return nil }
        _ = url.startAccessingSecurityScopedResource()
        if stale { try? remember(url) }
        return url
    }

    static var hasFolder: Bool {
        ProcessInfo.processInfo.environment["CUADERNO_CARPETA"] != nil || UserDefaults.standard.data(forKey: key) != nil
    }
}
