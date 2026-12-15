import Foundation

/// Convierte las respuestas de COROS a nuestro formato. La API no es oficial, así que se lee con
/// tolerancia: varios nombres posibles por campo y unidades comprobadas contra el total de la actividad.
enum CorosParser {
    static let runTypes: Set = [100, 101, 102, 103]
    static let bikeTypes: Set = [200, 201, 202, 203, 204, 205, 9807]
    static let strengthTypes: Set = [402]

    static func sport(_ type: Int) -> Activity.Sport {
        runTypes.contains(type) ? .run : bikeTypes.contains(type) ? .bike : strengthTypes.contains(type) ? .strength : .other
    }

    /// Una actividad de la lista. startTime viene en segundos Unix (UTC); distance en metros.
    static func activity(_ item: [String: Any]) -> Activity? {
        guard let id = item["labelId"].map({ "\($0)" }), let startUnix = number(item["startTime"]) else { return nil }
        let type = number(item["sportType"]).map { Int($0) }
        let start = Date(timeIntervalSince1970: startUnix)
        let seconds = number(item["totalTime"]).map { Int($0) }
            ?? number(item["endTime"]).map { Int($0 - startUnix) } ?? 0
        let meters = number(item["distance"]) ?? number(item["totalDistance"])
        return Activity(
            id: id, sport: type.map(sport) ?? .other, sportType: type, name: item["name"] as? String,
            start: Format.timestamp(start), date: Format.iso(start), seconds: seconds,
            distanceKm: meters.map { $0 / 1000 }, avgHR: number(item["avgHr"]).map { Int($0) },
            maxHR: number(item["maxHr"]).map { Int($0) },
            elevationGain: number(item["ascent"]) ?? number(item["totalAscent"]),
            trainingLoad: number(item["trainingLoad"]))
    }

    static func detail(_ data: [String: Any], activity a: Activity) -> ActivityDetail {
        ActivityDetail(id: a.id, splits: splits(data, a), zones: zones(data), track: track(data),
                       fetchedAt: Format.timestamp())
    }

    /// Parciales: el grupo de vueltas que más se parece a kilómetros.
    static func splits(_ data: [String: Any], _ a: Activity) -> [ActivityDetail.Split] {
        let laps = data["lapList"] as? [[String: Any]] ?? []
        let groups = laps.map { $0["lapItemList"] as? [[String: Any]] ?? [] }.filter { !$0.isEmpty }
        guard !groups.isEmpty else { return [] }
        let totalM = (a.distanceKm ?? 0) * 1000
        let best = groups.min { kmError($0, totalM) < kmError($1, totalM) }!
        var raw = best.map { item in
            (number(item["distance"]) ?? 0, number(item["time"]) ?? number(item["totalTime"]) ?? number(item["duration"]) ?? 0,
             number(item["avgHr"]).map { Int($0) })
        }
        // Algunas respuestas vienen en centímetros o centésimas: se ajusta contra el total.
        let sumM = raw.map(\.0).reduce(0, +), sumS = raw.map(\.1).reduce(0, +)
        let mScale = totalM > 0 && sumM > totalM * 20 ? 100.0 : 1
        let sScale = a.seconds > 0 && sumS > Double(a.seconds) * 20 ? 100.0 : 1
        raw = raw.map { ($0.0 / mScale, $0.1 / sScale, $0.2) }
        return raw.enumerated().map { i, r in ActivityDetail.Split(index: i + 1, meters: r.0, seconds: r.1, avgHR: r.2) }
    }

    private static func kmError(_ items: [[String: Any]], _ totalM: Double) -> Double {
        let d = items.compactMap { number($0["distance"]) }
        guard !d.isEmpty else { return .infinity }
        let typical = d.sorted()[d.count / 2]
        let scale = totalM > 0 && d.reduce(0, +) > totalM * 20 ? 100.0 : 1
        return abs(typical / scale - 1000)
    }

    /// Tiempo en cada zona de FC.
    static func zones(_ data: [String: Any]) -> [ActivityDetail.ZoneTime] {
        var seen = Set<Int>()
        return (data["zoneList"] as? [[String: Any]] ?? []).compactMap { z in
            guard let zone = (number(z["zone"]) ?? number(z["zoneIndex"]) ?? number(z["index"])).map({ Int($0) }),
                  (1...5).contains(zone), !seen.contains(zone)
            else { return nil }
            seen.insert(zone)
            let s = number(z["second"]) ?? number(z["time"]) ?? number(z["duration"]) ?? number(z["leftTime"]) ?? 0
            return ActivityDetail.ZoneTime(zone: zone, seconds: s)
        }
    }

    private static let latLonKeys = [("lat", "lon"), ("latitude", "longitude"), ("gpsLat", "gpsLon"), ("lat", "lng"),
                                     ("startGpsLat", "startGpsLon")]

    /// Recorrido GPS: cualquier lista de puntos con latitud y longitud; si no, los inicios de vuelta.
    static func track(_ data: [String: Any]) -> [[Double]] {
        var lists: [[[String: Any]]] = []
        for key in ["gpsList", "pointList", "trackList", "graphList", "frequencyList"] {
            if let l = data[key] as? [[String: Any]] { lists.append(l) }
        }
        let laps = (data["lapList"] as? [[String: Any]] ?? []).flatMap { $0["lapItemList"] as? [[String: Any]] ?? [] }
        lists.append(laps)
        for list in lists {
            let points = list.compactMap(point)
            if points.count >= 2 { return thin(points, max: 1500) }
        }
        return []
    }

    private static func point(_ p: [String: Any]) -> [Double]? {
        for (latKey, lonKey) in latLonKeys {
            guard let lat = number(p[latKey]), let lon = number(p[lonKey]), lat != 0 || lon != 0 else { continue }
            // En grados o como enteros ×10⁷ (o ×10⁶).
            for scale in [1.0, 1e7, 1e6] where abs(lat / scale) <= 90 && abs(lon / scale) <= 180 {
                return [lat / scale, lon / scale]
            }
        }
        return nil
    }

    private static func thin(_ points: [[Double]], max: Int) -> [[Double]] {
        guard points.count > max else { return points }
        let step = Double(points.count) / Double(max)
        return (0..<max).map { points[Int(Double($0) * step)] } + [points.last!]
    }

    /// COROS manda números a veces como texto ("1000.00").
    static func number(_ v: Any?) -> Double? {
        if let n = v as? NSNumber { return n.doubleValue }
        if let s = v as? String { return Double(s) }
        return nil
    }
}
