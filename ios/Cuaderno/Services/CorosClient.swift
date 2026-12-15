import CryptoKit
import Foundation

/// Lee las actividades de COROS Training Hub (API no oficial, solo lectura).
/// Puede dejar de funcionar si COROS cambia su web. Nunca se registra el token ni la contraseña.
struct CorosClient {
    enum Region: String, CaseIterable {
        case eu, us
        var host: URL { URL(string: self == .eu ? "https://teameuapi.coros.com" : "https://teamapi.coros.com")! }
        var name: String { self == .eu ? "Europa" : "EE. UU." }
    }

    enum Failure: LocalizedError, Equatable {
        case login(String)
        case server(String)
        case unreadable

        var errorDescription: String? {
            switch self {
            case let .login(msg): "COROS no acepta el correo o la contraseña (\(msg))."
            case let .server(msg): "COROS ha respondido con un error (\(msg))."
            case .unreadable: "No se entiende la respuesta de COROS. Puede que haya cambiado su web."
            }
        }
    }

    struct Auth { var token: String; var userId: String }

    static let userAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 "
        + "(KHTML, like Gecko) Chrome/145.0.0.0 Safari/537.36"

    var region: Region = .eu
    var session: URLSession = .shared

    func login(email: String, password: String) async throws -> Auth {
        var request = URLRequest(url: region.host.appendingPathComponent("account/login"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "account": email, "accountType": 2, "pwd": Self.md5(password),
        ])
        let body = try await send(request)
        guard body["result"] as? String == "0000" else { throw Failure.login(Self.message(body)) }
        guard let data = body["data"] as? [String: Any], let token = data["accessToken"] as? String,
              let user = data["userId"]
        else { throw Failure.unreadable }
        return Auth(token: token, userId: "\(user)")
    }

    /// Actividades entre dos días (incluidos), página a página.
    func activities(_ auth: Auth, from: Date, to: Date, maxPages: Int = 4) async throws -> [Activity] {
        var all: [Activity] = []
        for page in 1...maxPages {
            var url = URLComponents(url: region.host.appendingPathComponent("activity/query"),
                                    resolvingAgainstBaseURL: false)!
            url.queryItems = [
                URLQueryItem(name: "startDay", value: Self.day(from)), URLQueryItem(name: "endDay", value: Self.day(to)),
                URLQueryItem(name: "pageNumber", value: "\(page)"), URLQueryItem(name: "size", value: "50"),
            ]
            let body = try await send(authorized(URLRequest(url: url.url!), auth, json: true))
            guard body["result"] as? String == "0000" else { throw Failure.server(Self.message(body)) }
            let data = body["data"] as? [String: Any]
            let items = (data?["dataList"] ?? data?["list"]) as? [[String: Any]] ?? []
            all += items.compactMap(CorosParser.activity)
            if items.count < 50 { break }
        }
        return all
    }

    /// Detalle de una actividad: parciales, zonas y recorrido.
    func detail(_ auth: Auth, _ a: Activity) async throws -> ActivityDetail {
        var request = URLRequest(url: region.host.appendingPathComponent("activity/detail/query"))
        request.httpMethod = "POST"
        var form = URLComponents()
        form.queryItems = [URLQueryItem(name: "labelId", value: a.id), URLQueryItem(name: "userId", value: auth.userId),
                           URLQueryItem(name: "sportType", value: "\(a.sportType ?? 0)")]
        request.httpBody = Data((form.percentEncodedQuery ?? "").utf8)
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let body = try await send(authorized(request, auth, json: false))
        guard body["result"] as? String == "0000" else { throw Failure.server(Self.message(body)) }
        return CorosParser.detail(body["data"] as? [String: Any] ?? [:], activity: a)
    }

    private func authorized(_ r: URLRequest, _ auth: Auth, json: Bool) -> URLRequest {
        var r = r
        if json { r.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        r.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
        r.setValue(auth.token, forHTTPHeaderField: "accessToken")
        r.setValue(#"{"userId":"\#(auth.userId)"}"#, forHTTPHeaderField: "yfheader")
        return r
    }

    private func send(_ request: URLRequest) async throws -> [String: Any] {
        let (data, _) = try await session.data(for: request)
        guard let body = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw Failure.unreadable
        }
        return body
    }

    private static func message(_ body: [String: Any]) -> String {
        "\(body["message"] as? String ?? "sin mensaje"), código \(body["result"].map { "\($0)" } ?? "?")"
    }

    static func md5(_ text: String) -> String {
        Insecure.MD5.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    static func day(_ date: Date) -> String { Format.iso(date).replacingOccurrences(of: "-", with: "") }
}
