import SwiftUI

/// «Te quedó Fuerza B del martes. ¿La hacemos hoy?»
struct LeftoverBanner: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduce
    var s: ScheduledSession
    var more: Int

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Plate(type: s.session.type, status: .pending)
            VStack(alignment: .leading, spacing: 10) {
                Text(
                    "Te quedó «\(s.session.title)» del \(Format.dayName(s.date)). ¿La hacemos hoy?"
                )
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
                if more > 0 {
                    Text(more == 1 ? "Y una más sin hacer." : "Y \(more) más sin hacer.")
                        .font(.footnote).foregroundStyle(Theme.muted)
                }
                HStack(spacing: 8) {
                    Button("Hacerla hoy") {
                        withAnimation(Motion.snappy(reduce)) { model.doToday(s) }
                    }
                    .buttonStyle(ChipStyle(filled: true))
                    .accessibilityIdentifier("hacer-hoy-pendiente")
                    Menu {
                        SessionActions(s: s)
                    } label: {
                        Text("Otra cosa")
                    }
                    .buttonStyle(ChipStyle(filled: false))
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.plate(s.session.type).opacity(0.12), in: .rect(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16).stroke(Theme.plate(s.session.type).opacity(0.35)))
    }
}

/// Botón pequeño en cápsula, grande de alto para el gimnasio.
struct ChipStyle: ButtonStyle {
    var filled: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .foregroundStyle(filled ? Theme.bg : Theme.ink)
            .background(filled ? Theme.ink : Theme.surface, in: .capsule)
            .overlay(Capsule().stroke(filled ? .clear : Theme.line))
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.spring(response: 0.2, dampingFraction: 1), value: configuration.isPressed)
    }
}

/// Elegir otra sesión pendiente de la semana para hacerla hoy.
struct AlternativesSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        let all = model.alternatives
        let past = all.filter { $0.date < model.today }
        let next = all.filter { $0.date > model.today }
        NavigationStack {
            List {
                if all.isEmpty {
                    Text("No queda nada pendiente esta semana. Lo de hoy es lo último.")
                        .foregroundStyle(Theme.muted)
                }
                section("Se quedaron sin hacer", past, note: "Se suma a hoy.")
                section("Más adelante", next, note: "Lo de hoy pasa a su día.")
            }
            .navigationTitle("¿Qué hacemos hoy?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cerrar") { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
    }

    @ViewBuilder
    private func section(_ title: String, _ list: [ScheduledSession], note: String) -> some View {
        if !list.isEmpty {
            Section {
                ForEach(list) { s in
                    Button {
                        withAnimation(Motion.snappy(reduce)) { model.doToday(s) }
                        dismiss()
                    } label: {
                        HStack(spacing: 12) {
                            Plate(type: s.session.type, status: .pending)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(s.session.title).font(.headline).foregroundStyle(Theme.ink)
                                Text(Format.weekday(s.date).capitalized).font(.footnote)
                                    .foregroundStyle(Theme.muted)
                            }
                        }
                        .frame(minHeight: 44)
                    }
                    .accessibilityIdentifier("alternativa-\(s.id)")
                }
            } header: {
                Text(title)
            } footer: {
                Text(note)
            }
        }
    }
}

/// Saltar una sesión, con un motivo opcional para el coach.
struct SkipSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var reason = ""
    var s: ScheduledSession

    static let quick = ["Sin energía", "Dolor o molestia", "Sin tiempo", "Enfermedad", "De viaje"]

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("Tu coach verá que la saltaste y por qué. No hace falta explicarlo.")
                    .foregroundStyle(Theme.muted)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Self.quick, id: \.self) { q in
                            Button(q) { reason = q }.buttonStyle(ChipStyle(filled: reason == q))
                        }
                    }
                }
                TextField("Motivo (opcional)", text: $reason, axis: .vertical)
                    .lineLimit(2...4)
                    .padding(12)
                    .background(Theme.sunk, in: .rect(cornerRadius: 10))
                    .accessibilityIdentifier("motivo-saltar")
                Button("Saltar sesión") {
                    model.skip(s, reason: reason)
                    dismiss()
                }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("confirmar-saltar")
                Spacer(minLength: 0)
            }
            .padding(20)
            .navigationTitle("Saltar «\(s.session.title)»")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
            }
        }
        .presentationDetents([.medium])
    }
}

/// «Fuerza B pasa al viernes · Deshacer», abajo y unos segundos.
struct UndoToast: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        if let step = model.undo {
            HStack(spacing: 12) {
                Text(step.message).font(.subheadline.weight(.medium)).lineLimit(3)
                Spacer(minLength: 4)
                Button("Deshacer") {
                    withAnimation(Motion.snappy(reduce)) { model.undoLast() }
                }
                .font(.subheadline.weight(.bold))
                .frame(minHeight: 44)
                .accessibilityIdentifier("deshacer")
            }
            .foregroundStyle(Theme.bg)
            .tint(Theme.bg)
            .padding(.horizontal, 16).padding(.vertical, 6)
            .background(Theme.ink, in: .rect(cornerRadius: 16))
            .padding(.horizontal, 16)
            .transition(Motion.rise(reduce))
            .task(id: step.id) {
                try? await Task.sleep(for: .seconds(6))
                guard !Task.isCancelled, model.undo?.id == step.id else { return }
                withAnimation(Motion.snappy(reduce)) { model.undo = nil }
            }
        }
    }
}

/// Un estado vacío: un símbolo, una frase y qué hacer.
struct EmptyState: View {
    var symbol: String
    var title: String
    var text: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: symbol).font(.system(size: 40, weight: .semibold))
                .foregroundStyle(Theme.muted)
                .symbolEffect(.pulse, options: .nonRepeating)
            Text(title).font(Theme.display(26)).multilineTextAlignment(.center)
            Text(text).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .padding(.horizontal, 12)
    }
}
