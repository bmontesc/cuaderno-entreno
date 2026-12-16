import SwiftUI

/// Hoy: la semana en una tira, lo que quedó pendiente y la sesión del día (check-in, variante y
/// series).
struct TodayView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var choosing = false

    var body: some View {
        @Bindable var model = model
        header
        if let schedule = model.schedule {
            WeekStrip(schedule: schedule)
            if model.dayShown != model.today {
                DayPanel(date: model.dayShown).transition(.opacity)
            } else {
                today
            }
        } else {
            EmptyState(symbol: "square.stack.3d.up.slash", title: "La semana está en blanco",
                       text: "Cuando tu coach escriba plan/\(model.week).json, aquí verás cada día.")
            coachMessage
        }
        Color.clear.frame(height: 0)
            .sheet(isPresented: $choosing) { AlternativesSheet() }
            .sensoryFeedback(.selection, trigger: model.changeTick)
            .sensoryFeedback(.selection, trigger: model.dayShown)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(Format.weekday(model.today).capitalized).font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.muted)
            Text(model.data.profile.map { "Hola, \($0.name)" } ?? "Hoy").font(Theme.display(34))
        }
    }

    @ViewBuilder private var coachMessage: some View {
        if let text = model.data.coachTexts.first(where: { $0.id == "mensaje.md" })?.text {
            DisclosureGroup {
                MarkdownText(text: text).padding(.top, 6)
            } label: {
                Text("Mensaje del coach").font(.headline)
            }
            .card()
        }
    }

    @ViewBuilder private var today: some View {
        let leftovers = model.leftovers
        if let first = leftovers.first, model.current?.hasData != true {
            LeftoverBanner(s: first, more: leftovers.count - 1).transition(Motion.rise(reduce))
        }
        coachMessage
        let sessions = model.todaySessions
        if sessions.isEmpty || sessions.allSatisfy({ $0.type == .rest }) {
            restDay(sessions.first)
        } else {
            if sessions.count > 1 { picker(sessions) }
            CheckinCard()
            if let r = model.resolved {
                VariantCard(resolved: r, choose: { choosing = true })
                SessionRunner(resolved: r)
                FinishCard()
            }
        }
        skippedToday
    }

    /// Día sin entreno: descanso o lo que se saltó, y la opción de adelantar algo.
    @ViewBuilder private func restDay(_ rest: PlanSession?) -> some View {
        let skipped = !model.todayScheduled.filter(\.skipped).isEmpty
        EmptyState(symbol: skipped ? "forward.end" : "moon.zzz",
                   title: skipped ? "Hoy te lo saltas" : "Hoy toca descansar",
                   text: rest?.reason
                       ?? (skipped ? "Mañana más." : "Descansar también es entrenar."))
        if !model.alternatives.isEmpty {
            Button("Me apetece entrenar: elegir sesión") { choosing = true }
                .buttonStyle(GhostButtonStyle())
                .accessibilityIdentifier("elegir-sesion")
        }
    }

    @ViewBuilder private var skippedToday: some View {
        let list = model.todayScheduled.filter(\.skipped)
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("Saltadas hoy").font(.headline)
                ForEach(list) { SessionLine(s: $0) }
            }
            .card()
        }
    }

    private func picker(_ sessions: [PlanSession]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(sessions) { s in
                    let on = model.selected?.id == s.id
                    Button {
                        withAnimation(Motion.snappy(reduce)) { model.select(s.id) }
                    } label: {
                        Label(s.title, systemImage: s.type.symbol)
                            .padding(.horizontal, 14).frame(minHeight: 44)
                            .foregroundStyle(on ? Theme.bg : Theme.ink)
                            .background(on ? Theme.ink : Theme.surface, in: .capsule)
                            .overlay(Capsule().stroke(Theme.line))
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
    }
}

/// "Hoy: versión suave · Energía baja (2/5)". Se puede cambiar a mano.
private struct VariantCard: View {
    @Environment(AppModel.self) private var model
    var resolved: ResolvedSession
    var choose: () -> Void

    var body: some View {
        let plan = resolved.plan
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Label(resolved.title, systemImage: resolved.type.symbol).font(Theme.display(26))
                Spacer()
                if plan.variants.count > 1 {
                    Menu {
                        ForEach(plan.variantKeys, id: \.self) { key in
                            Button(key == resolved.variantKey ? "✓ \(key)" : key) { model.setVariant(key) }
                        }
                    } label: {
                        Text("Versión \(resolved.variantKey)").font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 12).frame(minHeight: 40)
                            .background(Theme.sunk, in: .capsule)
                    }
                    .accessibilityIdentifier("variante")
                }
            }
            if let why = model.choice?.why, !why.isEmpty {
                Text(why).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.accent)
                    .accessibilityIdentifier("porque")
            }
            if let reason = plan.reason { Text("Coach: \(reason)").font(.subheadline).foregroundStyle(Theme.muted) }
            if let reason = resolved.reason { Text(reason).font(.subheadline).foregroundStyle(Theme.muted) }
            Text(model.saveStatus).font(.footnote).foregroundStyle(Theme.muted)
            actions
        }
        .card()
        .overlay(alignment: .leading) {
            UnevenRoundedRectangle(topLeadingRadius: 12, bottomLeadingRadius: 12)
                .fill(Theme.plate(resolved.type)).frame(width: 6)
        }
    }

    /// Hacer otra sesión, moverla o saltarla. Solo si aún no se ha empezado.
    @ViewBuilder private var actions: some View {
        let mine = model.todayScheduled.first { $0.id == resolved.plan.id }
        if let s = mine, model.canMove(s) {
            HStack(spacing: 8) {
                if !model.alternatives.isEmpty {
                    Button("Hacer otra", action: choose).buttonStyle(ChipStyle(filled: false))
                        .accessibilityIdentifier("hacer-otra")
                }
                Menu { SessionActions(s: s) } label: { Text("Mover o saltar") }
                    .buttonStyle(ChipStyle(filled: false))
                    .accessibilityIdentifier("mover-hoy")
            }
            .padding(.top, 4)
        }
    }
}

/// Los bloques de fuerza, el objetivo de carrera/bici o los estiramientos.
struct SessionRunner: View {
    var resolved: ResolvedSession

    var body: some View {
        ForEach(Array(resolved.blocks.enumerated()), id: \.offset) { _, block in
            let group = block.items.count > 1
            VStack(alignment: .leading, spacing: 8) {
                if group, let label = block.label, !label.isEmpty { Eyebrow(text: label) }
                ForEach(block.items) { ExerciseCard(item: $0, block: block) }
            }
            .padding(.leading, group ? 10 : 0)
            .overlay(alignment: .leading) { if group { Rectangle().fill(Theme.accent).frame(width: 3) } }
        }
        if resolved.type == .run || resolved.type == .bike { RunCard(resolved: resolved) }
        if !resolved.stretches.isEmpty { StretchList(stretches: resolved.stretches) }
    }
}
