import Testing
@testable import Cuaderno

struct RuleEngineTests {
    let d = Fixtures.data

    private func choose(_ id: String, _ change: (inout Checkin) -> Void) -> RuleEngine.Choice {
        var k = Checkin(date: Fixtures.today, energy: 4, sleep: 4, motivation: 4)
        change(&k)
        return RuleEngine.choose(Fixtures.session(id, in: d), checkin: k, rules: d.rules)
    }

    @Test func kneePainPicksKneeVariant() {
        let c = choose("w51-lun-a") { $0.pain = [.init(zone: "rodilla", level: 3)] }
        #expect(c.variant == "rodilla")
        #expect(c.why == "Rodilla con dolor 3/10: versión que cuida la rodilla.")
    }

    @Test func mildKneePainKeepsNormal() {
        #expect(choose("w51-lun-a") { $0.pain = [.init(zone: "rodilla", level: 2)] }.variant == "normal")
    }

    @Test func periodOrLowEnergyOrPoorSleepIsGentle() {
        #expect(choose("w51-lun-a") { $0.period = true }.variant == "suave")
        let low = choose("w51-lun-a") { $0.energy = 2 }
        #expect(low.variant == "suave")
        #expect(low.why == "Energía baja (2/5): versión suave.")
        #expect(choose("w51-lun-a") { $0.sleep = 1 }.variant == "suave")
    }

    @Test func bikeOnlyChangesRuns() {
        #expect(choose("w51-mar-rodaje") { $0.wantsBike = true }.variant == "bici")
        #expect(choose("w51-lun-a") { $0.wantsBike = true }.variant == "normal")
    }

    @Test func firstMatchingRuleWins() {
        let c = choose("w51-mar-rodaje") { $0.pain = [.init(zone: "rodilla", level: 6)]; $0.wantsBike = true }
        #expect(c.variant == "rodilla")
    }

    @Test func noCheckinMeansNormal() {
        let c = RuleEngine.choose(Fixtures.session("w51-lun-a", in: d), checkin: nil, rules: d.rules)
        #expect(c.variant == "normal")
        #expect(c.rule == nil)
    }

    @Test func missingVariantFallsThroughToNextPreference() {
        // La regla "regla" prefiere la variante "regla"; si la sesión no la tiene, usa "suave".
        #expect(choose("w51-dom-tirada") { $0.period = true }.variant == "suave")
    }
}
