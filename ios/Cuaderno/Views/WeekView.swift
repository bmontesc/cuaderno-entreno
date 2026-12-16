import SwiftUI

/// Semana: el plan día a día, con lo hecho, lo no hecho y lo cambiado.
struct WeekView: View {
    @Environment(AppModel.self) private var model
    @State private var monday = Format.weekStart(Format.today())

    var body: some View {
        let week = Format.week(monday)
        HStack {
            Button { monday = Format.addDays(monday, -7) } label: { Image(systemName: "chevron.left") }
                .frame(width: 44, height: 44).accessibilityLabel("Semana anterior")
            Spacer()
            VStack(spacing: 2) {
                Text("Semana \(week.suffix(2))").font(Theme.display(26))
                Text("\(Format.date(monday)) – \(Format.date(Format.addDays(monday, 6)))")
                    .font(.footnote).foregroundStyle(Theme.muted)
            }
            Spacer()
            Button { monday = Format.addDays(monday, 7) } label: { Image(systemName: "chevron.right") }
                .frame(width: 44, height: 44).accessibilityLabel("Semana siguiente")
        }
        if let plan = model.data.plans[week], let schedule = model.data.schedule(week: week) {
            if let note = plan.note { MarkdownText(text: note).card() }
            ForEach(schedule.days) { DayRow(day: $0, week: week) }
            weekSummary(schedule)
        } else {
            EmptyState(symbol: "square.stack.3d.up.slash", title: "Sin plan esta semana",
                       text: "Tu coach aún no ha escrito plan/\(week).json.")
        }
        if let review = model.data.coachTexts.first(where: { $0.id.hasPrefix(week) || $0.id.contains("revision") }) {
            VStack(alignment: .leading, spacing: 6) {
                Eyebrow(text: "Del coach")
                MarkdownText(text: review.text)
            }
            .card()
        }
    }

    private func weekSummary(_ w: WeekSchedule) -> some View {
        let active = w.all.filter { !$0.isRest }
        let log = model.data.logbook
        let done = active.filter { SessionStatus.of($0, week: w.week, log: log, today: model.today).isDone }
        return Text("Hechas \(done.count) de \(active.count) sesiones.")
            .font(.subheadline).foregroundStyle(Theme.muted)
    }
}

private struct DayRow: View {
    @Environment(AppModel.self) private var model
    var day: ScheduledDay
    var week: String

    var body: some View {
        let isToday = day.date == model.today
        VStack(alignment: .leading, spacing: 8) {
            Text(Format.weekday(day.date).capitalized).font(Theme.display(19))
                .foregroundStyle(isToday ? Theme.accent : Theme.ink)
            if day.sessions.isEmpty { Text("Descanso").foregroundStyle(Theme.muted) }
            ForEach(day.sessions) { SessionRow(s: $0, week: week) }
        }
        .card()
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(isToday ? Theme.accent : .clear, lineWidth: 2))
    }
}

private struct SessionRow: View {
    @Environment(AppModel.self) private var model
    var s: ScheduledSession
    var week: String
    private var session: PlanSession { s.session }

    var body: some View {
        let status = SessionStatus.of(s, week: week, log: model.data.logbook, today: model.today)
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 6) {
                if let reason = session.reason { Text(reason).font(.subheadline) }
                ForEach(session.variantKeys.filter { $0 != "normal" }, id: \.self) { key in
                    Text("• \(key): \(session.variants[key]?.reason ?? "")").font(.footnote).foregroundStyle(Theme.muted)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 4)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: session.type.symbol).frame(width: 24)
                    .foregroundStyle(Theme.plate(session.type))
                VStack(alignment: .leading, spacing: 2) {
                    Text(session.title).bold()
                    Label(status.label, systemImage: status.symbol).font(.footnote).foregroundStyle(color(status))
                    if let note = changeNote {
                        Text(note).font(.footnote).foregroundStyle(Theme.muted)
                    }
                }
            }
        }
        .tint(Theme.ink)
        .contextMenu { if week == model.week && !s.isRest { SessionActions(s: s) } }
    }

    /// "Movida del martes" o el motivo de saltarla.
    private var changeNote: String? {
        var parts: [String] = []
        if s.isMoved { parts.append("Movida del \(Format.dayName(s.plannedDate))") }
        if s.skipped, let r = s.reason { parts.append("«\(r)»") }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func color(_ s: SessionStatus) -> Color {
        switch s {
        case .done: Theme.done
        case .changed: Theme.accent
        case .missed: Theme.warn
        case .skipped: Theme.muted
        default: Theme.muted
        }
    }
}
