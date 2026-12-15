import Foundation

/// Lo que se decide con Salud sin tocar HealthKit (para poder probarlo).
enum HealthMapping {
    static let sameWorkoutWindow: TimeInterval = 600

    static func activity(id: String, sport: Activity.Sport, start: Date, seconds: TimeInterval, meters: Double?,
                         avgHR: Double?, maxHR: Double?, source: String?) -> Activity {
        Activity(id: "salud-\(id)", sport: sport, name: source.map { "\(Activity.defaultTitle(sport)) (\($0))" },
                 start: Format.timestamp(start), date: Format.iso(start), seconds: Int(seconds.rounded()),
                 distanceKm: meters.map { $0 / 1000 }, avgHR: avgHR.map { Int($0.rounded()) },
                 maxHR: maxHR.map { Int($0.rounded()) })
    }

    /// COROS escribe en Salud: si la misma actividad ya llegó directa de COROS, no se cuenta dos veces.
    static func withoutDuplicates(_ health: [Activity], coros: [Activity]) -> [Activity] {
        health.filter { h in
            let start = Format.parseTimestamp(h.start) ?? .distantPast
            return !coros.contains { c in
                c.sport == h.sport && abs((Format.parseTimestamp(c.start) ?? .distantFuture).timeIntervalSince(start)) < sameWorkoutWindow
            }
        }
    }

    /// Un entreno de fuerza terminado se guarda en Salud si el reloj no lo grabó ya y no se guardó antes.
    static func strengthToSave(_ s: LogSession, alreadySaved: Set<String>) -> (start: Date, end: Date)? {
        guard s.type == .strength, s.watch == nil, !alreadySaved.contains(s.id),
              let start = s.startedAt.flatMap(Format.parseTimestamp),
              let end = s.finishedAt.flatMap(Format.parseTimestamp), end.timeIntervalSince(start) >= 60
        else { return nil }
        return (start, end)
    }
}
