import Foundation

/// JSON que conserva el orden de las claves, como los objetos de JavaScript.
/// Hace falta para que el resumen y la copia de seguridad salgan igual que en la web.
indirect enum JSON: Equatable {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([JSON])
    case object([(String, JSON)])

    static func == (a: JSON, b: JSON) -> Bool {
        switch (a, b) {
        case (.null, .null): return true
        case let (.bool(x), .bool(y)): return x == y
        case let (.number(x), .number(y)): return x == y
        case let (.string(x), .string(y)): return x == y
        case let (.array(x), .array(y)): return x == y
        case let (.object(x), .object(y)):
            return x.count == y.count && zip(x, y).allSatisfy { $0.0 == $1.0 && $0.1 == $1.1 }
        default: return false
        }
    }

    subscript(key: String) -> JSON? {
        guard case let .object(pairs) = self else { return nil }
        return pairs.first { $0.0 == key }?.1
    }

    var string: String? { if case let .string(s) = self { return s }; return nil }

    /// Texto como lo pondría JavaScript con `${v}`; null y lo que no es texto ni número da nil.
    var text: String? {
        switch self {
        case let .string(s): return s
        case let .number(n): return JSON.format(n)
        default: return nil
        }
    }

    /// Verdadero o falso como en JavaScript.
    var truthy: Bool {
        switch self {
        case .null: return false
        case let .bool(b): return b
        case let .number(n): return n != 0 && !n.isNaN
        case let .string(s): return !s.isEmpty
        case .array, .object: return true
        }
    }

    static func parse(_ text: String) throws -> JSON {
        var p = JSONParser(Array(text.utf8))
        let v = try p.value()
        p.skipSpace()
        guard p.atEnd else { throw JSONError.invalid }
        return v
    }

    /// Igual que JSON.stringify sin sangría.
    func stringify() -> String {
        var out = ""
        write(to: &out)
        return out
    }

    private func write(to out: inout String) {
        switch self {
        case .null: out += "null"
        case let .bool(b): out += b ? "true" : "false"
        case let .number(n): out += n.isFinite ? JSON.format(n) : "null"
        case let .string(s): JSON.quote(s, into: &out)
        case let .array(items):
            out += "["
            for (i, v) in items.enumerated() {
                if i > 0 { out += "," }
                v.write(to: &out)
            }
            out += "]"
        case let .object(pairs):
            out += "{"
            for (i, (k, v)) in pairs.enumerated() {
                if i > 0 { out += "," }
                JSON.quote(k, into: &out)
                out += ":"
                v.write(to: &out)
            }
            out += "}"
        }
    }

    static func format(_ n: Double) -> String {
        if n == n.rounded(), abs(n) < 1e15 { return String(Int64(n)) }
        return String(n)
    }

    private static func quote(_ s: String, into out: inout String) {
        out += "\""
        for u in s.unicodeScalars {
            switch u {
            case "\"": out += "\\\""
            case "\\": out += "\\\\"
            case "\n": out += "\\n"
            case "\r": out += "\\r"
            case "\t": out += "\\t"
            case "\u{08}": out += "\\b"
            case "\u{0C}": out += "\\f"
            default:
                if u.value < 0x20 {
                    out += String(format: "\\u%04x", u.value)
                } else {
                    out.unicodeScalars.append(u)
                }
            }
        }
        out += "\""
    }
}

enum JSONError: Error { case invalid }

private struct JSONParser {
    let b: [UInt8]
    var i = 0

    init(_ bytes: [UInt8]) { b = bytes }

    var atEnd: Bool { i >= b.count }

    mutating func skipSpace() {
        while i < b.count, [0x20, 0x0A, 0x0D, 0x09].contains(b[i]) { i += 1 }
    }

