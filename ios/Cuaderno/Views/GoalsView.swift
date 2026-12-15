import Charts
import SwiftUI

/// Objetivos: una tarjeta por objetivo, con su progreso según el tipo.
struct GoalsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Text("Objetivos").font(Theme.display(30))
        let goals = model.data.goals.sorted { ($0.isActive ? 0 : 1, $0.priority ?? 99) < ($1.isActive ? 0 : 1, $1.priority ?? 99) }
        if goals.isEmpty {
            Text("Aún no hay objetivos. Añádelos en Ajustes → Objetivos o pídeselos a tu coach.")
                .foregroundStyle(Theme.muted)
        }
        ForEach(goals) { GoalCard(goal: $0) }
    }
}

private struct GoalCard: View {
    @Environment(AppModel.self) private var model
    var goal: Goal

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(goal.title).font(Theme.display(22))
                Spacer()
                if !goal.isActive { Text(goal.status == "done" ? "Conseguido" : "En pausa").font(.footnote).foregroundStyle(Theme.muted) }
            }
            if let days = goal.deadline.map({ -Format.daysAgo($0, today: model.today) }), days >= 0 {
                Text("Quedan \(days) días (\(Format.date(goal.deadline!)))").font(.subheadline).foregroundStyle(Theme.muted)
            }
            detail
        }
        .card()
        .opacity(goal.isActive ? 1 : 0.6)
    }

    @ViewBuilder
    private var detail: some View {
        let d = model.data
        switch goal.category {
        case .run:
            RunGoalView(goal: goal, status: GoalProgress.run(goal, log: d.logbook, today: model.today),
                        easyPace: GoalProgress.paceAtHR(d.logbook, zone: d.profile?.hrZones?.first { $0.zone == 2 }))
        case .strength: StrengthGoalView(goal: goal, points: GoalProgress.strength(goal, log: d.logbook))
        case .skill: MilestoneLadder(states: GoalProgress.milestones(goal, log: d.logbook))
        case .consistency:
            ConsistencyChart(goal: goal, weeks: GoalProgress.consistency(log: d.logbook, plans: d.plans, today: model.today))
        case .bike: WeeklyBars(points: GoalProgress.bikeMinutes(log: d.logbook, today: model.today), unit: "min", target: goal.target)
        case .other: if let n = goal.notes { Text(n).font(.subheadline) }
        }
    }
}

private struct RunGoalView: View {
    var goal: Goal
    var status: GoalProgress.RunStatus
    var easyPace: [GoalProgress.Point]

    var body: some View {
        let target = goal.target ?? 0
        HStack(alignment: .firstTextBaseline, spacing: 16) {
            stat("Previsión", status.predicted.map { Format.duration(Int($0)) } ?? "—",
                 good: status.predicted.map { $0 <= target } ?? false)
            stat("Objetivo", target > 0 ? Format.duration(Int(target)) : "—", good: false)
        }
        if status.predictions.count > 1 {
            Chart {
                ForEach(status.predictions) { p in
                    LineMark(x: .value("Fecha", Format.day(p.date) ?? Date()), y: .value("Minutos", p.value / 60))
                    PointMark(x: .value("Fecha", Format.day(p.date) ?? Date()), y: .value("Minutos", p.value / 60))
                }
                if target > 0 {
                    RuleMark(y: .value("Objetivo", target / 60)).foregroundStyle(Theme.done)
                        .annotation(position: .top, alignment: .leading) { Text("objetivo").font(.caption2) }
                }
            }
            .chartYScale(domain: .automatic(includesZero: false))
            .chartYAxisLabel("min previstos")
            .frame(height: 160)
        }
        if let need = status.requiredLongKm {
            VStack(alignment: .leading, spacing: 4) {
                Text("Tirada larga (4 semanas): \(Format.decimal(status.longestRecentKm)) de \(Format.decimal(need)) km")
                    .font(.subheadline)
                ProgressView(value: min(status.longestRecentKm / need, 1)).tint(Theme.done)
            }
        }
        WeeklyBars(points: status.weeklyKm, unit: "km", target: nil)
        if easyPace.count > 1 {
            VStack(alignment: .leading, spacing: 4) {
                Text("Ritmo en zona 2 (min/km): si baja, mejoras").font(.caption).foregroundStyle(Theme.muted)
                Chart(easyPace) { p in
                    LineMark(x: .value("Fecha", Format.day(p.date) ?? Date()), y: .value("min/km", p.value / 60))
                    PointMark(x: .value("Fecha", Format.day(p.date) ?? Date()), y: .value("min/km", p.value / 60))
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(height: 130)
            }
        } else {
            Text("Ritmo a igual FC: aparece cuando haya carreras en zona 2 con la FC del reloj.")
                .font(.footnote).foregroundStyle(Theme.muted)
        }
    }

    private func stat(_ label: String, _ value: String, good: Bool) -> some View {
        VStack(alignment: .leading) {
            Eyebrow(text: label)
            Text(value).font(Theme.display(30)).foregroundStyle(good ? Theme.done : Theme.ink).monospacedDigit()
        }
    }
}

private struct StrengthGoalView: View {
    var goal: Goal
    var points: [GoalProgress.Point]

