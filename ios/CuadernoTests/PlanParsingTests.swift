import Foundation
import Testing
@testable import Cuaderno

struct PlanParsingTests {
    @Test func extractsPlanFromWebPage() throws {
        let html = """
        <script>
        const $ = (s) => s;
        const PLAN = {"updated": "2026-12-15", "coachNote": "Con {llaves} y \\"comillas\\"", "days": [{"id": "A", \
        "name": "Pierna", "blocks": [{"label": "", "rest": 60, "items": [{"id": "A-x", "name": "X", "sets": 3, \
        "load": null, "count": "reps", "rec": {"count": "3"}}]}]}]};
        const KEY = 'cuaderno.sessions.v1';
        </script>
        """
        let json = try PlanLoader.extractPlanJSON(fromHTML: html)
        #expect(json.hasPrefix("{\"updated\""))
        #expect(json.hasSuffix("}]}]}]}"))
        let plan = try PlanLoader.decode(json)
        #expect(plan.coachNote == "Con {llaves} y \"comillas\"")
        #expect(plan.days[0].blocks[0].items[0].load == nil)
        #expect(plan.days[0].blocks[0].items[0].rec?.count == "3")
    }

    @Test func pageWithoutPlanFails() {
        #expect(throws: PlanLoader.Failure.self) { try PlanLoader.extractPlanJSON(fromHTML: "<html></html>") }
    }

    @Test func bundledPlanMatchesWeb() {
        let plan = Fixtures.plan
        #expect(plan.days.map(\.id) == ["A", "B", "C", "R"])
        let b = plan.day("B")!
        #expect(b.blocks.count == 4)
        #expect(b.blocks[2].items.map(\.id) == ["B-bench", "B-lat"])
        #expect(b.blocks[2].label == "Superserie · 3 vueltas · descansa 1 min al acabar el par")
        #expect(b.blocks[2].rest == 60)
        #expect(Fixtures.item("B-pull").loadHint == "35")
        #expect(Fixtures.item("B-ring").fields == [.count])
        #expect(Fixtures.item("R-run").isRun)
        #expect(plan.day("C")?.optional == true)
        #expect(plan.stretches?.first?.sides == 2)
        #expect(plan.week?.count == 5)
        #expect(plan.sections?.map(\.title).first == "Reglas")
    }

    /// Lo que está publicado en la web debe poder leerse (se comprueba con el index.html del repo).
    @Test func repoIndexHtmlParses() throws {
        let index = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("index.html")
        guard let html = try? String(contentsOf: index, encoding: .utf8) else { return }
        let plan = try PlanLoader.decode(PlanLoader.extractPlanJSON(fromHTML: html))
        #expect(plan == Fixtures.plan, "Ejecuta ios/scripts/update-bundled-plan.sh")
    }
}
