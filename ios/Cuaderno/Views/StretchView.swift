import SwiftUI

/// Pestaña Estirar: cada estiramiento con su temporizador (y el segundo lado detrás).
struct StretchView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Estiramientos").font(Theme.display(28))
            if let plan = model.plan, let stretches = plan.stretches {
                if let intro = plan.stretchIntro { Text(intro).font(.subheadline).foregroundStyle(Theme.muted) }
                ForEach(Array(stretches.enumerated()), id: \.offset) { _, s in row(s) }
            } else {
                Text("Cargando…").foregroundStyle(Theme.muted)
            }
        }
    }

    private func row(_ s: Stretch) -> some View {
        let twoSides = (s.sides ?? 1) > 1
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(s.name).bold()
                if let how = s.how { Text(how).font(.subheadline).foregroundStyle(Theme.muted) }
            }
            Spacer(minLength: 0)
            Button("▶ \(s.seconds) s\(twoSides ? " ×2" : "")") { start(s, twoSides) }
                .buttonStyle(GhostButtonStyle())
                .monospacedDigit()
                .fixedSize()
        }
        .card()
    }

    private func start(_ s: Stretch, _ twoSides: Bool) {
        let timer = model.timer
        timer.start(s.name + (twoSides ? " · lado 1" : ""), seconds: s.seconds,
                    then: twoSides ? { timer.start(s.name + " · lado 2", seconds: s.seconds) } : nil)
    }
}

/// Pestaña Plan: la semana tipo y las reglas de Ester.
struct PlanView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let plan = model.plan {
                Text("Semana tipo").font(Theme.display(28))
                ForEach(Array((plan.week ?? []).enumerated()), id: \.offset) { _, w in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(w.when).bold()
                        Text(w.what)
                    }
                    .card()
                }
                ForEach(Array((plan.sections ?? []).enumerated()), id: \.offset) { _, sec in
                    Text(sec.title).font(Theme.display(24)).padding(.top, 6)
                    ForEach(Array(sec.items.enumerated()), id: \.offset) { _, t in Text(t).card() }
                }
                if let updated = plan.updated {
                    Text("Rutina actualizada el \(Format.date(updated)).").font(.subheadline)
                        .foregroundStyle(Theme.muted)
                }
            } else {
                Text("Cargando…").foregroundStyle(Theme.muted)
            }
        }
    }
}
