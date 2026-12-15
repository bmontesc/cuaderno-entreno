import Foundation

/// Lo que se hace hoy, ya resuelto: plantilla + cambios de la variante + datos del catálogo.
struct ResolvedSession: Equatable {
    var plan: PlanSession
    var variantKey: String
    var type: SessionType
    var title: String
    var reason: String?
    var blocks: [ResolvedBlock]
    var target: Target?
    var stretches: [Stretch]
}

struct ResolvedBlock: Equatable {
    var label: String?
    var rest: Int
    var items: [ResolvedItem]
}

struct ResolvedItem: Equatable, Identifiable {
    var id: String { exercise.id }
    var exercise: LoggedExercise
    var sets: Int
    var reps: String?
    var load: String?
    var note: String?
    var coach: String?

    var fields: [Field] { exercise.load != nil ? [.load, .count] : [.count] }

    /// Lo que se apunta en gris según el plan.
    func prescribed(_ field: Field) -> String? { field == .load ? load : reps }
}

enum SessionBuilder {
    static func resolve(_ plan: PlanSession, variant key: String,
                        library: ExerciseLibrary, templates: TemplateLibrary) -> ResolvedSession {
        let v = plan.variants[key] ?? plan.variants["normal"] ?? Variant()
        let base = v.blocks ?? v.template.flatMap { templates.template($0)?.blocks } ?? []
        let blocks = base.map { block in
            ResolvedBlock(label: block.label, rest: block.rest ?? 0,
                          items: block.items.map { item($0, variant: v, library: library) })
        }
        let type = v.type ?? plan.type
        var title = v.title ?? plan.title
        if v.title == nil, type != plan.type { title = type.name }
        return ResolvedSession(plan: plan, variantKey: key, type: type, title: title, reason: v.reason,
                               blocks: blocks, target: v.target, stretches: v.stretches ?? [])
    }

    private static func item(_ rx: Prescription, variant v: Variant, library: ExerciseLibrary) -> ResolvedItem {
        let id = v.replace?[rx.exercise] ?? rx.exercise
        let swapped = id != rx.exercise
        let ex = library.exercise(id)
        let info = LoggedExercise(id: id, name: ex?.short ?? ex?.name ?? (swapped ? id : rx.name ?? id),
                                  load: ex?.load ?? (rx.load != nil ? "kg" : nil), count: ex?.count ?? "reps")
        let sets = max(1, Int((Double(rx.sets) * (v.setsFactor ?? 1)).rounded()))
        // Si se cambia el ejercicio, la carga prescrita del original no sirve.
        let load = swapped ? nil : rx.load.map { scale($0, v.loadFactor) }
        return ResolvedItem(exercise: info, sets: sets, reps: rx.reps, load: load,
                            note: ex?.note ?? rx.note, coach: rx.coach)
    }

    /// "60" × 0,9 → "54"; redondea a medio kilo.
    static func scale(_ load: String, _ factor: Double?) -> String {
        guard let factor, factor != 1, let n = Format.number(load) else { return load }
        return Format.decimal((n * factor * 2).rounded() / 2, digits: 1)
    }

    /// Nombre completo para la cabecera de la tarjeta.
    static func fullName(_ id: String, library: ExerciseLibrary, fallback: String) -> String {
        library.exercise(id)?.name ?? fallback
    }
}
