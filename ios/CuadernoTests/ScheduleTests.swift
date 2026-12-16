import Testing
@testable import Cuaderno

/// Mover, intercambiar y saltar sesiones (log/changes) encima del plan del coach.
struct ScheduleTests {
    let d = Fixtures.data
    let at = "2026-12-16T08:00:00.000Z"

    private var plan: WeekPlan { d.plans["2026-W51"]! }
    private func s(_ id: String, _ c: WeekChanges? = nil) -> ScheduledSession {
        Schedule.build(plan, c).session(id)!
    }

    @Test func withoutChangesIsThePlan() {
        let w = Schedule.build(plan, nil)
        #expect(w.days.map(\.date) == (0..<7).map { Format.addDays("2026-12-14", $0) })
        #expect(w.day("2026-12-17")?.sessions.map(\.id) == ["w51-jue-b"])
        #expect(w.all.allSatisfy { !$0.isMoved && !$0.skipped })
    }

    @Test func moveGoesOnTopOfThePlan() {
        var c = WeekChanges(week: "2026-W51")
        c.move(s("w51-jue-b"), to: "2026-12-18", at: at)
        let w = Schedule.build(plan, c)
        #expect(w.day("2026-12-17")?.sessions.isEmpty == true)
        #expect(w.day("2026-12-18")?.sessions.map(\.id) == ["descanso", "w51-jue-b"])
        #expect(w.session("w51-jue-b")?.plannedDate == "2026-12-17")
        #expect(
            c.sessions == [
                SessionChange(
                    id: "w51-jue-b", plannedDate: "2026-12-17", date: "2026-12-18", at: at)
            ])
        // El plan del coach no cambia.
        #expect(plan.day("2026-12-17")?.sessions.map(\.id) == ["w51-jue-b"])
    }

    @Test func movingBackHomeLeavesNoTrace() {
        var c = WeekChanges(week: "2026-W51")
        c.move(s("w51-jue-b"), to: "2026-12-18", at: at)
        c.move(s("w51-jue-b", c), to: "2026-12-17", at: at)
        #expect(c.isEmpty)
    }

    @Test func swapSessionsAndDays() {
        var c = WeekChanges(week: "2026-W51")
        c.swap(s("w51-jue-b"), s("w51-sab-c"), at: at)
        var w = Schedule.build(plan, c)
        #expect(w.session("w51-jue-b")?.date == "2026-12-19")
        #expect(w.session("w51-sab-c")?.date == "2026-12-17")

        var days = WeekChanges(week: "2026-W51")
        days.swapDays("2026-12-16", "2026-12-20", sessions: Schedule.build(plan, nil).all, at: at)
        w = Schedule.build(plan, days)
        #expect(w.day("2026-12-16")?.sessions.map(\.id) == ["w51-dom-tirada"])
        #expect(w.day("2026-12-20")?.sessions.map(\.id) == ["w51-mie-movilidad"])
    }

    @Test func skipWithReasonAndUnskip() {
        var c = WeekChanges(week: "2026-W51")
        c.skip(s("w51-mie-movilidad"), reason: "  Sin tiempo ", at: at)
        let w = Schedule.build(plan, c)
        let mob = w.session("w51-mie-movilidad")!
        #expect(mob.skipped && mob.reason == "Sin tiempo")
        #expect(
            SessionStatus.of(mob, week: w.week, log: d.logbook, today: "2026-12-17")
                == .skipped("Sin tiempo"))
        #expect(Schedule.leftovers(w, log: d.logbook, today: "2026-12-17").isEmpty)
        var data = d
        data.changes["2026-W51"] = c
        #expect(data.sessions(on: "2026-12-16").isEmpty)
        #expect(data.scheduled(on: "2026-12-16").map(\.id) == ["w51-mie-movilidad"])
        c.unskip(mob, at: at)
        #expect(c.isEmpty)
    }

    @Test func aDateOutsideTheWeekIsIgnored() {
        let c = WeekChanges(
            week: "2026-W51",
            sessions: [
                SessionChange(
                    id: "w51-jue-b", plannedDate: "2026-12-17", date: "2026-12-25", at: at)
            ])
        #expect(Schedule.build(plan, c).session("w51-jue-b")?.date == "2026-12-17")
    }

    @Test func leftoversAndAlternatives() {
        let w = Schedule.build(plan, nil)
        #expect(
            Schedule.leftovers(w, log: d.logbook, today: "2026-12-17").map(\.id) == [
                "w51-mie-movilidad"
            ])
        #expect(
            Schedule.alternatives(w, log: d.logbook, today: "2026-12-17").map(\.id)
                == ["w51-mie-movilidad", "w51-sab-c", "w51-dom-tirada"])
    }

    /// Hecha otro día sin moverla (por ejemplo, desde el reloj): cuenta como hecha, no como
    /// pendiente.
    @Test func doneOnAnotherDayCountsAsDone() {
        var log = d.logbook
        log.put(
            LogSession(
                id: "2026-12-16-w51-jue-b", date: "2026-12-16", planSession: "w51-jue-b",
                type: .strength, variant: "normal", title: "Fuerza B", finishedAt: at))
        let w = Schedule.build(plan, nil)
        #expect(
            SessionStatus.of(w.session("w51-jue-b")!, week: w.week, log: log, today: "2026-12-18")
                == .done)
        #expect(!Schedule.canMove(w.session("w51-jue-b")!, w, log))
        #expect(
            !Schedule.alternatives(w, log: log, today: "2026-12-16").map(\.id).contains("w51-jue-b")
        )
    }

    @Test func changesFileIsReadFromTheFolder() throws {
        let repo = try Fixtures.exampleRepo()
        var c = WeekChanges(week: "2026-W51")
        c.skip(s("w51-sab-c"), reason: "De viaje", at: at)
        try repo.write("log/changes/2026-W51.json", DataWriter.encode(c))
        let data = DataSet.load(repo)
        #expect(data.warnings.isEmpty)
        #expect(data.changes["2026-W51"] == c)
        #expect(data.schedule(week: "2026-W51")?.session("w51-sab-c")?.skipped == true)
    }

    @Test func streakCountsTheCurrentWeekOnlyIfComplete() {
        typealias W = GoalProgress.WeekCount
        let weeks = [
            W(week: "a", done: 3, planned: 3), W(week: "b", done: 4, planned: 4),
            W(week: "c", done: 1, planned: 5),
        ]
        #expect(Celebration.streak(weeks) == 2)
        #expect(Celebration.streak(weeks.dropLast() + [W(week: "c", done: 5, planned: 5)]) == 3)
        #expect(Celebration.streak([W(week: "a", done: 0, planned: 3)]) == 0)
    }

    @Test func volumeHasThousandsSeparator() {
        var c = Celebration(id: "x", title: "Fuerza", type: .strength, volumeKg: 1414, sets: 10,
                            weekDone: 1, weekPlanned: 6, streakWeeks: 0)
        #expect(c.volumeText == "1.414 kg")
        c.volumeKg = 12345.6
        #expect(c.volumeText == "12.346 kg")
        c.volumeKg = 980
        #expect(c.volumeText == "980 kg")
    }
}
