import Foundation

/// Textos y formatos copiados de index.html para que todo salga igual que en la web.
enum Format {
    static let feel = ["Muy fácil", "Fácil", "Bien", "Duro", "Muy duro"]

    private static let weekdays = ["dom", "lun", "mar", "mié", "jue", "vie", "sáb"]
    private static let months = ["ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sept", "oct", "nov", "dic"]
    private static let calendar = Calendar(identifier: .gregorian)

    /// "2026-12-15" → "mar, 15 dic" (como toLocaleDateString('es-ES') en la web).
    static func date(_ iso: String) -> String {
        guard let d = day(iso) else { return iso }
        let c = calendar.dateComponents([.weekday, .day, .month], from: d)
        return "\(weekdays[c.weekday! - 1]), \(c.day!) \(months[c.month! - 1])"
    }

    /// Fecha local de hoy en AAAA-MM-DD.
    static func today(_ now: Date = Date()) -> String { iso(now) }

    static func iso(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }

    /// Mediodía de ese día en el calendario gregoriano.
    static func day(_ iso: String) -> Date? {
        let p = iso.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12))
    }

    static func daysAgo(_ iso: String, today: String = today()) -> Int {
        guard let from = day(iso), let to = day(today) else { return 0 }
        return calendar.dateComponents([.day], from: from, to: to).day ?? 0
    }

    /// Marca de tiempo como `new Date().toISOString()`.
    static func timestamp(_ date: Date = Date()) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.string(from: date)
    }

    static func parseTimestamp(_ s: String) -> Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.date(from: s) ?? ISO8601DateFormatter().date(from: s)
    }

    static func clock(_ seconds: Int) -> String { "\(seconds / 60):\(pad(seconds % 60))" }

    private static func pad(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }

    // MARK: - Series

    /// "50:00" → 50, "1:02:30" → 62,5 minutos. Como parseMin() en la web.
    static func minutes(_ value: String) -> Double {
        let parts = value.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingFirst("'", with: ":")
            .split(separator: ":", omittingEmptySubsequences: false)
            .map { jsNumber(String($0)) }
        guard parts.allSatisfy(\.isFinite) else { return .nan }
        switch parts.count {
        case 3: return parts[0] * 60 + parts[1] + parts[2] / 60
        case 2: return parts[0] + parts[1] / 60
        default: return parts[0]
        }
    }

    /// Una serie en texto: "57,5×8" o "8". Como fmtEntry() en la web.
    static func entry(hasLoad: Bool, _ e: Entry) -> String {
        if hasLoad, !e.load.isEmpty { return "\(e.load)×\(or(e.count))" }
        return or(e.count)
    }

    static func sets(_ ex: LoggedExercise) -> String {
        ex.sets.filter(\.isFilled).map { entry(hasLoad: ex.load != nil, $0) }.joined(separator: " · ")
    }

    /// "5,2 km en 31:30 · 6:03/km". Como la carrera en la web.
    static func run(km: String, time: String) -> String {
        let k = jsParseFloat(km.replacingFirst(",", with: ".")), min = minutes(time)
        guard k > 0, min > 0 else { return "\(or(km)) km en \(or(time)) min" }
        let unit = time.contains(":") ? "" : " min"
        return "\(km) km en \(time)\(unit) · \(pace(minutes: min, km: k))/km"
    }

    /// Minutos por km → "6:03".
    static func pace(minutes: Double, km: Double) -> String {
        let p = minutes / km, s = Int((p.truncatingRemainder(dividingBy: 1) * 60).rounded(.toNearestOrAwayFromZero))
        return "\(Int(p.rounded(.down))):\(pad(s))"
    }

    /// 5.2 → "5,2"; 10 → "10".
    static func decimal(_ n: Double, digits: Int = 2) -> String {
        var t = String(format: "%.\(digits)f", n)
        while t.contains("."), t.hasSuffix("0") { t.removeLast() }
        if t.hasSuffix(".") { t.removeLast() }
        return t.replacingOccurrences(of: ".", with: ",")
    }

    /// "57,5" → 57.5.
    static func number(_ s: String?) -> Double? {
        guard let s else { return nil }
        let n = jsParseFloat(s.replacingFirst(",", with: "."))
        return n.isFinite ? n : nil
    }

    /// 3300 s → "55:00"; 4350 s → "1:12:30".
    static func duration(_ seconds: Int) -> String {
        let h = seconds / 3600, m = seconds % 3600 / 60, s = seconds % 60
        return h > 0 ? "\(h):\(pad(m)):\(pad(s))" : "\(m):\(pad(s))"
    }

    // MARK: - Semanas ISO

    private static let isoCalendar: Calendar = {
        var c = Calendar(identifier: .iso8601)
        c.timeZone = .current
        return c
    }()

    /// "2026-12-15" → "2026-W51".
    static func week(_ iso: String) -> String {
        guard let d = day(iso) else { return "" }
        let c = isoCalendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: d)
        return String(format: "%04d-W%02d", c.yearForWeekOfYear!, c.weekOfYear!)
    }

    /// Lunes de la semana de esa fecha.
    static func weekStart(_ iso: String) -> String {
        guard let d = day(iso) else { return iso }
        let wd = (calendar.component(.weekday, from: d) + 5) % 7
        return addDays(iso, -wd)
    }

    static func addDays(_ iso: String, _ n: Int) -> String {
        guard let d = day(iso), let r = calendar.date(byAdding: .day, value: n, to: d) else { return iso }
        let c = calendar.dateComponents([.year, .month, .day], from: r)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }

    /// "lunes 14" para la vista de la semana.
    static func weekday(_ iso: String) -> String {
        guard let d = day(iso) else { return iso }
        return "\(dayName(iso)) \(calendar.component(.day, from: d))"
    }

    private static let dayNames = [
        "domingo", "lunes", "martes", "miércoles", "jueves", "viernes", "sábado",
    ]

    /// "martes".
    static func dayName(_ iso: String) -> String {
        guard let d = day(iso) else { return iso }
        return dayNames[calendar.component(.weekday, from: d) - 1]
    }

    /// "M" (lunes L, martes M, miércoles X…), como en los calendarios en español.
    static func dayLetter(_ iso: String) -> String {
        guard let d = day(iso) else { return "" }
        return ["D", "L", "M", "X", "J", "V", "S"][calendar.component(.weekday, from: d) - 1]
    }

    static func dayNumber(_ iso: String) -> String {
        day(iso).map { String(calendar.component(.day, from: $0)) } ?? ""
    }

    private static func or(_ s: String) -> String { s.isEmpty ? "?" : s }

    /// Number() de JavaScript: vacío es 0, lo que no es número es NaN.
    static func jsNumber(_ s: String) -> Double {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty { return 0 }
        guard t.allSatisfy({ "+-0123456789.eE".contains($0) }) else { return .nan }
        return Double(t) ?? .nan
    }

    /// parseFloat() de JavaScript: lee el número que haya al principio.
    static func jsParseFloat(_ s: String) -> Double {
        let t = s.drop { $0.isWhitespace }
        var best = Double.nan
        var prefix = ""
        for c in t {
            prefix.append(c)
            if let n = Double(prefix) { best = n } else if !"+-.eE".contains(c) { break }
        }
        return best
    }
}

extension String {
    func replacingFirst(_ target: String, with replacement: String) -> String {
        guard let r = range(of: target) else { return self }
        return replacingCharacters(in: r, with: replacement)
    }
}
