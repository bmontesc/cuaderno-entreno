import Foundation

/// profile.json: quién entrena. Lo rellena la app la primera vez y lo puede leer el coach.
struct Profile: Codable, Equatable {
    var name = ""
    var sex: String?
    var birthYear: Int?
    var heightCm: Double?
    var weightKg: Double?
    var hrMax: Int?
    var hrRest: Int?
    var hrZones: [HRZone]?
    var equipment: [String]?
    var injuries: [Injury]?
    var notes: String?
    var updatedAt: String?

    struct HRZone: Codable, Equatable {
        var zone: Int
        var name: String?
        var min: Int
        var max: Int
    }

    struct Injury: Codable, Equatable {
        var area: String
        var note: String?
    }

    /// Zonas por reserva de frecuencia cardiaca (Karvonen): 50-60-70-80-90-100 %.
    static func zones(hrMax: Int, hrRest: Int) -> [HRZone] {
        let names = ["Recuperación", "Aeróbico suave", "Tempo", "Umbral", "Máximo"]
        let bound = { (p: Double) in Int((Double(hrRest) + p * Double(hrMax - hrRest)).rounded()) }
        return (0..<5).map { i in
            HRZone(zone: i + 1, name: names[i], min: bound(0.5 + Double(i) * 0.1), max: bound(0.6 + Double(i) * 0.1))
        }
    }

    func zone(forHR hr: Int) -> Int? { hrZones?.last { hr >= $0.min }?.zone }
}
