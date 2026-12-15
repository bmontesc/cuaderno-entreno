import Foundation

/// La rutina vive en index.html de la web: Ester solo actualiza ese archivo.
/// Al abrir la app se descarga, se guarda una copia y, si no hay internet, se usa la última copia.
struct PlanLoader {
    static let webURL = URL(string: "https://bmontesc.github.io/cuaderno-entreno/")!

    var cacheURL: URL = Storage.directory.appendingPathComponent("plan.json")
    var bundledURL: URL? = Bundle.main.url(forResource: "plan", withExtension: "json")

    enum Failure: Error { case notFound, invalid }

    /// Saca el JSON de `const PLAN = {...};` de la página.
    static func extractPlanJSON(fromHTML html: String) throws -> String {
        guard let start = html.range(of: "const PLAN =") else { throw Failure.notFound }
        let rest = html[start.upperBound...]
        guard let open = rest.firstIndex(of: "{") else { throw Failure.notFound }
        var depth = 0, inString = false, escaped = false
        var i = open
        while i < rest.endIndex {
            let c = rest[i]
            if inString {
                if escaped { escaped = false } else if c == "\\" { escaped = true } else if c == "\"" { inString = false }
            } else if c == "\"" {
                inString = true
            } else if c == "{" {
                depth += 1
            } else if c == "}" {
                depth -= 1
                if depth == 0 { return String(rest[open...i]) }
            }
            i = rest.index(after: i)
        }
        throw Failure.notFound
    }

    static func decode(_ json: String) throws -> Plan {
        do {
            return try JSONDecoder().decode(Plan.self, from: Data(json.utf8))
        } catch {
            throw Failure.invalid
        }
    }

    /// Lo que hay sin internet: la última copia descargada o, si no, la que va dentro de la app.
    func local() -> Plan? {
        for url in [cacheURL, bundledURL].compactMap({ $0 }) {
            if let text = try? String(contentsOf: url, encoding: .utf8), let plan = try? Self.decode(text) {
                return plan
            }
        }
        return nil
    }

    /// Descarga la web, saca el PLAN y lo guarda para la próxima vez.
    func fetch() async throws -> Plan {
        var request = URLRequest(url: Self.webURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        let (data, _) = try await URLSession.shared.data(for: request)
        let json = try Self.extractPlanJSON(fromHTML: String(decoding: data, as: UTF8.self))
        let plan = try Self.decode(json)
        try? json.write(to: cacheURL, atomically: true, encoding: .utf8)
        return plan
    }
}
