import SwiftUI

/// Pestaña Entrenar: nota de Ester, elegir día y apuntar cada serie.
struct TrainView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            if let plan = model.plan {
                content(plan)
            } else {
                Text(model.planMessage).foregroundStyle(Theme.muted)
            }
        }
    }

    private var header: some View {
        @Bindable var model = model
        return HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 4) {
                Eyebrow(text: "Con Ester Oides")
                Text("Cuaderno de entreno").font(Theme.display(34))
            }
            Spacer()
            DatePicker("Fecha", selection: dateBinding, displayedComponents: .date)
                .labelsHidden()
                .environment(\.locale, Locale(identifier: "es_ES"))
        }
    }

    private var dateBinding: Binding<Date> {
        Binding(get: { Format.day(model.date) ?? Date() }, set: { model.date = Format.iso($0) })
    }

    @ViewBuilder
    private func content(_ plan: Plan) -> some View {
        if let note = plan.coachNote {
            VStack(alignment: .leading, spacing: 6) {
                Eyebrow(text: "Nota de Ester")
                Text(note)
            }
            .card()
        }
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible())], spacing: 8) {
            ForEach(plan.days) { DayButton(day: $0) }
        }
        if let day = model.day {
            HStack(alignment: .firstTextBaseline) {
                Text(day.title ?? day.name).font(Theme.display(26))
                Spacer()
                Text(model.saveStatus).font(.footnote).foregroundStyle(Theme.muted)
            }
            if let intro = day.intro { Text(intro).font(.subheadline).foregroundStyle(Theme.muted) }
            ForEach(Array(day.blocks.enumerated()), id: \.offset) { _, block in
                BlockView(block: block, dayId: day.id)
            }
            FinishBox()
        } else {
            Text("Elige qué toca hoy y apunta cada serie: se guarda sola.").foregroundStyle(Theme.muted)
        }
    }
}

private struct DayButton: View {
    @Environment(AppModel.self) private var model
    var day: Day

    var body: some View {
        let on = model.dayId == day.id
        Button { model.selectDay(day.id) } label: {
            HStack(spacing: 10) {
                Text(day.id)
                    .font(Theme.display(22))
                    .foregroundStyle(Theme.surface)
                    .frame(width: 44, height: 44)
                    .background(Theme.day(day.id), in: .circle)
                    .overlay(Circle().inset(by: 2.5).stroke(Theme.surface.opacity(0.25), lineWidth: 5))
                VStack(alignment: .leading, spacing: 2) {
                    Text(day.name).font(Theme.display(18)).foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.leading)
                    Text(model.lastDone(day)).font(.footnote).foregroundStyle(Theme.muted)
                }
                Spacer(minLength: 0)
            }
            .padding(10)
            .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
            .background(Theme.surface, in: .rect(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(on ? Theme.day(day.id) : Theme.line, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("dia-\(day.id)")
    }
}

/// Un bloque: un ejercicio suelto o una superserie con raya de color a la izquierda.
private struct BlockView: View {
    var block: Block
    var dayId: String

    var body: some View {
        let group = block.items.count > 1
        VStack(alignment: .leading, spacing: 8) {
            if group, let label = block.label, !label.isEmpty { Eyebrow(text: label) }
            ForEach(block.items) { ExerciseCard(item: $0, block: block) }
        }
        .padding(.leading, group ? 10 : 0)
        .overlay(alignment: .leading) {
            if group { Rectangle().fill(Theme.day(dayId)).frame(width: 3) }
        }
    }
}
