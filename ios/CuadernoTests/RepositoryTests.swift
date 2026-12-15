import Foundation
import Testing
@testable import Cuaderno

struct RepositoryTests {
    @Test func examplesLoadWithoutWarnings() {
        let d = Fixtures.data
        #expect(d.warnings.isEmpty)
        #expect(d.profile?.name == "Marta Ejemplo")
        #expect(d.goals.count == 5)
        #expect(Set(d.plans.keys) == ["2026-W51", "2026-W52"])
        #expect(d.logbook.sessions.count == 29)
        #expect(d.activities.count == 9)
        #expect(d.sessions(on: Fixtures.today).map(\.id) == ["w51-mar-rodaje"])
        #expect(d.notes.count == 1 && d.coachTexts.count == 2)
    }

    @Test func brokenFileIsReportedWithTheField() throws {
        let repo = try Fixtures.exampleRepo()
        try repo.write("goals.json", Data(#"{"goals": [{"id": "x"}]}"#.utf8))
        let d = DataSet.load(repo)
        #expect(d.warnings.first?.hasPrefix("goals.json no se puede leer: falta «title»") == true)
    }

    @Test func offlineWritesArePushedLater() throws {
        let folder = Fixtures.tempDir().appendingPathComponent("iCloud")
        let repo = Repository(folder: folder, mirrorRoot: Fixtures.tempDir())
        // La carpeta no existe todavía: es como estar sin conexión.
        try? FileManager.default.removeItem(at: folder)
        let blocker = folder
        try Data().write(to: blocker)  // un archivo en su lugar hace fallar la escritura
        try repo.write("log/notes/a.md", Data("hola".utf8))
        #expect(repo.read("log/notes/a.md") == Data("hola".utf8))
        try FileManager.default.removeItem(at: blocker)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        _ = repo.sync()
        #expect(try Data(contentsOf: folder.appendingPathComponent("log/notes/a.md")) == Data("hola".utf8))
    }

    @Test func coachEditWinsOverStaleOfflineEdit() throws {
        let folder = Fixtures.tempDir()
        let repo = Repository(folder: folder, mirrorRoot: Fixtures.tempDir())
        let profile = folder.appendingPathComponent("profile.json")
        try FileManager.default.createDirectory(at: profile, withIntermediateDirectories: true)  // bloquea la escritura
        try repo.write("profile.json", Data("{\"name\":\"iPhone\"}".utf8))
        try FileManager.default.removeItem(at: profile)
        try Data("{\"name\":\"Coach\"}".utf8).write(to: profile)
        try FileManager.default.setAttributes([.modificationDate: Date().addingTimeInterval(60)], ofItemAtPath: profile.path)
        let warnings = repo.sync()
        #expect(warnings.contains { $0.contains("profile.json cambió en la carpeta") })
        #expect(repo.read("profile.json") == Data("{\"name\":\"Coach\"}".utf8))
    }

    @Test func removedFilesDisappearFromTheCopy() throws {
        let folder = Fixtures.tempDir()
        let repo = Repository(folder: folder, mirrorRoot: Fixtures.tempDir())
        try repo.write("coach/viejo.md", Data("x".utf8))
        try FileManager.default.removeItem(at: folder.appendingPathComponent("coach/viejo.md"))
        _ = repo.sync()
        #expect(repo.list("coach").isEmpty)
    }

    @Test func newFolderGetsCoachProtocolAndSchemas() throws {
        let folder = Fixtures.tempDir()
        let repo = Repository(folder: folder, mirrorRoot: Fixtures.tempDir())
        try Seed.prepare(repo, folder: repo.folder)
        for path in ["COACH.md", "rules.json", "library/exercises.json", "schemas/plan-week.schema.json"] {
            #expect(FileManager.default.fileExists(atPath: folder.appendingPathComponent(path).path), "\(path)")
        }
        #expect(DataSet.load(repo).rules.variantRules.count == 6)
    }
}
