import SwiftUI

/// Las sesiones de un día que no es hoy, con lo que se puede hacer con cada una.
struct DayPanel: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduce
    var date: String

    var body: some View {
        let sessions = model.schedule?.day(date)?.sessions ?? []
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(Format.weekday(date).capitalized).font(Theme.display(26))
                Spacer()
                Button("Volver a hoy") {
                    withAnimation(Motion.snappy(reduce)) { model.show(day: model.today) }
                }
                .font(.subheadline.weight(.semibold))
                .frame(minHeight: 44)
            }
            if sessions.isEmpty {
                Text("Día libre. Arrastra aquí una sesión si te viene mejor hacerla este día.")
                    .foregroundStyle(Theme.muted)
            }
            ForEach(sessions) { SessionLine(s: $0) }
        }
        .card()
    }
}

/// Una sesión en una lista: disco, título, estado y menú. Se puede arrastrar a otro día de la tira.
struct SessionLine: View {
    @Environment(AppModel.self) private var model
    var s: ScheduledSession

    var body: some View {
        let status = model.status(s)
        HStack(spacing: 12) {
            Plate(type: s.session.type, status: status)
            VStack(alignment: .leading, spacing: 2) {
                Text(s.session.title).font(.headline)
                    .strikethrough(s.skipped, color: Theme.muted)
                Text(detail(status)).font(.footnote).foregroundStyle(Theme.muted)
            }
            Spacer(minLength: 8)
            if !s.isRest {
                Menu {
                    SessionActions(s: s)
                } label: {
                    Image(systemName: "ellipsis.circle").font(.title2)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("Opciones de \(s.session.title)")
                .accessibilityIdentifier("opciones-\(s.id)")
            }
        }
        .contentShape(.rect)
        .contextMenu { if !s.isRest { SessionActions(s: s) } }
        .modifier(DraggableSession(s: s, enabled: !s.isRest && model.canMove(s)))
    }

    private func detail(_ status: SessionStatus) -> String {
        var parts = [status.label]
        if s.isMoved { parts.append("movida del \(Format.dayName(s.plannedDate))") }
        if let r = s.reason, s.skipped { parts.append("«\(r)»") }
        return parts.joined(separator: " · ")
    }
}

/// Arrastrar una sesión (mantener pulsado) para soltarla en otro día de la tira.
struct DraggableSession: ViewModifier {
    var s: ScheduledSession
    var enabled: Bool

    func body(content: Content) -> some View {
        if enabled {
            content.draggable(s.id) {
                Label(s.session.title, systemImage: s.session.type.symbol)
                    .font(.headline)
                    .padding(.horizontal, 14).padding(.vertical, 10)
                    .foregroundStyle(.white)
                    .background(Theme.plate(s.session.type), in: .capsule)
            }
        } else {
            content
        }
    }
}

/// Lo que se puede hacer con una sesión: hacerla hoy, moverla, cambiarla por otra, saltarla o
/// deshacer.
struct SessionActions: View {
    @Environment(AppModel.self) private var model
    var s: ScheduledSession

    var body: some View {
        let movable = model.canMove(s)
        let days = model.schedule?.days ?? []
        if s.date != model.today, model.isOpen(s) {
            Button("Hacer hoy", systemImage: "figure.strengthtraining.traditional") {
                model.doToday(s)
            }
        }
        if movable {
            Menu("Mover a…", systemImage: "calendar") {
                ForEach(days.filter { $0.date != s.date }) { d in
                    Button(dayLabel(d)) { model.move(s, to: d.date) }
                }
            }
            let others = days.flatMap(\.sessions).filter {
                $0.id != s.id && !$0.isRest && model.canMove($0)
            }
            if !others.isEmpty {
                Menu("Cambiar por…", systemImage: "arrow.left.arrow.right") {
                    ForEach(others) { o in
                        Button("\(o.session.title) (\(Format.dayName(o.date)))") {
                            model.swap(s, o)
                        }
                    }
                }
            }
        }
        if s.isMoved, movable {
            Button(
                "Volver al \(Format.dayName(s.plannedDate))", systemImage: "arrow.uturn.backward"
            ) {
                model.restore(s)
            }
        }
        if s.skipped {
            Button("No saltar", systemImage: "arrow.uturn.backward") { model.unskip(s) }
        } else if movable {
            Button("Saltar…", systemImage: "forward.end") { model.skipping = s }
        }
    }

    /// "jueves 17 · Fuerza B".
    private func dayLabel(_ d: ScheduledDay) -> String {
        let titles = d.sessions.filter { !$0.isRest }.map(\.session.title)
        let name = Format.weekday(d.date)
        return titles.isEmpty ? name : "\(name) · \(titles.joined(separator: ", "))"
    }
}
