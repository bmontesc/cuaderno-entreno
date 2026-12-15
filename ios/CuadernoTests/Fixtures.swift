import Foundation
@testable import Cuaderno

/// Los datos de ejemplo (ios/Examples, usuaria ficticia) leídos con el mismo código que la app.
enum Fixtures {
    static let today = "2026-12-15"

    static func tempDir() -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// Copia los ejemplos a una carpeta temporal y la sincroniza con otra copia local temporal.
    static func exampleRepo() throws -> Repository {
        let folder = tempDir().appendingPathComponent("Cuaderno")
        try FileManager.default.copyItem(at: Seed.examplesRoot!, to: folder)
        let repo = Repository(folder: folder, mirrorRoot: tempDir())
        _ = repo.sync()
        return repo
    }

    static var data: DataSet { DataSet.load(try! exampleRepo()) }

    static var webExport: String {
        let url = Bundle(for: Marker.self).url(forResource: "web-export", withExtension: "json")!
        return try! String(contentsOf: url, encoding: .utf8)
    }

    static func session(_ id: String, in d: DataSet = data) -> PlanSession {
        d.plans.values.flatMap { $0.days.flatMap(\.sessions) }.first { $0.id == id }!
    }

    private final class Marker {}
}
