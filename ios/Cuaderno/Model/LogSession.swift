import Foundation

/// log/sessions/<id>.json: un entreno hecho. Lo escribe la app; el coach lo lee.
struct LogSession: Codable, Equatable, Identifiable {
    var id: String
    var date: String
    var week: String?
    /// id de la sesión del plan (o "v0-B" si viene de la web antigua).
    var planSession: String?
    var type: SessionType
    var variant: String?
    var variantWhy: String?
    var title: String
    var exercises: [LoggedExercise] = []
    var distanceKm: Double?
    /// Tiempo como se escribe: "31:30" o "1:05:00".
    var time: String?
    var feel: Int?
    var notes: String?
    var startedAt: String?
    var finishedAt: String?
    var updatedAt: String?
    /// "app", "v0" (importado de la web) o "coros" (creado con una actividad del reloj).
    var source: String?
    /// Lo que grabó el reloj (COROS o Salud).
    var watch: WatchData?

    var isFinished: Bool { finishedAt != nil }
    /// Terminado o con algo apuntado: ya tiene su fecha y cuenta como hecho.
    var hasData: Bool { isFinished || !exercises.isEmpty }

    func exercise(_ id: String) -> LoggedExercise? { exercises.first { $0.id == id } }

    mutating func set(_ exerciseId: String, _ i: Int, _ field: Field, _ value: String, info: LoggedExercise) {
        update(exerciseId, i, info: info) { $0[field] = value }
    }

    mutating func setDone(_ exerciseId: String, _ i: Int, _ done: Bool, info: LoggedExercise) {
        update(exerciseId, i, info: info) { $0.done = done }
    }

    private mutating func update(_ id: String, _ i: Int, info: LoggedExercise, _ change: (inout Entry) -> Void) {
        var at = exercises.firstIndex { $0.id == id }
        if at == nil {
            exercises.append(info)
            at = exercises.count - 1
        }
        while exercises[at!].sets.count <= i { exercises[at!].sets.append(Entry()) }
        change(&exercises[at!].sets[i])
    }
}

struct LoggedExercise: Codable, Equatable, Identifiable {
    var id: String
    var name: String
    /// Unidades, copiadas del catálogo para que el registro se entienda solo.
    var load: String?
    var count: String?
    var sets: [Entry] = []
}
