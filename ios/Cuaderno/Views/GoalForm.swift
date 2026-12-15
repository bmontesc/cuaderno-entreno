import SwiftUI

/// Editar un objetivo sin coach: campos según el tipo.
struct GoalForm: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var goal: Goal
    var isNew: Bool
    @State private var time = ""
    @State private var newMilestone = ""
    @State private var error = ""

    static let categories: [(Goal.Category, String)] = [
        (.run, "Carrera"), (.strength, "Fuerza"), (.skill, "Habilidad (hitos)"),
        (.consistency, "Constancia"), (.bike, "Bici"), (.other, "Otro"),
    ]

    var body: some View {
        Form {
            Section {
                TextField("Título", text: $goal.title)
                Picker("Tipo", selection: $goal.category) {
                    ForEach(Self.categories, id: \.0) { Text($0.1).tag($0.0) }
                }
                Picker("Estado", selection: Binding(get: { goal.status ?? "active" }, set: { goal.status = $0 })) {
                    Text("Activo").tag("active")
                    Text("En pausa").tag("paused")
                    Text("Conseguido").tag("done")
                }
                Stepper("Prioridad: \(goal.priority ?? 1)", value: Binding(get: { goal.priority ?? 1 }, set: { goal.priority = $0 }),
                        in: 1...10)
                Toggle("Con fecha límite", isOn: Binding(get: { goal.deadline != nil },
                                                         set: { goal.deadline = $0 ? Format.addDays(model.today, 90) : nil }))
                if goal.deadline != nil {
                    DatePicker("Fecha", selection: Binding(get: { Format.day(goal.deadline!) ?? Date() },
                                                           set: { goal.deadline = Format.iso($0) }),
                               displayedComponents: .date)
                }
            }
            specific
            Section {
                Button("Guardar") { save() }.disabled(goal.title.isEmpty)
                if !error.isEmpty { Text(error).foregroundStyle(Theme.warn) }
            }
        }
        .onAppear { if let t = goal.target, goal.category == .run { time = Format.duration(Int(t)) } }
    }

    @ViewBuilder
    private var specific: some View {
        switch goal.category {
        case .run:
            Section("Carrera") {
                number("Distancia (km)", $goal.distanceKm)
                LabeledContent("Tiempo objetivo") {
                    TextField("55:00", text: $time).keyboardType(.numbersAndPunctuation).multilineTextAlignment(.trailing)
                }
                number("Tirada larga necesaria (km)", $goal.longRunKm)
            }
        case .strength:
            Section("Fuerza") {
                Picker("Medida", selection: Binding(get: { goal.metric ?? "e1rm" }, set: { goal.metric = $0 })) {
                    Text("1RM estimado").tag("e1rm")
                    Text("Repes con una carga").tag("reps_at_load")
                }
                if goal.metric == "reps_at_load" { number("Carga (kg)", $goal.load) }
                number(goal.metric == "reps_at_load" ? "Repes objetivo" : "Objetivo (kg)", $goal.target)
            }
            exercisePicker
        case .skill:
            Section("Hitos (de más fácil a más difícil)") {
                ForEach(Array((goal.milestones ?? []).enumerated()), id: \.offset) { i, m in
                    Toggle(m.title, isOn: Binding(get: { goal.milestones?[i].done == true },
                                                  set: { goal.milestones?[i].done = $0 }))
                }
                .onDelete { goal.milestones?.remove(atOffsets: $0) }
                HStack {
                    TextField("Nuevo hito", text: $newMilestone)
                    Button("Añadir") {
                        goal.milestones = (goal.milestones ?? []) + [Goal.Milestone(
                            id: "hito-\((goal.milestones ?? []).count + 1)", title: newMilestone)]
                        newMilestone = ""
                    }
                    .disabled(newMilestone.isEmpty)
                }
            }
            exercisePicker
        case .consistency:
            Section("Constancia") { number("Sesiones por semana", $goal.target) }
        case .bike:
            Section("Bici") { number("Minutos por semana", $goal.target) }
        case .other:
            Section("Notas") { TextField("Cómo se mide", text: Binding(get: { goal.notes ?? "" }, set: { goal.notes = $0 }), axis: .vertical) }
        }
    }

    private var exercisePicker: some View {
        Section("Ejercicios") {
            ForEach(model.data.library.exercises) { ex in
                let on = goal.exercises?.contains(ex.id) == true
                Button { toggle(ex.id) } label: {
                    HStack {
                        Text(ex.name).foregroundStyle(Theme.ink)
                        Spacer()
                        if on { Image(systemName: "checkmark") }
                    }
                }
            }
        }
    }

    private func toggle(_ id: String) {
        var list = goal.exercises ?? []
        if let i = list.firstIndex(of: id) { list.remove(at: i) } else { list.append(id) }
        goal.exercises = list
    }

    private func number(_ label: String, _ value: Binding<Double?>) -> some View {
        LabeledContent(label) {
            TextField("", value: value, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
        }
    }

    /// Cada tipo lleva su métrica y su unidad, para que la app sepa dibujar el progreso.
    private func save() {
        var g = goal
        switch g.category {
        case .run:
            g.metric = "race_time"
            g.unit = "s"
            let min = Format.minutes(time)
            g.target = min.isFinite && min > 0 ? (min * 60).rounded() : nil
            g.activity = Goal.ActivityFilter(sport: "run")
        case .strength:
            g.metric = g.metric ?? "e1rm"
            g.unit = g.metric == "reps_at_load" ? "reps" : "kg"
        case .skill: g.metric = "milestones"
        case .consistency: g.metric = "sessions_per_week"; g.unit = "sesiones"
        case .bike: g.metric = "weekly_minutes"; g.unit = "min"
        case .other: break
        }
        var goals = model.data.goals
        if let i = goals.firstIndex(where: { $0.id == g.id }) { goals[i] = g } else { goals.append(g) }
        do {
            try model.saveGoals(goals)
            dismiss()
        } catch {
            self.error = "No se pudo guardar: \(error.localizedDescription)"
        }
    }
}
