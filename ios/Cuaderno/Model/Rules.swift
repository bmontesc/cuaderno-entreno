import Foundation

/// rules.json: los umbrales del motor de reglas. Sin IA: lo decide la app con estos números.
struct Rules: Codable, Equatable {
    var version: Int?
    var defaultVariant: String?
    var variantRules: [VariantRule] = []
    var insights: InsightRules?

    struct VariantRule: Codable, Equatable {
        var id: String
        var when: Condition
        /// Solo para estos tipos de sesión (vacío = todos).
        var types: [SessionType]?
        /// Variantes por orden de preferencia: se usa la primera que tenga la sesión.
        var variants: [String]
        /// Una línea para explicar el cambio. Admite {dolor}, {zona}, {energia}, {sueno}, {motivacion}.
        var why: String
    }

    struct Condition: Codable, Equatable {
        var painZone: String?
        var painAtLeast: Int?
        var energyAtMost: Int?
        var sleepAtMost: Int?
        var motivationAtMost: Int?
        var period: Bool?
        var wantsBike: Bool?
    }

    struct InsightRules: Codable, Equatable {
        var weeklyKmRampMax: Double?
        var easyRunZoneCeiling: Int?
        var streakMinWeeks: Int?
        var lowSleepAtMost: Int?
        var lowSleepDays: Int?
    }
}
