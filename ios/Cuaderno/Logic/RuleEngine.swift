import Foundation

/// Elige la variante de la sesión con el check-in y rules.json. Sin IA: primera regla que se cumple.
enum RuleEngine {
    struct Choice: Equatable {
        var variant: String
        var why: String
        /// La regla que decidió (nil si no se cumplió ninguna).
        var rule: String?
    }

    static func choose(_ session: PlanSession, checkin: Checkin?, rules: Rules) -> Choice {
        let fallback = session.variants[rules.defaultVariant ?? "normal"] != nil
            ? rules.defaultVariant ?? "normal" : session.variantKeys.first ?? "normal"
        guard let checkin else {
            return Choice(variant: fallback, why: "Sin check-in de hoy: toca la versión \(fallback).", rule: nil)
        }
        for rule in rules.variantRules where applies(rule, to: session.type) && matches(rule.when, checkin) {
            guard let variant = rule.variants.first(where: { session.variants[$0] != nil }) else { continue }
            return Choice(variant: variant, why: fill(rule.why, checkin), rule: rule.id)
        }
        return Choice(variant: fallback, why: "Todo en orden: toca la versión \(fallback).", rule: nil)
    }

    private static func applies(_ rule: Rules.VariantRule, to type: SessionType) -> Bool {
        guard let types = rule.types, !types.isEmpty else { return true }
        return types.contains(type)
    }

    static func matches(_ c: Rules.Condition, _ k: Checkin) -> Bool {
        if let min = c.painAtLeast {
            let pains = k.pain.filter { c.painZone == nil || $0.zone.lowercased() == c.painZone!.lowercased() }
            guard pains.contains(where: { $0.level >= min }) else { return false }
        } else if let zone = c.painZone, !k.pain.contains(where: { $0.zone.lowercased() == zone.lowercased() }) {
            return false
        }
        if let max = c.energyAtMost, k.energy > max { return false }
        if let max = c.sleepAtMost, k.sleep > max { return false }
        if let max = c.motivationAtMost, k.motivation > max { return false }
        if let p = c.period, k.period != p { return false }
        if let b = c.wantsBike, k.wantsBike != b { return false }
        return true
    }

    private static func fill(_ text: String, _ k: Checkin) -> String {
        let pain = k.worstPain
        return text
            .replacingOccurrences(of: "{dolor}", with: pain.map { "\($0.level)" } ?? "0")
            .replacingOccurrences(of: "{zona}", with: pain?.zone ?? "")
            .replacingOccurrences(of: "{energia}", with: "\(k.energy)")
            .replacingOccurrences(of: "{sueno}", with: "\(k.sleep)")
            .replacingOccurrences(of: "{motivacion}", with: "\(k.motivation)")
    }
}
