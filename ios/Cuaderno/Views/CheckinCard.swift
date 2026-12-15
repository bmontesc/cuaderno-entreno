import SwiftUI

/// El check-in del día: con esto la app elige la variante.
struct CheckinCard: View {
    @Environment(AppModel.self) private var model
    @State private var editing = false
    @State private var draft = Checkin(date: "")
    @State private var painZone = "rodilla"
    @State private var painLevel = 0.0

    static let zones = ["rodilla", "espalda", "hombro", "cadera", "tobillo", "otra"]

    var body: some View {
        if let done = model.checkin, !editing {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Eyebrow(text: "Check-in de hoy")
                    Text(Logbook.checkinLine(done).replacingOccurrences(of: "Check-in: ", with: ""))
                        .font(.subheadline)
                }
                Spacer()
                Button("Editar") { start(done) }.frame(minHeight: 44)
            }
            .card()
        } else {
            form
        }
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("¿Cómo llegas hoy?").font(Theme.display(22))
            scale("Energía", $draft.energy, id: "energia")
            scale("Sueño", $draft.sleep, id: "sueno")
            scale("Motivación", $draft.motivation, id: "motivacion")
            Toggle("Tengo la regla", isOn: $draft.period)
            Toggle("Esta semana me apetece bici", isOn: $draft.wantsBike)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Dolor")
                    Spacer()
                    Picker("Zona", selection: $painZone) { ForEach(Self.zones, id: \.self) { Text($0) } }
                        .accessibilityIdentifier("zona-dolor")
                }
                Stepper(value: $painLevel, in: 0...10, step: 1) {
                    Text("Nivel: \(Int(painLevel))/10").monospacedDigit()
                }
                .accessibilityIdentifier("nivel-dolor")
            }
            TextField("Algo más para tu coach (opcional)", text: $draft.note, axis: .vertical)
                .padding(10).background(Theme.sunk, in: .rect(cornerRadius: 8))
            Button("Guardar check-in") { save() }.buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("guardar-checkin")
        }
        .card()
        .onAppear { if draft.date.isEmpty { start(model.checkin ?? Checkin(date: model.today)) } }
    }

    /// Botones del 1 al 5, grandes para el gimnasio.
    private func scale(_ title: String, _ value: Binding<Int>, id: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.subheadline.weight(.semibold))
            HStack(spacing: 6) {
                ForEach(1...5, id: \.self) { n in
                    let on = value.wrappedValue == n
                    Button("\(n)") { value.wrappedValue = n }
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(on ? Theme.bg : Theme.ink)
                        .background(on ? Theme.ink : Theme.sunk, in: .rect(cornerRadius: 8))
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("\(id)-\(n)")
                        .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
    }

    private func start(_ c: Checkin) {
        draft = c
        draft.date = model.today
        if let p = c.worstPain {
            painZone = p.zone
            painLevel = Double(p.level)
        }
        editing = true
    }

    private func save() {
        hideKeyboard()
        var c = draft
        c.pain = painLevel > 0 ? [Checkin.Pain(zone: painZone, level: Int(painLevel))] : []
        try? model.saveCheckin(c)
        editing = false
    }
}
