import Foundation
import Testing
@testable import Cuaderno

struct HealthTests {
    private func act(_ id: String, _ sport: Activity.Sport, _ start: String) -> Activity {
        Activity(id: id, sport: sport, start: start, date: String(start.prefix(10)), seconds: 1800)
    }

    @Test func mapsAWorkout() {
        let start = Format.parseTimestamp("2026-12-20T08:00:00.000Z")!
        let a = HealthMapping.activity(id: "ABC", sport: .run, start: start, seconds: 3540.4, meters: 9030,
                                       avgHR: 143.6, maxHR: 161.2, source: "COROS")
        #expect(a.id == "salud-ABC" && a.seconds == 3540 && a.distanceKm == 9.03)
        #expect(a.avgHR == 144 && a.maxHR == 161 && a.name == "Carrera (COROS)")
    }

    @Test func dropsWorkoutsAlreadyDownloadedFromCoros() {
        let coros = [act("1", .run, "2026-12-20T08:00:00.000Z")]
        let health = [act("a", .run, "2026-12-20T08:03:00.000Z"), act("b", .bike, "2026-12-20T08:03:00.000Z"),
                      act("c", .run, "2026-12-20T18:00:00.000Z")]
        #expect(HealthMapping.withoutDuplicates(health, coros: coros).map(\.id) == ["b", "c"])
    }

    @Test func savesOnlyUnrecordedFinishedStrength() {
        var s = LogSession(id: "x", date: "2026-12-17", type: .strength, title: "Fuerza B")
        s.startedAt = "2026-12-17T17:00:00.000Z"
        s.finishedAt = "2026-12-17T17:55:00.000Z"
        #expect(HealthMapping.strengthToSave(s, alreadySaved: [])?.end.timeIntervalSince(
            HealthMapping.strengthToSave(s, alreadySaved: [])!.start) == 3300)
        #expect(HealthMapping.strengthToSave(s, alreadySaved: ["x"]) == nil)
        var watched = s
        watched.watch = WatchData(source: "coros", id: "1", seconds: 3000)
        #expect(HealthMapping.strengthToSave(watched, alreadySaved: []) == nil)
        var run = s
        run.type = .run
        #expect(HealthMapping.strengthToSave(run, alreadySaved: []) == nil)
    }

    @Test func healthActivitiesFillTheLogLikeCoros() {
        let d = Fixtures.data
        let a = HealthMapping.activity(id: "Z", sport: .run, start: Format.parseTimestamp("2026-12-20T08:00:00.000Z")!,
                                       seconds: 3600, meters: 9000, avgHR: 140, maxHR: nil, source: nil)
        let s = WatchSync.apply([a], to: d, source: "salud").first
        #expect(s?.id == "2026-12-20-w51-dom-tirada" && s?.watch?.source == "salud" && s?.time == "1:00:00")
    }
}
