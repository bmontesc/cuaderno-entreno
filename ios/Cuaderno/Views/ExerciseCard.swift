import SwiftUI

/// Un ejercicio con una fila por serie: carga, repeticiones y ✓.
struct ExerciseCard: View {
    @Environment(AppModel.self) private var model
    var item: Item
    var block: Block

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(item.name).font(Theme.display(21))
                Spacer()
                if let target = item.target { Text(target).font(Theme.display(19)).foregroundStyle(Theme.accent) }
            }
            if let note = item.note { Text(note).font(.subheadline).foregroundStyle(Theme.muted) }
            if let rec = recText { Text(rec).font(.subheadline.bold()) }
            if let last = model.lastTime(item) {
                Text("Última vez (\(Format.date(last.date))): \(last.text)")
                    .font(.subheadline).foregroundStyle(Theme.muted).monospacedDigit()
            }
            Grid(horizontalSpacing: 6, verticalSpacing: 6) {
                GridRow {
                    Color.clear.frame(width: 24, height: 1)
                    if let load = item.load { label(load) }
                    label(item.count ?? "")
                    Color.clear.frame(width: 52, height: 1)
                }
                ForEach(0..<max(item.sets, 0), id: \.self) { row($0) }
            }
        }
        .card()
    }

    /// "Hoy te propongo: 57,5 kg × 8 reps".
    private var recText: String? {
        guard let r = item.rec else { return nil }
        let load = r.load.flatMap { $0.isEmpty ? nil : "\($0) \(item.load ?? "") × " } ?? ""
        return "Hoy te propongo: \(load)\(r.count ?? "") \(item.count ?? "")"
    }

    private func label(_ text: String) -> some View {
        Text(text.uppercased()).font(.caption).tracking(0.8).foregroundStyle(Theme.muted)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ i: Int) -> some View {
        GridRow {
            Text("\(i + 1)").fontWeight(.semibold).foregroundStyle(Theme.muted).frame(width: 24)
            if let load = item.load { field(i, .load, keyboard: .decimalPad, name: load) }
            field(i, .count, keyboard: item.isRun ? .numbersAndPunctuation : .numberPad, name: item.count ?? "")
            check(i)
        }
    }

    private func field(_ i: Int, _ f: Field, keyboard: UIKeyboardType, name: String) -> some View {
        let text = Binding(get: { model.value(item, i, f) }, set: { model.setValue(item, i, f, $0) })
        let hint = model.suggestion(item, i, f)
        return TextField("", text: text, prompt: Text(hint).foregroundStyle(Theme.muted.opacity(0.7)))
            .keyboardType(keyboard)
            .font(.title3).monospacedDigit()
            .padding(.horizontal, 10)
            .frame(minHeight: 48)
            .background(Theme.sunk, in: .rect(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.line))
            .accessibilityLabel("Serie \(i + 1) \(name)")
            .accessibilityIdentifier("in-\(item.id)-\(i)-\(f.rawValue)")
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
        .accessibilityIdentifier("hecha-\(item.id)-\(i)")
        .accessibilityAddTraits(done ? .isSelected : [])
    }
}
