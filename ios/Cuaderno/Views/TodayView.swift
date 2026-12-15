import SwiftUI

/// Hoy: check-in, la variante que toca (y por qué) y la sesión para apuntar.
struct TodayView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        header
        if let text = model.data.coachTexts.first(where: { $0.id == "mensaje.md" })?.text {
            DisclosureGroup {
                MarkdownText(text: text).padding(.top, 6)
            } label: {
                Eyebrow(text: "Mensaje del coach")
            }
            .card()
        }
        let sessions = model.todaySessions
        if sessions.isEmpty {
            Text(model.data.plan(forDate: model.today) == nil
                 ? "No hay plan para esta semana. Pide a tu coach que escriba plan/\(Format.week(model.today)).json."
                 : "Hoy no hay nada planificado. ¡Descansa!")
                .foregroundStyle(Theme.muted)
        } else {
            if sessions.count > 1 { picker(sessions) }
            CheckinCard()
            if let r = model.resolved, r.type != .rest {
                VariantCard(resolved: r)
                SessionRunner(resolved: r)
                FinishCard()
            } else if let p = model.selected {
                Text(p.reason ?? "Descanso.").card()
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Eyebrow(text: Format.date(model.today))
            Text(model.data.profile.map { "Hola, \($0.name)" } ?? "Hoy").font(Theme.display(34))
        }
    }

    private func picker(_ sessions: [PlanSession]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(sessions) { s in
                    let on = model.selected?.id == s.id
                    Button { model.select(s.id) } label: {
                        Label(s.title, systemImage: s.type.symbol)
                            .padding(.horizontal, 14).frame(minHeight: 44)
                            .foregroundStyle(on ? Theme.bg : Theme.ink)
                            .background(on ? Theme.ink : Theme.surface, in: .capsule)
                            .overlay(Capsule().stroke(Theme.line))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

/// "Hoy: versión suave · Energía baja (2/5)". Se puede cambiar a mano.
private struct VariantCard: View {
    @Environment(AppModel.self) private var model
    var resolved: ResolvedSession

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
        }
        .card()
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
