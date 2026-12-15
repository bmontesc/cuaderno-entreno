import Foundation

/// La rutina que escribe Ester en `const PLAN = {...}` de index.html.
struct Plan: Decodable, Equatable {
    var updated: String?
    var coachNote: String?
    var stretchIntro: String?
    var days: [Day]
    var stretches: [Stretch]?
    var week: [WeekItem]?
    var sections: [PlanSection]?

    var allItems: [Item] { days.flatMap { $0.blocks.flatMap(\.items) } }

    /// Como `Object.fromEntries(allItems().map(...))`: si un id se repite, gana el último.
    var itemsById: [String: Item] {
        Dictionary(allItems.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
    }

    func day(_ id: String?) -> Day? { days.first { $0.id == id } }
}

struct Day: Decodable, Equatable, Identifiable {
    var id: String
    var name: String
    var title: String?
    var intro: String?
    var optional: Bool?
    var blocks: [Block]
}

struct Block: Decodable, Equatable {
    var label: String?
    var rest: Int?
    var items: [Item]
}

struct Item: Decodable, Equatable, Identifiable {
    var id: String
    var name: String
    var short: String?
    var target: String?
    var sets: Int
    var reps: String?
    /// Unidad de la carga ("kg", "goma kg"…); nil si el ejercicio no lleva carga.
    var load: String?
    /// Unidad de lo que se cuenta ("reps", "seg"…).
    var count: String?
    var loadHint: String?
    var note: String?
    var rec: Rec?
    var fmt: String?

    var isRun: Bool { fmt == "run" }
    var fields: [Field] { load != nil ? [.load, .count] : [.count] }
}

/// La propuesta de Ester para hoy: lo que sale en gris.
struct Rec: Decodable, Equatable {
    var load: String?
    var count: String?

    subscript(field: Field) -> String? { field == .load ? load : count }
}

enum Field: String, CaseIterable { case load, count }

struct Stretch: Decodable, Equatable {
    var name: String
    var how: String?
    var seconds: Int
    var sides: Int?
}

struct WeekItem: Decodable, Equatable {
    var when: String
    var what: String
}

struct PlanSection: Decodable, Equatable {
    var title: String
    var items: [String]
}
