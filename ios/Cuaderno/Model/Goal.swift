import Foundation

/// goals.json: los objetivos. Los escribe el coach o la app (Ajustes → Objetivos).
struct GoalsFile: Codable, Equatable {
    var goals: [Goal] = []
}

struct Goal: Codable, Equatable, Identifiable {
    enum Category: String, Codable, CaseIterable {
        case run, strength, skill, consistency, bike, other
    }

    var id: String
    var title: String
    var category: Category
    /// race_time, e1rm, reps_at_load, milestones, sessions_per_week, weekly_minutes, weekly_km…
    var metric: String?
    var target: Double?
    var unit: String?
    var deadline: String?
    /// Distancia de la carrera objetivo (metric race_time).
    var distanceKm: Double?
    /// Tirada larga que se quiere alcanzar antes de la carrera.
    var longRunKm: Double?
    /// Carga fija para metric reps_at_load.
    var load: Double?
    var exercises: [String]?
    var activity: ActivityFilter?
    var milestones: [Milestone]?
    var priority: Int?
    var status: String?
    var notes: String?

    var isActive: Bool { status == nil || status == "active" }

    struct ActivityFilter: Codable, Equatable {
        var sport: String?
        var minKm: Double?
    }

    struct Milestone: Codable, Equatable, Identifiable {
        var id: String
        var title: String
        var done: Bool?
        var rule: MilestoneRule?
    }

    /// Se da por conseguido si en un entreno hay `setsAtLeast` series que cumplen carga y repeticiones.
    struct MilestoneRule: Codable, Equatable {
        var exercise: String
        var loadAtMost: Double?
        var loadAtLeast: Double?
        var countAtLeast: Double?
        var setsAtLeast: Int?
    }
}
