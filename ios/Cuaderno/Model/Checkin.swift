import Foundation

/// log/checkins/AAAA-MM-DD.json: cómo llegas hoy. De aquí sale la variante de la sesión.
struct Checkin: Codable, Equatable {
    var date: String
    var energy: Int = 3
    var sleep: Int = 3
    var period = false
    var pain: [Pain] = []
    var motivation: Int = 3
    var wantsBike = false
    var note = ""
    var updatedAt: String?

    struct Pain: Codable, Equatable {
        var zone: String
        var level: Int
    }

    var worstPain: Pain? { pain.max { $0.level < $1.level } }
}

/// Una nota libre para el coach: log/notes/AAAA-MM-DDTHH-MM.md.
struct CoachNote: Equatable, Identifiable {
    var id: String
    var text: String
}
