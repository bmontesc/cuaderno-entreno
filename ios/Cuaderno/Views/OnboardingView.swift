import SwiftUI

/// Primera vez: elegir dónde viven los datos y crear el perfil.
struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @State private var picking = false

    var body: some View {
        if model.hasFolder {
            NavigationStack {
                ProfileForm(profile: Profile(), saveTitle: "Guardar y empezar")
                    .navigationTitle("Tu perfil")
            }
        } else {
            Screen { folderStep }
                .fileImporter(isPresented: $picking, allowedContentTypes: [.folder]) { result in
                    if case let .success(url) = result { model.choose(folder: url) }
                }
        }
    }

    private var folderStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Eyebrow(text: "Bienvenida")
            Text("Cuaderno de entreno").font(Theme.display(34))
            Text("Todo se guarda en una carpeta tuya. Lo mejor es una carpeta en iCloud Drive (por ejemplo "
                + "«Cuaderno»): así tu coach, un chat de Claude en el Mac, puede leer lo que apuntas y escribirte "
                + "el plan.")
            Text("La app no usa cuentas ni servidores. Si no hay internet, trabaja con una copia en el iPhone.")
                .font(.subheadline).foregroundStyle(Theme.muted)
            Button("Elegir carpeta en iCloud Drive") { picking = true }.buttonStyle(PrimaryButtonStyle())
            Button("Usar solo este iPhone") { model.useLocalFolder() }.buttonStyle(GhostButtonStyle())
            Button("Probar con datos de ejemplo") { model.useExample() }.buttonStyle(GhostButtonStyle())
            if !model.syncMessage.isEmpty { Text(model.syncMessage).font(.footnote).foregroundStyle(Theme.warn) }
        }
    }
}

/// Formulario del perfil (primera vez y Ajustes).
struct ProfileForm: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var profile: Profile
    var saveTitle = "Guardar"
    @State private var equipment = ""
    @State private var injuries = ""
    @State private var error = ""

    var body: some View {
        Form {
            Section("Sobre ti") {
                TextField("Nombre", text: $profile.name)
                Picker("Sexo", selection: Binding(get: { profile.sex ?? "" }, set: { profile.sex = $0 })) {
                    Text("Sin indicar").tag("")
                    Text("Mujer").tag("female")
                    Text("Hombre").tag("male")
                    Text("Otro").tag("other")
                }
                number("Año de nacimiento", Binding(get: { profile.birthYear.map(Double.init) },
                                                    set: { profile.birthYear = $0.map { Int($0) } }))
                number("Altura (cm)", $profile.heightCm)
                number("Peso (kg)", $profile.weightKg)
            }
            Section {
                number("FC máxima", Binding(get: { profile.hrMax.map(Double.init) }, set: { profile.hrMax = $0.map { Int($0) } }))
                number("FC en reposo", Binding(get: { profile.hrRest.map(Double.init) }, set: { profile.hrRest = $0.map { Int($0) } }))
            } header: { Text("Pulsaciones") } footer: {
                Text("Con las dos se calculan tus zonas de FC (si tu coach no las ha puesto ya).")
            }
            Section("Material (separado por comas)") { TextField("barra, mancuernas, bici…", text: $equipment) }
            Section("Lesiones o limitaciones (una por línea)") {
                TextField("rodilla: molesta al bajar mucho", text: $injuries, axis: .vertical)
            }
            Section {
                Button(saveTitle) { save() }.disabled(profile.name.isEmpty)
                if !error.isEmpty { Text(error).foregroundStyle(Theme.warn) }
            }
        }
        .onAppear {
            equipment = (profile.equipment ?? []).joined(separator: ", ")
            injuries = (profile.injuries ?? []).map { [$0.area, $0.note].compactMap { $0 }.joined(separator: ": ") }
                .joined(separator: "\n")
        }
    }

    private func number(_ label: String, _ value: Binding<Double?>) -> some View {
        LabeledContent(label) {
            TextField("", value: value, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
        }
    }

    private func save() {
        var p = profile
        p.equipment = equipment.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        p.injuries = injuries.split(separator: "\n").map { line in
            let parts = line.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            return Profile.Injury(area: parts[0], note: parts.count > 1 ? parts[1] : nil)
        }
        if p.hrZones == nil, let max = p.hrMax, let rest = p.hrRest, max > rest {
            p.hrZones = Profile.zones(hrMax: max, hrRest: rest)
        }
        do {
            try model.saveProfile(p)
            dismiss()
        } catch {
            self.error = "No se pudo guardar: \(error.localizedDescription)"
        }
    }
}
