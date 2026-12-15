import Foundation
import Testing
@testable import Cuaderno

/// Los textos esperados salen de ejecutar las funciones de index.html con Node.
struct NotebookTests {
    let plan = Fixtures.plan

    private func webNotebook() throws -> Notebook {
        var nb = Notebook()
        #expect(try nb.importCode(Fixtures.webExport) == 2)
        return nb
    }

    /// Día B con casi todo vacío: lo que no se rellena se guarda con lo que estaba en gris.
    private func dayB(_ nb: Notebook) -> Session {
        var s = Session(date: "2026-12-15", day: "B")
        s.set("B-dl", 0, .load, "60")
        s.set("B-dl", 0, .count, "8")
        s.setDone("B-dl", 0, true)
        s.set("B-pull", 0, .count, "3")
        s.feel = 3
        s.notes = "Rodilla bien"
        nb.fillSuggestions(&s, plan: plan)
        return s
    }

    @Test func fillSuggestionsUsesRecThenLastTimeThenHint() throws {
        let s = dayB(try webNotebook())
        let expected = """
        {"B-dl":[{"load":"60","count":"8","done":true},{"load":"57,5","count":"8","done":false},\
        {"load":"57,5","count":"8","done":false}],"B-pull":[{"load":"35","count":"3","done":false},\
        {"load":"35","count":"4","done":false},{"load":"35","count":"4","done":false},\
        {"load":"35","count":"4","done":false}],"B-bench":[{"load":"12,5","count":"8","done":false},\
        {"load":"12,5","count":"8","done":false},{"load":"12,5","count":"8","done":false}],\
        "B-lat":[{"load":"60","count":"10","done":false},{"load":"60","count":"10","done":false},\
        {"load":"60","count":"10","done":false}],"B-hip":[{"load":"50","count":"10","done":false},\
        {"load":"50","count":"10","done":false},{"load":"50","count":"10","done":false}],\
        "B-ring":[{"load":"","count":"10","done":false},{"load":"","count":"10","done":false},\
        {"load":"","count":"10","done":false}]}
        """
        #expect(s.json["log"]?.stringify() == expected)
    }

    @Test func suggestionFallsBackToLastTimeThenPlanHint() throws {
        var item = Fixtures.item("B-pull")
        item.rec = nil
        let nb = try webNotebook()
        #expect(nb.suggestion(item, 2, .count, excluding: "2026-12-15-B") == "2")
        #expect(nb.suggestion(item, 3, .count, excluding: "2026-12-15-B") == "3")
        #expect(nb.suggestion(item, 3, .load, excluding: "2026-12-15-B") == "35")
        #expect(nb.suggestion(item, 0, .count, excluding: "2026-12-11-B") == "3")
        #expect(nb.lastTime(item, excluding: nil)?.text == "35×3 · 35×3 · 35×2")
    }

    @Test func summaryMatchesWeb() throws {
        let s = dayB(try webNotebook())
        #expect(Notebook.summary(s, plan: plan) == """
        Peso muerto + tren sup. · mar, 15 dic
        Peso muerto: 60×8 · 57,5×8 · 57,5×8
        Dominada goma: 35×3 · 35×4 · 35×4 · 35×4
        Press banca: 12,5×8 · 12,5×8 · 12,5×8
        Jalón: 60×10 · 60×10 · 60×10
        Hip thrust: 50×10 · 50×10 · 50×10
        Remo anillas: 10 · 10 · 10
        Sensación: Bien
        Notas: Rodilla bien
        """)
    }

    @Test func weekSummaryMatchesWeb() throws {
        let nb = try webNotebook()
        #expect(nb.weekSummary(plan: plan, today: "2026-12-15") == """
        Carrera · dom, 13 dic
        Carrera: 10,5 km en 1:12:30 · 6:54/km
        Sensación: Fácil

        Peso muerto + tren sup. · vie, 11 dic
        Dominada goma: 35×3 · 35×3 · 35×2
        Peso muerto: 55×8 · 57,5×8 · 57,5×7
        Remo anillas: 9
        Press banca: 12,5×8
        Sensación: Duro
        Notas: Última serie de peso muerto "dura"
        mañana correr
        """)
        #expect(nb.weekSummary(plan: plan, today: "2027-01-15") == "Esta semana no he apuntado nada.")
    }

    @Test func runFormatMatchesWeb() {
        let run = Fixtures.item("R-run")
        let cases = [
            ("5,2", "31:30", "5,2 km en 31:30 · 6:03/km"), ("8", "62", "8 km en 62 min · 7:45/km"),
            ("10", "1:02:30", "10 km en 1:02:30 · 6:15/km"), ("", "", "? km en ? min"),
            ("x", "30", "x km en 30 min"), ("5", "30'15", "5 km en 30'15 min · 6:03/km"),
            ("6.999", "49", "6.999 km en 49 min · 7:00/km"), ("5.", "25", "5. km en 25 min · 5:00/km"),
        ]
        for (load, count, text) in cases {
            #expect(Format.entry(run, Entry(load: load, count: count)) == text)
        }
    }

    @Test func importExportRoundTripKeepsWebFormat() throws {
        let nb = try webNotebook()
        #expect(nb.json.stringify() == Fixtures.webExport.trimmingCharacters(in: .whitespacesAndNewlines))
        var again = Notebook()
        #expect(try again.importCode(nb.json.stringify()) == 2)
        #expect(again == nb)
    }

    @Test func importSkipsInvalidSessionsAndRejectsBadCode() throws {
        var nb = Notebook()
        let code = #"{"x":{"date":"15/12/2026","day":"B","log":{}},"2026-12-01-A":{"date":"2026-12-01","day":"A","log":{}}}"#
        #expect(try nb.importCode(code) == 1)
        #expect(throws: (any Error).self) { try nb.importCode("{\"a\": ") }
    }

    @Test func sessionsSortNewestFirst() throws {
        let nb = try webNotebook()
        #expect(nb.sessions.map(\.id) == ["2026-12-13-R", "2026-12-11-B"])
    }

    @Test func spanishDates() {
        #expect(Format.date("2026-12-15") == "mar, 15 dic")
        #expect(Format.date("2026-09-03") == "jue, 3 sept")
        #expect(Format.date("2026-06-06") == "sáb, 6 jun")
        #expect(Format.daysAgo("2026-12-08", today: "2026-12-15") == 7)
    }
}
