import SwiftUI

/// Al terminar una sesión: el disco de hoy entra en la barra de la semana y saltan discos de
/// colores.
/// Con Reducir movimiento, sin explosión ni rebotes: solo aparece.
struct CelebrationView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var shown = false
    var c: Celebration

    var body: some View {
        ZStack {
            Rectangle().fill(.ultraThinMaterial).ignoresSafeArea()
                .onTapGesture(perform: close)
            if !reduce { Burst(go: shown).allowsHitTesting(false) }
            card
                .scaleEffect(shown || reduce ? 1 : 0.85)
                .opacity(shown ? 1 : 0)
        }
        .onAppear {
            withAnimation(Motion.bouncy(reduce)) { shown = true }
        }
        .sensoryFeedback(.success, trigger: shown) { _, now in now }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private var card: some View {
        VStack(spacing: 14) {
            Text(headline).font(Theme.hero).foregroundStyle(Theme.plate(c.type))
                .minimumScaleFactor(0.5).lineLimit(1)
                .accessibilityIdentifier("celebracion")
            Text(c.title).font(Theme.display(26)).multilineTextAlignment(.center)
            stats
            WeekBar(c: c, go: shown)
            if let line = streakLine {
                Text(line).font(.headline).multilineTextAlignment(.center)
            }
            Button("Seguir", action: close).buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("seguir")
        }
        .padding(24)
        .frame(maxWidth: 420)
        .background(Theme.surface, in: .rect(cornerRadius: 28))
        .shadow(color: .black.opacity(0.18), radius: 30, y: 12)
        .padding(24)
    }

    private var headline: String { c.weekComplete ? "¡Semana!" : "¡Hecho!" }

    @ViewBuilder private var stats: some View {
        let items = statItems
        if !items.isEmpty {
            HStack(spacing: 24) {
                ForEach(items, id: \.label) { item in
                    VStack(spacing: 0) {
                        Text(item.value).font(Theme.display(28)).monospacedDigit()
                        Text(item.label).font(.footnote).foregroundStyle(Theme.muted)
                    }
                }
            }
        }
    }

    private var statItems: [(value: String, label: String)] {
        var out: [(String, String)] = []
        if c.sets > 0 { out.append(("\(c.sets)", c.sets == 1 ? "serie" : "series")) }
        if c.volumeKg > 0 { out.append((c.volumeText, "movidos")) }
        if let km = c.km, km > 0 {
            out.append((Format.decimal(km) + " km", c.type == .bike ? "en bici" : "corridos"))
        }
        return out
    }

    private var streakLine: String? {
        if c.streakWeeks >= 2 { return "Racha de \(c.streakWeeks) semanas cumpliendo el plan." }
        if c.weekComplete { return "Has hecho todo lo de esta semana." }
        let left = c.weekPlanned - c.weekDone
        return left > 0 ? "\(c.weekDone) de \(c.weekPlanned) esta semana. Quedan \(left)." : nil
    }

    private func close() {
        withAnimation(Motion.snappy(reduce)) { model.celebration = nil }
    }
}

/// La semana como una barra: un disco por sesión; el último hecho entra con un muelle.
private struct WeekBar: View {
    var c: Celebration
    var go: Bool
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        HStack(spacing: 5) {
            ForEach(c.plates) { m in
                let isNew = m.id == c.planSession
                RoundedRectangle(cornerRadius: 5)
                    .fill(m.done ? Theme.plate(m.type) : .clear)
                    .overlay(
                        RoundedRectangle(cornerRadius: 5)
                            .stroke(Theme.plate(m.type).opacity(0.5), lineWidth: m.done ? 0 : 2)
                    )
                    .frame(width: 10, height: 36)
                    .offset(y: isNew && !go && !reduce ? -70 : 0)
                    .opacity(isNew && !go ? 0 : 1)
                    .animation(isNew ? Motion.bouncy(reduce).delay(0.2) : nil, value: go)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(c.weekDone) de \(c.weekPlanned) sesiones de la semana")
    }
}

/// Discos pequeños de colores que saltan desde el centro y caen.
private struct Burst: View {
    var go: Bool
    private let pieces: [(angle: Double, distance: Double, type: SessionType, size: Double)] =
        (0..<26).map { i in
            let types: [SessionType] = [.strength, .run, .bike, .mobility]
            return (
                Double(i) / 26 * 2 * .pi + Double(i % 3) * 0.2, 120 + Double((i * 37) % 90),
                types[i % 4], 8 + Double((i * 13) % 8)
            )
        }

    var body: some View {
        ZStack {
            ForEach(Array(pieces.enumerated()), id: \.offset) { _, p in
                Circle()
                    .fill(Theme.plate(p.type))
                    .overlay(Circle().fill(Theme.surface).frame(width: p.size / 3))
                    .frame(width: p.size, height: p.size)
                    .offset(
                        x: go ? cos(p.angle) * p.distance : 0,
                        y: go ? sin(p.angle) * p.distance + 140 : 0
                    )
                    .opacity(go ? 0 : 1)
                    .animation(.timingCurve(0.2, 0.8, 0.4, 1, duration: 1.3), value: go)
            }
        }
        .offset(y: -120)
    }
}
