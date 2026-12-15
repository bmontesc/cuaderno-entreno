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

    /// Una serie en texto: "57,5×8", "4", o "5 km en 30:00 · 6:00/km". Como fmtEntry() en la web.
    static func entry(_ item: Item?, _ e: Entry) -> String {
        if item?.isRun == true {
            let km = jsParseFloat(e.load.replacingFirst(",", with: ".")), min = minutes(e.count)
            guard km > 0, min > 0 else { return "\(or(e.load)) km en \(or(e.count)) min" }
            let p = min / km, s = Int((p.truncatingRemainder(dividingBy: 1) * 60).rounded(.toNearestOrAwayFromZero))
            let unit = e.count.contains(":") ? "" : " min"
            return "\(e.load) km en \(e.count)\(unit) · \(Int(p.rounded(.down))):\(pad(s))/km"
        }
        if item?.load != nil, !e.load.isEmpty { return "\(e.load)×\(or(e.count))" }
        return or(e.count)
    }

    static func entries(_ item: Item?, _ list: [Entry]) -> String {
        list.filter(\.isFilled).map { entry(item, $0) }.joined(separator: " · ")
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
