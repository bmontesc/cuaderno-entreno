import Foundation

/// library/exercises.json: el catálogo de ejercicios.
struct ExerciseLibrary: Codable, Equatable {
    var exercises: [Exercise] = []

    func exercise(_ id: String) -> Exercise? { exercises.first { $0.id == id } }
}

struct Exercise: Codable, Equatable, Identifiable {
    var id: String
    var name: String
    var short: String?
    /// Unidad de la carga ("kg", "goma kg"); nil si no lleva carga.
    var load: String?
    /// Qué se cuenta ("reps", "seg", "reps/pierna").
    var count: String?
    var category: String?
    var note: String?
}

/// library/templates.json: rutinas fijas (A, B, C…) que el plan puede reutilizar.
struct TemplateLibrary: Codable, Equatable {
    var templates: [Template] = []

    func template(_ id: String) -> Template? { templates.first { $0.id == id } }
}

struct Template: Codable, Equatable, Identifiable {
    var id: String
    var title: String?
    var blocks: [Block]
}
