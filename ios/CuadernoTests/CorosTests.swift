import Foundation
import Testing
@testable import Cuaderno

/// Respuestas simuladas de COROS (nunca se llama a la API de verdad).
final class MockCoros: URLProtocol {
    nonisolated(unsafe) static var responses: [String: Any] = [:]
    nonisolated(unsafe) static var requests: [URLRequest] = []

    static var session: URLSession {
        let c = URLSessionConfiguration.ephemeral
        c.protocolClasses = [MockCoros.self]
        return URLSession(configuration: c)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        var r = request
        if r.httpBody == nil, let stream = r.httpBodyStream {
            stream.open()
            var data = Data()
            var buf = [UInt8](repeating: 0, count: 4096)
            while stream.hasBytesAvailable { let n = stream.read(&buf, maxLength: 4096); if n <= 0 { break }; data.append(buf, count: n) }
            r.httpBody = data
        }
        Self.requests.append(r)
        let body = Self.responses[request.url!.path] ?? ["result": "9999", "message": "sin simular"]
        let data = try! JSONSerialization.data(withJSONObject: body)
        client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil,
                                                              headerFields: nil)!, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

@Suite(.serialized)
struct CorosClientTests {
    let client = CorosClient(region: .eu, session: MockCoros.session)

    init() {
        MockCoros.requests = []
        MockCoros.responses = [
            "/account/login": ["result": "0000", "data": ["accessToken": "tok", "userId": 42]],
            "/activity/query": ["result": "0000", "data": ["count": 3, "dataList": [
                ["labelId": "111", "sportType": 100, "name": "Rodaje", "startTime": 1_765_870_200, "totalTime": 2200,
                 "distance": 6000.0, "avgHr": 141, "maxHr": 160],
                ["labelId": "222", "sportType": 402, "startTime": "1765957200", "endTime": "1765960800", "avgHr": "118"],
                ["labelId": "333", "sportType": 200, "startTime": 1_766_000_000, "totalTime": 3600, "distance": "20500.00"],
                ["labelId": "444", "sportType": 9999, "startTime": 1_766_000_000],
            ]]],
            "/activity/detail/query": ["result": "0000", "data": [
                "zoneList": [["zone": 1, "second": 300], ["zone": 2, "second": 1500], ["zone": 2, "second": 99]],
                "lapList": [
                    ["type": 1, "lapItemList": [["distance": 600000, "time": 220000]]],
                    ["type": 2, "lapItemList": [
                        ["distance": 100000, "time": 37000, "avgHr": 138, "startGpsLat": 404200000, "startGpsLon": -37480000],
                        ["distance": 100000, "time": 36500, "avgHr": 142, "startGpsLat": 404210000, "startGpsLon": -37470000],
                    ]],
                ],
            ]],
        ]
    }

    @Test func loginSendsHashedPassword() async throws {
        let auth = try await client.login(email: "a@b.c", password: "secreta")
        #expect(auth.token == "tok" && auth.userId == "42")
        let r = try #require(MockCoros.requests.last)
        #expect(r.url?.absoluteString == "https://teameuapi.coros.com/account/login")
        let body = try JSONSerialization.jsonObject(with: r.httpBody!) as! [String: Any]
        #expect(body["pwd"] as? String == CorosClient.md5("secreta"))
        #expect(body["pwd"] as? String != "secreta")
        #expect(CorosClient.md5("abc") == "900150983cd24fb0d6963f7d28e17f72")
    }

    @Test func wrongPasswordIsAClearError() async {
        MockCoros.responses["/account/login"] = ["result": "1030", "message": "password error"]
        await #expect(throws: CorosClient.Failure.login("password error, código 1030")) {
            try await client.login(email: "a@b.c", password: "x")
        }
    }

    @Test func listIsParsedWithUnitsAndSports() async throws {
        let auth = CorosClient.Auth(token: "tok", userId: "42")
        let list = try await client.activities(auth, from: Date(), to: Date())
        #expect(list.map(\.id) == ["111", "222", "333", "444"])
        #expect(list.map(\.sport) == [.run, .strength, .bike, .other])
        #expect(list[0].distanceKm == 6 && list[0].avgHR == 141 && list[0].seconds == 2200)
        #expect(list[1].seconds == 3600 && list[1].avgHR == 118)
        #expect(list[2].distanceKm == 20.5)
        let r = try #require(MockCoros.requests.last)
        #expect(r.value(forHTTPHeaderField: "accessToken") == "tok")
        #expect(r.value(forHTTPHeaderField: "yfheader") == #"{"userId":"42"}"#)
    }

