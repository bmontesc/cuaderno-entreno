import Testing
@testable import Cuaderno

struct LogbookTests {
    let d = Fixtures.data

    private func dayB() -> (LogSession, ResolvedSession) {
        let r = SessionBuilder.resolve(Fixtures.session("w51-jue-b", in: d), variant: "normal",
                                       library: d.library, templates: d.templates)
        var s = LogSession(id: "2026-12-17-w51-jue-b", date: "2026-12-17", type: .strength, variant: "normal",
                           title: r.title)
        let dl = r.blocks[1].items[0]
        s.set(dl.exercise.id, 0, .load, "67,5", info: dl.exercise)
        s.set(dl.exercise.id, 0, .count, "6", info: dl.exercise)
        s.setDone(dl.exercise.id, 0, true, info: dl.exercise)
        s.feel = 4
        s.notes = "Bien"
        d.logbook.fillSuggestions(&s, r)
        return (s, r)
    }

    @Test func emptyFieldsAreSavedWithThePrescription() {
        let (s, _) = dayB()
        #expect(s.exercises.map(\.id) == ["peso-muerto", "negativas", "press-banca", "jalon", "hip-thrust", "plancha"])
        #expect(s.exercise("peso-muerto")?.sets.map(\.load) == ["67,5", "65", "65"])
        #expect(s.exercise("peso-muerto")?.sets.map(\.done) == [true, false, false])
        #expect(s.exercise("negativas")?.sets.map(\.count) == ["6", "6", "6"])
        #expect(s.exercise("negativas")?.sets.map(\.load) == ["", "", ""])
    }

    @Test func withoutPrescriptionUsesLastTime() {
        var item = SessionBuilder.resolve(Fixtures.session("w51-jue-b", in: d), variant: "normal",
                                          library: d.library, templates: d.templates).blocks[1].items[0]
        item.load = nil
        item.reps = nil
        #expect(d.logbook.suggestion(item, 0, .load, excluding: nil) == "72,5")
        #expect(d.logbook.suggestion(item, 0, .count, excluding: nil) == "6")
    }

    @Test func summaryText() {
        let (s, _) = dayB()
        let k = Checkin(date: "2026-12-17", energy: 4, sleep: 3, pain: [.init(zone: "rodilla", level: 2)], motivation: 4)
        #expect(Logbook.summary(s, checkin: k) == """
        Fuerza B · jue, 17 dic
        Peso muerto: 67,5×6 · 65×6 · 65×6
        Negativas: 6 · 6 · 6
        Press banca: 12×10 · 12×10 · 12×10
        Jalón: 45×10 · 45×10 · 45×10
        Hip thrust: 60×10 · 60×10 · 60×10
        Plancha: 40 · 40 · 40
        Check-in: energía 4/5 · sueño 3/5 · motivación 4/5 · dolor rodilla 2/10
        Sensación: Duro
        Notas: Bien
        """)
    }

    @Test func runSummaryWithVariant() {
        var s = LogSession(id: "x", date: "2026-12-20", type: .run, variant: "suave",
                           variantWhy: "Energía baja (2/5): versión suave.", title: "Tirada larga")
        s.distanceKm = 9
        s.time = "58:30"
        #expect(Logbook.summary(s, checkin: nil) == """
        Tirada larga · dom, 20 dic (versión suave)
        Carrera: 9 km en 58:30 · 6:30/km
        Por qué: Energía baja (2/5): versión suave.
        """)
    }

    @Test func runTargetFillsEmptyKmAndTime() {
        let r = SessionBuilder.resolve(Fixtures.session("w51-dom-tirada", in: d), variant: "normal",
                                       library: d.library, templates: d.templates)
        var s = LogSession(id: "y", date: "2026-12-20", type: .run, title: r.title)
        d.logbook.fillSuggestions(&s, r)
        #expect(s.distanceKm == 9)
        #expect(s.time == "1:00:00")
    }
}
