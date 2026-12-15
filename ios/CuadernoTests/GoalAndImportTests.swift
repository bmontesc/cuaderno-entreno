import Foundation
import Testing
@testable import Cuaderno

struct GoalProgressTests {
    let d = Fixtures.data

    private func goal(_ id: String) -> Goal { d.goals.first { $0.id == id }! }

    @Test func formulas() {
        #expect(abs(GoalProgress.riegel(seconds: 1500, km: 5, toKm: 10) - 3127.5) < 1)
        #expect(GoalProgress.e1rm(load: 100, reps: 1) == 100)
        #expect(abs(GoalProgress.e1rm(load: 60, reps: 6) - 72) < 0.001)
    }

    @Test func runPredictionUsesRecentRuns() {
        let s = GoalProgress.run(goal("10k-sub55"), log: d.logbook, today: Fixtures.today)
        // Mejor previsión de las 6 últimas semanas: 6 km en 36:40 (15 dic) llevados a 10 km.
        #expect(s.predicted == GoalProgress.riegel(seconds: 2200, km: 6, toKm: 10))
        #expect(s.longestRecentKm == 10)
        #expect(s.requiredLongKm == 12)
        #expect(s.daysLeft == 124)
        #expect(s.weeklyKm.count == 8)
    }

    @Test func strengthE1rmFromDeadlifts() {
        let p = GoalProgress.strength(goal("peso-muerto-95"), log: d.logbook)
        #expect(p.count == 8)
        #expect(abs(p.last!.value - 72.5 * 1.2) < 0.001)
    }

    @Test func milestonesAdvanceFromLogs() {
        let m = GoalProgress.milestones(goal("dominada"), log: d.logbook)
        #expect(m.map(\.achieved) == [true, true, false, false, false])
        #expect(m[1].achievedOn == "2026-11-30")
    }

    @Test func consistencyCountsDoneVsPlanned() {
        let w = GoalProgress.consistency(log: d.logbook, plans: d.plans, today: Fixtures.today)
        #expect(w.last?.week == "2026-12-14")
        #expect(w.last?.done == 2)
        #expect(w.last?.planned == 6)
    }

    @Test func weekStatus() {
        let p = Fixtures.session("w51-lun-a", in: d)
        #expect(SessionStatus.of(p, date: "2026-12-14", log: d.logbook, today: Fixtures.today) == .done)
        let run = Fixtures.session("w51-mar-rodaje", in: d)
        #expect(SessionStatus.of(run, date: "2026-12-15", log: d.logbook, today: Fixtures.today) == .done)
        let mob = Fixtures.session("w51-mie-movilidad", in: d)
        #expect(SessionStatus.of(mob, date: "2026-12-16", log: d.logbook, today: "2026-12-16") == .today)
        #expect(SessionStatus.of(mob, date: "2026-12-16", log: d.logbook, today: "2026-12-17") == .missed)
    }
}

struct LegacyImportTests {
    @Test func importsWebSessions() throws {
        let s = try LegacyImport.sessions(fromCode: Fixtures.webExport, library: ExerciseLibrary())
        #expect(s.map(\.id) == ["2026-12-11-B", "2026-12-13-R"])
        let run = s[1]
        #expect(run.type == .run && run.distanceKm == 10.5 && run.time == "1:12:30")
        let b = s[0]
        #expect(b.planSession == "v0-B" && b.source == "v0" && b.feel == 4)
        #expect(b.exercises.map(\.id) == ["B-pull", "B-dl", "B-ring", "B-bench"])
        #expect(b.exercise("B-ring")?.load == nil)
        #expect(Format.sets(b.exercise("B-dl")!) == "55×8 · 57,5×8 · 57,5×7")
    }

    @Test func badCodeThrows() {
        #expect(throws: (any Error).self) { try LegacyImport.sessions(fromCode: "{\"a\": ", library: ExerciseLibrary()) }
    }

    @Test func formats() {
        #expect(Format.week("2026-12-15") == "2026-W51")
        #expect(Format.week("2027-01-01") == "2026-W53")
        #expect(Format.weekStart("2026-12-20") == "2026-12-14")
        #expect(Format.run(km: "5,2", time: "31:30") == "5,2 km en 31:30 · 6:03/km")
        #expect(Format.duration(4350) == "1:12:30")
    }
}
