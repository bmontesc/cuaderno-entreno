import SwiftUI

/// La semana de lunes a domingo. Cada sesión es un disco del color de su tipo: lleno si está hecha,
/// hueco si falta, a trazos si se saltó. Tocar un día lo enseña; soltar una sesión encima la mueve
/// allí.
struct WeekStrip: View {
    @Environment(AppModel.self) private var model
    var schedule: WeekSchedule

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                ForEach(schedule.days) { DayColumn(day: $0) }
            }
            progress
        }
    }

    private var progress: some View {
        let active = schedule.all.filter { !$0.isRest }
        let done = active.filter { model.status($0).isDone }.count
        let skipped = active.filter(\.skipped).count
        var text = active.isEmpty ? "Semana sin entrenos" : "\(done) de \(active.count) hechas"
        if skipped > 0 { text += " · \(skipped) saltada\(skipped == 1 ? "" : "s")" }
        return Text(text).font(.footnote.weight(.medium)).foregroundStyle(Theme.muted)
            .contentTransition(.numericText())
            .accessibilityIdentifier("progreso-semana")
    }
}

private struct DayColumn: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var targeted = false
    var day: ScheduledDay

    var body: some View {
        let isToday = day.date == model.today
        let shown = day.date == model.dayShown
        Button {
            withAnimation(Motion.snappy(reduce)) { model.show(day: day.date) }
        } label: {
            VStack(spacing: 6) {
                Text(Format.dayLetter(day.date)).font(.caption.weight(.bold))
                Text(Format.dayNumber(day.date)).font(Theme.display(20)).monospacedDigit()
                    .minimumScaleFactor(0.6).lineLimit(1)
                plates.frame(minHeight: 30, alignment: .top)
            }
            .foregroundStyle(isToday ? Theme.bg : Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 92)
            .padding(.vertical, 6)
            .background(background(isToday), in: .rect(cornerRadius: 14))
            .overlay(
                RoundedRectangle(cornerRadius: 14).stroke(
                    Theme.ink, lineWidth: shown && !isToday ? 2 : 0)
            )
            .scaleEffect(targeted ? 1.08 : 1)
        }
        .buttonStyle(PressStyle())
        .dropDestination(for: String.self) { ids, _ in
            drop(ids)
        } isTargeted: { on in
            withAnimation(Motion.bouncy(reduce)) { targeted = on }
        }
        .contextMenu { swapMenu }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(shown ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("dia-\(day.date)")
    }

    private func background(_ isToday: Bool) -> Color {
        if targeted { return Theme.accent.opacity(0.25) }
        return isToday ? Theme.ink : Theme.surface
    }

    /// Los discos del día, uno por sesión (los descansos no ocupan sitio).
    private var plates: some View {
        let active = day.sessions.filter { !$0.isRest }
        return HStack(spacing: 3) {
            ForEach(active) { s in
                Plate(type: s.session.type, status: model.status(s), onInk: day.date == model.today)
                    .transition(.scale.combined(with: .opacity))
            }
            if active.isEmpty, !day.sessions.isEmpty {
                Image(systemName: "moon.zzz").font(.caption2).opacity(0.5)
            }
        }
    }

    @ViewBuilder private var swapMenu: some View {
        Menu("Cambiar este día por…") {
            ForEach(model.schedule?.days ?? []) { other in
                if other.date != day.date {
                    Button(Format.weekday(other.date).capitalized) {
                        model.swapDays(day.date, other.date)
                    }
                }
            }
        }
    }

    private func drop(_ ids: [String]) -> Bool {
        guard let id = ids.first, let s = model.schedule?.session(id), model.canMove(s) else {
            return false
        }
        withAnimation(Motion.bouncy(reduce)) { model.move(s, to: day.date) }
        return true
    }

    private var accessibilityText: String {
        let list = day.sessions.map {
            "\($0.session.title), \(model.status($0).label.lowercased())"
        }
        let what = list.isEmpty ? "nada" : list.joined(separator: "; ")
        return "\(Format.weekday(day.date)): \(what)"
    }
}

/// Un disco visto de canto. Lleno: hecho. Hueco: pendiente. A trazos: saltado. Rojizo: se quedó sin
/// hacer.
struct Plate: View {
    var type: SessionType
    var status: SessionStatus
    var onInk = false
    @ScaledMetric private var height: CGFloat = 26
    @ScaledMetric private var width: CGFloat = 8

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: width / 2)
        let color = Theme.plate(type)
        ZStack {
            switch status {
            case .done, .changed:
                shape.fill(color)
            case .skipped:
                shape.stroke(
                    onInk ? Theme.bg : Theme.muted,
                    style: StrokeStyle(lineWidth: 1.5, dash: [3, 2.5])
                )
                .opacity(0.7)
            case .missed:
                shape.stroke(color, lineWidth: 2).opacity(0.45)
                    .overlay(
                        Rectangle().fill(Theme.warn).frame(height: 2).rotationEffect(.degrees(-50)))
            default:
                shape.stroke(color, lineWidth: 2)
            }
        }
        .frame(width: width, height: height)
    }
}
