import SwiftUI

/// Un ejercicio con una fila por serie: carga, repeticiones y ✓. En gris, lo que manda el plan.
struct ExerciseCard: View {
    @Environment(AppModel.self) private var model
    var item: ResolvedItem
    var block: ResolvedBlock

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(SessionBuilder.fullName(item.exercise.id, library: model.data.library,
                                             fallback: item.exercise.name)).font(Theme.display(21))
                Spacer()
                Text(target).font(Theme.display(19)).foregroundStyle(Theme.accent)
            }
            if let coach = item.coach { Text(coach).font(.subheadline.bold()) }
            if let note = item.note { Text(note).font(.subheadline).foregroundStyle(Theme.muted) }
            if let last = model.lastTime(item) {
                Text("Última vez (\(Format.date(last.date))): \(Format.sets(last.exercise))")
                    .font(.subheadline).foregroundStyle(Theme.muted).monospacedDigit()
            }
            Grid(horizontalSpacing: 6, verticalSpacing: 6) {
                GridRow {
                    Color.clear.frame(width: 24, height: 1)
                    if let load = item.exercise.load { label(load) }
                    label(item.exercise.count ?? "")
                    Color.clear.frame(width: 52, height: 1)
                }
                ForEach(0..<item.sets, id: \.self) { row($0) }
            }
        }
        .card()
    }

    /// "3×8 · 57,5 kg".
    private var target: String {
        var t = "\(item.sets)×\(item.reps ?? "?")"
        if let load = item.load, let unit = item.exercise.load { t += " · \(load) \(unit)" }
        return t
    }

    private func label(_ text: String) -> some View {
        Text(text.uppercased()).font(.caption).tracking(0.8).foregroundStyle(Theme.muted)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ i: Int) -> some View {
        GridRow {
            Text("\(i + 1)").fontWeight(.semibold).foregroundStyle(Theme.muted).frame(width: 24)
            if item.exercise.load != nil { field(i, .load, keyboard: .decimalPad) }
            field(i, .count, keyboard: .numberPad)
            check(i)
        }
    }

    private func field(_ i: Int, _ f: Field, keyboard: UIKeyboardType) -> some View {
        let text = Binding(get: { model.value(item, i, f) }, set: { model.setValue(item, i, f, $0) })
        return NumberField(text: text, hint: model.suggestion(item, i, f), keyboard: keyboard)
            .accessibilityLabel("Serie \(i + 1) \(f == .load ? item.exercise.load ?? "" : item.exercise.count ?? "")")
            .accessibilityIdentifier("in-\(item.exercise.id)-\(i)-\(f.rawValue)")
    }

    private func check(_ i: Int) -> some View {
        let done = model.isDone(item, i)
        return Button { model.toggleDone(item, i, block: block) } label: {
            Image(systemName: "checkmark")
                .font(.title3.weight(.bold))
                .foregroundStyle(done ? Theme.surface : Theme.muted)
                .frame(width: 52, height: 48)
                .background(done ? Theme.done : Theme.sunk, in: .rect(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(done ? Theme.done : Theme.line))
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: done)
        .accessibilityLabel("Serie \(i + 1) hecha")
        .accessibilityIdentifier("hecha-\(item.exercise.id)-\(i)")
        .accessibilityAddTraits(done ? .isSelected : [])
    }
}

/// Campo grande con la propuesta en gris.
struct NumberField: View {
    @Binding var text: String
    var hint: String
    var keyboard: UIKeyboardType

    var body: some View {
        TextField("", text: $text, prompt: Text(hint).foregroundStyle(Theme.muted.opacity(0.7)))
            .keyboardType(keyboard)
            .font(.title3).monospacedDigit()
            .padding(.horizontal, 10)
            .frame(minHeight: 48)
            .background(Theme.sunk, in: .rect(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.line))
    }
}

/// Carrera o bici: objetivo del coach, km y tiempo, y el ritmo calculado.
struct RunCard: View {
    @Environment(AppModel.self) private var model
    var resolved: ResolvedSession

    var body: some View {
        let t = resolved.target
        VStack(alignment: .leading, spacing: 10) {
            if let t {
                Text(targetLine(t)).font(Theme.display(20)).foregroundStyle(Theme.accent)
                if let d = t.description { Text(d) }
                ForEach(Array((t.intervals ?? []).enumerated()), id: \.offset) { _, iv in
                    Text("• \(iv.repeatCount.map { "\($0) × " } ?? "")\(iv.work)\(iv.zone.map { " en Z\($0)" } ?? "")"
                        + (iv.recover.map { ", recupera \($0)" } ?? "")).font(.subheadline)
                }
            }
            HStack(spacing: 8) {
                VStack(alignment: .leading) {
                    Text("KM").font(.caption).foregroundStyle(Theme.muted)
                    NumberField(text: Binding(get: { model.current?.distanceKm.map { Format.decimal($0) } ?? "" },
                                              set: { model.setRun(km: $0) }),
                                hint: t?.km.map { Format.decimal($0) } ?? "", keyboard: .decimalPad)
                        .accessibilityIdentifier("in-km")
                }
                VStack(alignment: .leading) {
                    Text("TIEMPO (MM:SS)").font(.caption).foregroundStyle(Theme.muted)
                    NumberField(text: Binding(get: { model.current?.time ?? "" }, set: { model.setRun(time: $0) }),
                                hint: t?.minutes.map { Format.duration($0 * 60) } ?? "", keyboard: .numbersAndPunctuation)
                        .accessibilityIdentifier("in-tiempo")
                }
            }
            if let s = model.current, let km = s.distanceKm, let time = s.time {
                Text(Format.run(km: Format.decimal(km), time: time)).font(.subheadline).foregroundStyle(Theme.muted)
            }
        }
        .card()
    }

    private func targetLine(_ t: Target) -> String {
        [t.km.map { "\(Format.decimal($0)) km" }, t.minutes.map { "\($0) min" }, t.zone.map { "zona \($0)" }]
            .compactMap { $0 }.joined(separator: " · ")
    }
}

/// Estiramientos con su temporizador (y el segundo lado detrás).
struct StretchList: View {
    @Environment(AppModel.self) private var model
    var stretches: [Stretch]

    var body: some View {
        ForEach(Array(stretches.enumerated()), id: \.offset) { _, s in
            let two = (s.sides ?? 1) > 1
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(s.name).bold()
                    if let how = s.how { Text(how).font(.subheadline).foregroundStyle(Theme.muted) }
                }
                Spacer(minLength: 0)
                Button("▶ \(s.seconds) s\(two ? " ×2" : "")") {
                    let timer = model.timer
                    timer.start(s.name + (two ? " · lado 1" : ""), seconds: s.seconds,
                                then: two ? { timer.start(s.name + " · lado 2", seconds: s.seconds) } : nil)
                }
                .buttonStyle(GhostButtonStyle()).monospacedDigit().fixedSize()
            }
            .card()
        }
    }
}