    @Test func detailFindsKmSplitsZonesAndRoute() async throws {
        let auth = CorosClient.Auth(token: "tok", userId: "42")
        let a = Activity(id: "111", sport: .run, sportType: 100, start: "", date: "2026-12-16", seconds: 2200, distanceKm: 6)
        let d = try await client.detail(auth, a)
        #expect(d.splits.map(\.meters) == [1000, 1000])
        #expect(d.splits.map(\.seconds) == [370, 365])
        #expect(d.splits.map(\.avgHR) == [138, 142])
        #expect(d.zones.map(\.zone) == [1, 2] && d.zones[1].seconds == 1500)
        #expect(d.track == [[40.42, -3.748], [40.421, -3.747]])
        let body = String(decoding: MockCoros.requests.last!.httpBody!, as: UTF8.self)
        #expect(body.contains("labelId=111") && body.contains("sportType=100"))
    }
}

struct WatchSyncTests {
    let d = Fixtures.data

    private func activity(_ id: String, _ sport: Activity.Sport, _ date: String, km: Double? = nil, hr: Int? = 140) -> Activity {
        Activity(id: id, sport: sport, start: "\(date)T07:00:00.000Z", date: date, seconds: 2700, distanceKm: km, avgHR: hr)
    }

    @Test func runFillsThePlannedSession() {
        let out = WatchSync.apply([activity("r1", .run, "2026-12-20", km: 9.03)], to: d, source: "coros")
        let s = try! #require(out.first)
        #expect(s.id == "2026-12-20-w51-dom-tirada" && s.variant == "normal")
        #expect(s.distanceKm == 9.03 && s.time == "45:00" && s.watch?.avgHR == 140 && s.isFinished)
    }

    @Test func bikeOnARunDayUsesTheBikeVariant() {
        let s = WatchSync.apply([activity("b1", .bike, "2026-12-20", km: 25)], to: d, source: "coros").first
        #expect(s?.variant == "bici" && s?.type == .bike)
    }

    @Test func strengthOnlyAttachesToALoggedSession() {
        let out = WatchSync.apply([activity("s1", .strength, "2026-12-14"), activity("s2", .strength, "2026-12-17")],
                                  to: d, source: "coros")
        #expect(out.map(\.id) == ["2026-12-14-w51-lun-a"])
        #expect(out[0].watch?.seconds == 2700 && out[0].exercises.count == 5)
    }

    @Test func runWithoutPlanCreatesALooseLogAndIsNotRepeated() {
        let a = activity("r9", .run, "2026-12-16", km: 5)
        let out = WatchSync.apply([a], to: d, source: "coros")
        #expect(out.first?.id == "2026-12-16-reloj-r9" && out.first?.planSession == nil)
        var again = d
        again.logbook.put(out[0])
        #expect(WatchSync.apply([a], to: again, source: "coros").isEmpty)
    }

    @Test func alreadyLinkedActivitiesAreSkipped() {
        #expect(WatchSync.apply(d.activities, to: d, source: "coros").isEmpty)
    }
}

struct InsightsTests {
    let d = Fixtures.data

    @Test func exampleInsights() {
        let all = Insights.all(d, today: "2026-12-17")
        let ids = all.map(\.id)
        #expect(ids.contains("easy-2026-12-15-w51-mar-rodaje"))
        #expect(all.first { $0.id == "easy-2026-12-15-w51-mar-rodaje" }?.text.contains("FC media 156") == true)
        #expect(ids.contains("goal-10k-sub55"))
        #expect(ids.contains("goal-peso-muerto-95"))
    }

    @Test func kmRampWarnsAboveTheLimit() {
        var log = Logbook()
        for (date, km) in [("2026-12-01", 10.0), ("2026-12-08", 14.0)] {
            var s = LogSession(id: date, date: date, type: .run, title: "Carrera")
            s.distanceKm = km
            log.put(s)
        }
        let w = Insights.kmRamp(log, today: "2026-12-15", max: 0.12)
        #expect(w.count == 1 && w[0].text.contains("+40 %"))
    }

    @Test func lowSleepAndStreak() {
        let k = (10...14).map { Checkin(date: "2026-12-\($0)", sleep: $0 % 2 == 0 ? 2 : 4) }
        let byDate = Dictionary(uniqueKeysWithValues: k.map { ($0.date, $0) })
        #expect(Insights.lowSleep(byDate, today: "2026-12-15", atMost: 2, days: 3).count == 1)
        #expect(Insights.lowSleep(byDate, today: "2026-12-15", atMost: 2, days: 4).isEmpty)
    }

    @Test func projection() {
        let pts = (0..<4).map { GoalProgress.Point(date: Format.addDays("2026-12-01", 7 * $0), label: "", value: 60 + Double($0)) }
        let p = Insights.project(pts, today: "2026-12-22", deadline: "2027-01-19")
        #expect(abs(p! - 67) < 0.01)
    }

    @Test func paceAtHRUsesZoneTwoRuns() {
        let z2 = d.profile?.hrZones?.first { $0.zone == 2 }
        let p = GoalProgress.paceAtHR(d.logbook, zone: z2)
        #expect(p.count == 8)
        #expect(!p.contains { $0.date == "2026-12-15" })
    }
}
