import Testing
@testable import Cuaderno

struct SessionBuilderTests {
    let d = Fixtures.data

    private func resolve(_ id: String, _ v: String) -> ResolvedSession {
        SessionBuilder.resolve(Fixtures.session(id, in: d), variant: v, library: d.library, templates: d.templates)
    }

    @Test func normalUsesTemplate() {
        let r = resolve("w51-lun-a", "normal")
        #expect(r.blocks.count == 4)
        #expect(r.blocks[2].items.map(\.exercise.id) == ["bulgara", "gemelo"])
        #expect(r.blocks[2].label == "Superserie · 3 vueltas")
        let squat = r.blocks[1].items[0]
        #expect(squat.exercise.name == "Sentadilla")
        #expect(squat.exercise.load == "kg")
        #expect(squat.sets == 3 && squat.reps == "10" && squat.load == "40")
    }

    @Test func gentleCutsSetsAndLoad() {
        let r = resolve("w51-lun-a", "suave")
        #expect(r.blocks[0].items[0].sets == 3)
        #expect(r.blocks[1].items[0].sets == 2)
        #expect(r.blocks[1].items[0].load == "36")
        #expect(r.blocks[2].items[0].load == "7")
    }

    @Test func kneeVariantReplacesExercises() {
        let r = resolve("w51-lun-a", "rodilla")
        #expect(r.blocks[1].items[0].exercise.id == "puente-gluteo")
        #expect(r.blocks[1].items[0].load == nil)
        #expect(r.blocks[2].items[0].exercise.id == "step-up")
        #expect(r.reason?.contains("rodilla") == true)
    }

    @Test func bikeVariantChangesType() {
        let r = resolve("w51-mar-rodaje", "bici")
        #expect(r.type == .bike)
        #expect(r.title == "Bici")
        #expect(r.target?.minutes == 52)
    }

    @Test func loadScaling() {
        #expect(SessionBuilder.scale("57,5", 0.9) == "52")
        #expect(SessionBuilder.scale("7,5", 0.9) == "7")
        #expect(SessionBuilder.scale("12", nil) == "12")
    }
}