    var body: some View {
        let label = goal.metric == "reps_at_load" ? "Repes con \(Format.decimal(goal.load ?? 0)) kg" : "1RM estimado"
        let current = points.last?.value
        Text("\(label): \(current.map { Format.decimal($0, digits: 1) } ?? "—") de \(Format.decimal(goal.target ?? 0)) \(goal.unit ?? "")")
            .font(.headline)
        if !points.isEmpty {
            Chart {
                ForEach(points) { p in
                    LineMark(x: .value("Fecha", Format.day(p.date) ?? Date()), y: .value(label, p.value))
                    PointMark(x: .value("Fecha", Format.day(p.date) ?? Date()), y: .value(label, p.value))
                }
                if let t = goal.target { RuleMark(y: .value("Objetivo", t)).foregroundStyle(Theme.done) }
            }
            .chartYScale(domain: .automatic(includesZero: false))
            .frame(height: 160)
        } else {
            Text("Sin registros de \((goal.exercises ?? []).joined(separator: ", ")) todavía.")
                .font(.subheadline).foregroundStyle(Theme.muted)
        }
    }
}

/// Escalera de hitos: los conseguidos en verde y el siguiente resaltado.
private struct MilestoneLadder: View {
    var states: [GoalProgress.MilestoneState]

    var body: some View {
        let next = states.firstIndex { !$0.achieved }
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(states.enumerated()), id: \.offset) { i, s in
                HStack(spacing: 10) {
                    Image(systemName: s.achieved ? "checkmark.circle.fill" : i == next ? "arrow.right.circle.fill" : "circle")
                        .foregroundStyle(s.achieved ? Theme.done : i == next ? Theme.accent : Theme.muted)
                        .font(.title3)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(s.milestone.title).fontWeight(i == next ? .bold : .regular)
                        if let on = s.achievedOn, !on.isEmpty {
                            Text("Conseguido el \(Format.date(on)) según tus registros").font(.caption).foregroundStyle(Theme.muted)
                        } else if i == next {
                            Text("Siguiente hito").font(.caption).foregroundStyle(Theme.accent)
                        }
                    }
                }
            }
        }
    }
}

private struct ConsistencyChart: View {
    var goal: Goal
    var weeks: [GoalProgress.WeekCount]

    var body: some View {
        let last = weeks.last
        Text("Esta semana: \(Int(last?.done ?? 0)) de \(Int(last?.planned ?? goal.target ?? 0)) sesiones").font(.headline)
        Chart {
            ForEach(weeks) { w in
                BarMark(x: .value("Semana", Format.day(w.week) ?? Date(), unit: .weekOfYear), y: .value("Hechas", w.done))
                    .foregroundStyle(Theme.accent)
                if let p = w.planned {
                    PointMark(x: .value("Semana", Format.day(w.week) ?? Date(), unit: .weekOfYear), y: .value("Planificadas", p))
                        .symbol(.circle).foregroundStyle(Theme.ink)
                }
            }
            if let t = goal.target { RuleMark(y: .value("Objetivo", t)).foregroundStyle(Theme.done) }
        }
        .frame(height: 150)
        Text("Barras: hechas · puntos: planificadas · línea: objetivo").font(.caption).foregroundStyle(Theme.muted)
    }
}

/// Barras por semana (km de carrera o minutos de bici).
struct WeeklyBars: View {
    var points: [GoalProgress.Point]
    var unit: String
    var target: Double?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(unit) por semana").font(.caption).foregroundStyle(Theme.muted)
            Chart {
                ForEach(points) { p in
                    BarMark(x: .value("Semana", Format.day(p.date) ?? Date(), unit: .weekOfYear), y: .value(unit, p.value))
                        .foregroundStyle(Theme.accent)
                }
                if let target { RuleMark(y: .value("Objetivo", target)).foregroundStyle(Theme.done) }
            }
            .frame(height: 130)
        }
    }
}
