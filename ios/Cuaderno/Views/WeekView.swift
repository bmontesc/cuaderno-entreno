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
        if let plan = model.data.plans[week] {
            if let note = plan.note { MarkdownText(text: note).card() }
            ForEach(plan.days, id: \.date) { DayRow(day: $0) }
            weekSummary(plan)
        } else {
            Text("No hay plan para esta semana (plan/\(week).json).").foregroundStyle(Theme.muted)
        }
        if let review = model.data.coachTexts.first(where: { $0.id.hasPrefix(week) || $0.id.contains("revision") }) {
            VStack(alignment: .leading, spacing: 6) {
                Eyebrow(text: "Del coach")
                MarkdownText(text: review.text)
            }
            .card()
        }
    }

    private func weekSummary(_ plan: WeekPlan) -> some View {
        let statuses = plan.days.flatMap { d in
            d.sessions.map { SessionStatus.of($0, date: d.date, log: model.data.logbook, today: model.today) }
        }
        let done = statuses.filter { if case .done = $0 { true } else if case .changed = $0 { true } else { false } }
        let planned = plan.days.flatMap(\.sessions).filter { $0.type != .rest }.count
        return Text("Hechas \(done.count) de \(planned) sesiones.").font(.subheadline).foregroundStyle(Theme.muted)
    }
}

private struct DayRow: View {
    @Environment(AppModel.self) private var model
    var day: PlanDay

    var body: some View {
        let isToday = day.date == model.today
        VStack(alignment: .leading, spacing: 8) {
            Text(Format.weekday(day.date).capitalized).font(Theme.display(19))
                .foregroundStyle(isToday ? Theme.accent : Theme.ink)
            if day.sessions.isEmpty { Text("Descanso").foregroundStyle(Theme.muted) }
            ForEach(day.sessions) { SessionRow(session: $0, date: day.date) }
        }
        .card()
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(isToday ? Theme.accent : .clear, lineWidth: 2))
    }
}

private struct SessionRow: View {
    @Environment(AppModel.self) private var model
    var session: PlanSession
    var date: String

    var body: some View {
        let status = SessionStatus.of(session, date: date, log: model.data.logbook, today: model.today)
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
                VStack(alignment: .leading, spacing: 2) {
                    Text(session.title).bold()
                    Label(status.label, systemImage: status.symbol).font(.footnote).foregroundStyle(color(status))
                }
            }
        }
        .tint(Theme.ink)
    }

    private func color(_ s: SessionStatus) -> Color {
        switch s {
        case .done: Theme.done
        case .changed: Theme.accent
        case .missed: Theme.warn
        default: Theme.muted
        }
    }
}