    mutating func value() throws -> JSON {
        skipSpace()
        guard i < b.count else { throw JSONError.invalid }
        switch b[i] {
        case UInt8(ascii: "{"): return try object()
        case UInt8(ascii: "["): return try array()
        case UInt8(ascii: "\""): return .string(try string())
        case UInt8(ascii: "t"): try literal("true"); return .bool(true)
        case UInt8(ascii: "f"): try literal("false"); return .bool(false)
        case UInt8(ascii: "n"): try literal("null"); return .null
        default: return try number()
        }
    }

    mutating func literal(_ word: String) throws {
        let w = Array(word.utf8)
        guard i + w.count <= b.count, Array(b[i..<i + w.count]) == w else { throw JSONError.invalid }
        i += w.count
    }

    mutating func expect(_ c: Character) throws {
        skipSpace()
        guard i < b.count, b[i] == c.asciiValue else { throw JSONError.invalid }
        i += 1
    }

    mutating func peek(_ c: Character) -> Bool {
        skipSpace()
        return i < b.count && b[i] == c.asciiValue
    }

    mutating func object() throws -> JSON {
        try expect("{")
        var pairs: [(String, JSON)] = []
        if peek("}") { i += 1; return .object(pairs) }
        repeat {
            skipSpace()
            let key = try string()
            try expect(":")
            let v = try value()
            // Como JSON.parse: una clave repetida se queda en su sitio con el último valor.
            if let at = pairs.firstIndex(where: { $0.0 == key }) { pairs[at].1 = v } else { pairs.append((key, v)) }
        } while try more("}")
        return .object(pairs)
    }

    mutating func array() throws -> JSON {
        try expect("[")
        var items: [JSON] = []
        if peek("]") { i += 1; return .array(items) }
        repeat { items.append(try value()) } while try more("]")
        return .array(items)
    }

    /// Tras un elemento: true si sigue una coma, false si cierra.
    mutating func more(_ close: Character) throws -> Bool {
        if peek(",") { i += 1; return true }
        try expect(close)
        return false
    }

    mutating func string() throws -> String {
        guard i < b.count, b[i] == UInt8(ascii: "\"") else { throw JSONError.invalid }
        i += 1
        var bytes: [UInt8] = []
        var units: [UInt16] = []
        func flushUnits() {
            bytes += Array(String(decoding: units, as: UTF16.self).utf8)
            units.removeAll()
        }
        while i < b.count {
            let c = b[i]
            i += 1
            if c == UInt8(ascii: "\"") {
                flushUnits()
                return String(decoding: bytes, as: UTF8.self)
            }
            if c < 0x20 { throw JSONError.invalid }
            guard c == UInt8(ascii: "\\") else { flushUnits(); bytes.append(c); continue }
            guard i < b.count else { throw JSONError.invalid }
            let e = b[i]
            i += 1
            if e == UInt8(ascii: "u") {
                guard i + 4 <= b.count, let u = UInt16(String(decoding: b[i..<i + 4], as: UTF8.self), radix: 16)
                else { throw JSONError.invalid }
                i += 4
                units.append(u)
                continue
            }
            flushUnits()
            switch e {
            case UInt8(ascii: "\""), UInt8(ascii: "\\"), UInt8(ascii: "/"): bytes.append(e)
            case UInt8(ascii: "n"): bytes.append(0x0A)
            case UInt8(ascii: "r"): bytes.append(0x0D)
            case UInt8(ascii: "t"): bytes.append(0x09)
            case UInt8(ascii: "b"): bytes.append(0x08)
            case UInt8(ascii: "f"): bytes.append(0x0C)
            default: throw JSONError.invalid
            }
        }
        throw JSONError.invalid
    }

    mutating func number() throws -> JSON {
        let start = i
        while i < b.count, "+-0123456789.eE".utf8.contains(b[i]) { i += 1 }
        guard i > start, let n = Double(String(decoding: b[start..<i], as: UTF8.self)) else {
            throw JSONError.invalid
        }
        return .number(n)
    }
}
