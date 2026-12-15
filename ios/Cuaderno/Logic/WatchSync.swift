import Foundation

/// Pasa al cuaderno lo que grabó el reloj (COROS ahora, Salud en la fase C):
/// - Carrera o bici: rellena la sesión del plan de ese día (km y tiempo) si aún no está apuntada;
///   si el plan no tenía nada, crea un registro suelto para que cuente en km y constancia.
/// - Cualquier tipo: guarda duración y FC media en el entreno apuntado de ese día.
enum WatchSync {
    /// Devuelve los registros nuevos o cambiados, listos para guardar.
    static func apply(_ activities: [Activity], to d: DataSet, source: String, now: Date = Date()) -> [LogSession] {
        var log = d.logbook
        var changed: [String: LogSession] = [:]
        let linked = Set(log.sessions.compactMap { $0.watch?.id })
        for a in activities.sorted(by: { $0.start < $1.start }) where !linked.contains(a.id) && a.sport != .other {
            guard var s = match(a, d, log) else { continue }
            let watch = WatchData(source: source, id: a.id, seconds: a.seconds, avgHR: a.avgHR, maxHR: a.maxHR,
                                  distanceKm: a.distanceKm.map { ($0 * 100).rounded() / 100 })
            s.watch = watch
            if a.sport == .run || a.sport == .bike {
                if s.distanceKm == nil { s.distanceKm = watch.distanceKm }
                if (s.time ?? "").isEmpty { s.time = Format.duration(a.seconds) }
                if s.finishedAt == nil {
                    s.startedAt = s.startedAt ?? a.start
                    s.finishedAt = Format.parseTimestamp(a.start).map { Format.timestamp($0 + Double(a.seconds)) }
                }
            }
            s.updatedAt = Format.timestamp(now)
            log.put(s)
            changed[s.id] = s
        }
        return changed.values.sorted { $0.id < $1.id }
    }

    /// El registro al que pertenece la actividad: el ya apuntado, el del plan de ese día o uno nuevo.
    private static func match(_ a: Activity, _ d: DataSet, _ log: Logbook) -> LogSession? {
        let sameDay = log.sessions.filter { $0.date == a.date && $0.watch == nil }
        if let s = sameDay.first(where: { fits(a.sport, $0.type) }) { return s }
        guard a.sport != .strength else { return nil }
        for p in d.sessions(on: a.date) where log.session(Logbook.id(date: a.date, planSession: p.id)) == nil {
            if let key = variant(for: a.sport, in: p) {
                let type = p.variants[key]?.type ?? p.type
                return LogSession(id: Logbook.id(date: a.date, planSession: p.id), date: a.date, week: Format.week(a.date),
                                  planSession: p.id, type: type, variant: key,
                                  variantWhy: key == "normal" ? nil : "Lo hiciste en bici (según el reloj).",
                                  title: key == "normal" ? p.title : type.name, source: "coros")
            }
        }
        let type: SessionType = a.sport == .bike ? .bike : .run
        return LogSession(id: "\(a.date)-reloj-\(a.id)", date: a.date, week: Format.week(a.date),
                          planSession: nil, type: type, variant: nil, title: "\(type.name) (reloj)", source: "coros")
    }

    private static func fits(_ sport: Activity.Sport, _ type: SessionType) -> Bool {
        switch sport {
        case .run: type == .run
        case .bike: type == .bike
        case .strength: type == .strength
        case .other: false
        }
    }

    /// La variante del plan que corresponde al deporte (una carrera que se hizo en bici usa la variante bici).
    private static func variant(for sport: Activity.Sport, in p: PlanSession) -> String? {
        let wanted: SessionType = sport == .bike ? .bike : .run
        for key in p.variantKeys where (p.variants[key]?.type ?? p.type) == wanted { return key }
        return nil
    }
}
