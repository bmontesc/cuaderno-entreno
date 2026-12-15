import Foundation

/// coros/activities.json: actividades descargadas del reloj, para la app y para el coach.
struct ActivityFile: Codable, Equatable {
    var activities: [Activity] = []
    var updatedAt: String?
}

struct Activity: Codable, Equatable, Identifiable {
    enum Sport: String, Codable { case run, bike, strength, other }

    var id: String
    var sport: Sport
    var sportType: Int?
    var name: String?
    /// Inicio (ISO 8601) y día local.
    var start: String
    var date: String
    var seconds: Int
    var distanceKm: Double?
    var avgHR: Int?
    var maxHR: Int?
    var elevationGain: Double?
    var trainingLoad: Double?

    /// Segundos por km.
    var pace: Double? {
        guard let km = distanceKm, km > 0, seconds > 0 else { return nil }
        return Double(seconds) / km
    }

    var symbol: String {
        switch sport {
        case .run: "figure.run"
        case .bike: "bicycle"
        case .strength: "dumbbell"
        case .other: "figure.mixed.cardio"
        }
    }

    var title: String { name?.isEmpty == false ? name! : Self.defaultTitle(sport) }

    static func defaultTitle(_ sport: Sport) -> String {
        switch sport {
        case .run: "Carrera"
        case .bike: "Bici"
        case .strength: "Fuerza"
        case .other: "Actividad"
        }
    }
}

/// coros/activities/<id>.json: parciales, tiempo en zonas y recorrido GPS.
struct ActivityDetail: Codable, Equatable {
    var id: String
    var splits: [Split] = []
    var zones: [ZoneTime] = []
    /// Puntos [latitud, longitud].
    var track: [[Double]] = []
    var fetchedAt: String?

    struct Split: Codable, Equatable, Identifiable {
        var id: Int { index }
        var index: Int
        var meters: Double
        var seconds: Double
        var avgHR: Int?

        var pace: Double? { meters > 0 ? seconds / (meters / 1000) : nil }
    }

    struct ZoneTime: Codable, Equatable, Identifiable {
        var id: Int { zone }
        var zone: Int
        var seconds: Double
    }
}

/// Lo que grabó el reloj, guardado en el entreno apuntado.
struct WatchData: Codable, Equatable {
    var source: String
    var id: String
    var seconds: Int
    var avgHR: Int?
    var maxHR: Int?
    var distanceKm: Double?

    /// "Reloj: 52 min · FC media 142".
    var text: String {
        var t = "Reloj: \(Int((Double(seconds) / 60).rounded())) min"
        if let km = distanceKm, km > 0 { t += " · \(Format.decimal(km)) km" }
        if let hr = avgHR { t += " · FC media \(hr)" }
        return t
    }
}
