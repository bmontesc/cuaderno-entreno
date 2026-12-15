import Foundation

/// plan/AAAA-Www.json: la semana que escribe el coach.
struct WeekPlan: Codable, Equatable {
    var week: String
    var start: String
    var updatedAt: String?
    var note: String?
    var days: [PlanDay]

    func day(_ date: String) -> PlanDay? { days.first { $0.date == date } }
}

struct PlanDay: Codable, Equatable {
    var date: String
    var sessions: [PlanSession]
}

enum SessionType: String, Codable, CaseIterable {
    case strength, run, bike, mobility, rest

    var name: String {
        switch self {
        case .strength: "Fuerza"
        case .run: "Carrera"
        case .bike: "Bici"
        case .mobility: "Movilidad"
        case .rest: "Descanso"
        }
    }

    var symbol: String {
        switch self {
        case .strength: "dumbbell"
        case .run: "figure.run"
        case .bike: "bicycle"
        case .mobility: "figure.cooldown"
        case .rest: "moon.zzz"
        }
    }
}

/// Una sesión del plan, con variantes por motivo (normal, suave, rodilla, bici…).
struct PlanSession: Codable, Equatable, Identifiable {
    var id: String
    var type: SessionType
    var title: String
    /// Por qué el coach pone esta sesión.
    var reason: String?
    var variants: [String: Variant]

    /// "normal" primero y el resto en orden alfabético.
    var variantKeys: [String] {
        variants.keys.sorted { a, b in a == "normal" ? true : b == "normal" ? false : a < b }
    }
}

struct Variant: Codable, Equatable {
    var title: String?
    /// Por qué existe esta variante ("sin impacto para la rodilla").
    var reason: String?
    /// Cambia el tipo de sesión (por ejemplo, carrera → bici).
    var type: SessionType?
    /// Rutina de library/templates.json.
    var template: String?
    var blocks: [Block]?
    /// Cambia un ejercicio por otro: {"bulgara": "step-up"}.
    var replace: [String: String]?
    /// Multiplica las series (0,67 = de 3 a 2) y la carga (0,9 = 10 % menos).
    var setsFactor: Double?
    var loadFactor: Double?
    var target: Target?
    var stretches: [Stretch]?
}

/// Un bloque: un ejercicio suelto, una superserie o un circuito.
struct Block: Codable, Equatable {
    var label: String?
    var rest: Int?
    var rounds: Int?
    var items: [Prescription]
}

/// Un ejercicio prescrito. Lo que pone aquí es lo que sale en gris.
struct Prescription: Codable, Equatable {
    var exercise: String
    var name: String?
    var sets: Int
    var reps: String?
    var load: String?
    var rest: Int?
    var note: String?
    /// Comentario del coach para este ejercicio.
    var coach: String?
}

/// Objetivo de una carrera o salida en bici.
struct Target: Codable, Equatable {
    var minutes: Int?
    var km: Double?
    var zone: Int?
    var description: String?
    var intervals: [Interval]?

    struct Interval: Codable, Equatable {
        var repeatCount: Int?
        var work: String
        var zone: Int?
        var recover: String?

        private enum CodingKeys: String, CodingKey {
            case repeatCount = "repeat", work, zone, recover
        }
    }
}

struct Stretch: Codable, Equatable {
    var name: String
    var how: String?
    var seconds: Int
    var sides: Int?
}
