import Foundation

/// log/changes/AAAA-Www.json: lo que la persona cambió del plan de esa semana (mover o saltar
/// sesiones).
/// Lo escribe la app; el plan del coach no se toca. Se aplica encima del plan al leerlo.
struct WeekChanges: Codable, Equatable {
    var week: String
    var updatedAt: String?
    /// Una entrada por sesión cambiada. Si una sesión vuelve a su día y no está saltada,
    /// desaparece.
    var sessions: [SessionChange] = []

    func change(_ id: String) -> SessionChange? { sessions.first { $0.id == id } }

    var isEmpty: Bool { sessions.isEmpty }
}

/// Cómo queda una sesión del plan después de los cambios de la persona.
struct SessionChange: Codable, Equatable, Identifiable {
    /// id de la sesión del plan.
    var id: String
    /// El día en que la puso el coach (para que el coach vea de dónde salió).
    var plannedDate: String
    /// El día al que se movió. Sin él, sigue en su día.
    var date: String?
    /// Saltada: no se va a hacer esta semana.
    var skipped: Bool?
    /// Por qué se saltó (opcional, lo escribe la persona para el coach).
    var reason: String?
    /// Cuándo se hizo el último cambio.
    var at: String

    var isSkipped: Bool { skipped == true }
    var isMoved: Bool { date != nil && date != plannedDate }
}
