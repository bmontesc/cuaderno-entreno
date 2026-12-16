import Foundation
import Testing
@testable import Cuaderno

/// La app moviendo sesiones de verdad: lo que escribe en log/changes, deshacer y lo que pasa al
/// hacerlas otro día.
@MainActor
struct MovesModelTests {
    let repo = try! Fixtures.exampleRepo()

    private func model(today: String = "2026-12-17") -> AppModel {
        AppModel(repo: repo, today: today)
    }

    private func savedChanges() -> WeekChanges? {
        repo.read("log/changes/2026-W51.json").flatMap {
            try? JSONDecoder().decode(WeekChanges.self, from: $0)
        }
    }

    @Test func moveIsSavedAndUndone() throws {
        let m = model()
        let b = try #require(m.schedule?.session("w51-jue-b"))
        m.move(b, to: "2026-12-18")
        #expect(savedChanges()?.sessions.map(\.id) == ["w51-jue-b"])
        #expect(m.todaySessions.isEmpty)
        #expect(m.undo?.message == "«Fuerza B» pasa al viernes")
        // El plan del coach no se toca.
        #expect(DataSet.load(repo).plans["2026-W51"] == Fixtures.data.plans["2026-W51"])

        m.undoLast()
        #expect(savedChanges()?.isEmpty == true)
        #expect(m.todaySessions.map(\.id) == ["w51-jue-b"])
        #expect(m.undo == nil)
    }

    @Test func doingAFutureSessionTodaySwapsTheDays() throws {
        let m = model()
        m.doToday(try #require(m.schedule?.session("w51-sab-c")))
        #expect(m.selected?.id == "w51-sab-c")
        #expect(m.schedule?.session("w51-sab-c")?.date == "2026-12-17")
        #expect(m.schedule?.session("w51-jue-b")?.date == "2026-12-19")
    }

    @Test func aLeftoverIsAddedToToday() throws {
        let m = model()
        #expect(m.leftovers.map(\.id) == ["w51-mie-movilidad"])
        m.doToday(try #require(m.leftovers.first))
        #expect(m.todaySessions.map(\.id) == ["w51-jue-b", "w51-mie-movilidad"])
        #expect(m.selected?.id == "w51-mie-movilidad")
        #expect(m.leftovers.isEmpty)
    }

    /// Se guarda con la fecha en que se hizo: historial, constancia e insights cuadran por fecha.
    @Test func sessionDoneOnAnotherDayKeepsHistoryAndConsistency() throws {
        let m = model()
        let before = GoalProgress.consistency(
            log: m.data.logbook, plans: m.data.plans, today: m.today
        ).last
        m.doToday(try #require(m.schedule?.session("w51-sab-c")))
        m.finish()

        let log = try #require(m.data.logbook.session("2026-12-17-w51-sab-c"))
        #expect(
            log.date == "2026-12-17" && log.week == "2026-W51" && log.planSession == "w51-sab-c")
        #expect(repo.read("log/sessions/2026-12-17-w51-sab-c.json") != nil)
        let sabC = try #require(m.schedule?.session("w51-sab-c"))
        #expect(m.status(sabC) == .done)
        #expect(!m.canMove(sabC))

        let after = GoalProgress.consistency(
            log: m.data.logbook, plans: m.data.plans, today: m.today
        ).last
        #expect(after?.planned == before?.planned)
        #expect(after?.done == (before?.done ?? 0) + 1)
        #expect(m.celebration?.weekDone == 3)
        #expect(m.celebration?.weekPlanned == 6)
    }

    @Test func skippingKeepsItPlannedButNotDone() throws {
        let m = model()
        let before = GoalProgress.consistency(
            log: m.data.logbook, plans: m.data.plans, today: m.today
        ).last
        m.skip(try #require(m.schedule?.session("w51-jue-b")), reason: "Dolor o molestia")
        #expect(m.todaySessions.isEmpty)
        #expect(savedChanges()?.change("w51-jue-b")?.reason == "Dolor o molestia")
        let after = GoalProgress.consistency(
            log: m.data.logbook, plans: m.data.plans, today: m.today
        ).last
        #expect(after == before)
    }

    @Test func startedSessionsDoNotMove() throws {
        let m = model()
        let item = try #require(m.resolved?.blocks.first?.items.first)
        m.toggleDone(item, 0, block: m.resolved!.blocks[0])
        m.saveNow()
        let b = try #require(m.schedule?.session("w51-jue-b"))
        m.move(b, to: "2026-12-18")
        #expect(m.schedule?.session("w51-jue-b")?.date == "2026-12-17")
        #expect(savedChanges() == nil)
    }
}
