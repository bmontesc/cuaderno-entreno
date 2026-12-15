import SwiftUI

/// Ajustes: carpeta de datos, perfil, objetivos, importar de la web y copia de seguridad.
struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var picking = false
    @State private var code = ""
    @State private var importMessage = ""

    var body: some View {
        NavigationStack {
            Form {
                folderSection
                Section("Tú") {
                    NavigationLink("Perfil") {
                        ProfileForm(profile: model.data.profile ?? Profile()).navigationTitle("Perfil")
                    }
                    NavigationLink("Objetivos (\(model.data.goals.count))") { GoalList() }
                }
                CorosSection()
                HealthSection()
                importSection
                Section {
                    Button("Exportar copia de seguridad") { Share.text(model.backupText()) }
                } footer: {
                    Text("Un JSON con tu perfil, objetivos, entrenos y check-ins. La carpeta de datos ya es tu copia principal.")
                }
            }
            .navigationTitle("Ajustes")
            .fileImporter(isPresented: $picking, allowedContentTypes: [.folder]) { result in
                if case let .success(url) = result { model.choose(folder: url) }
            }
        }
    }

    private var folderSection: some View {
        Section {
            LabeledContent("Carpeta", value: model.folderName ?? "—")
            Button(model.syncing ? "Sincronizando…" : "Sincronizar ahora") { Task { await model.sync() } }
                .disabled(model.syncing)
            Button("Cambiar de carpeta") { picking = true }
            if !model.syncMessage.isEmpty { Text(model.syncMessage).font(.footnote).foregroundStyle(Theme.muted) }
            ForEach(model.data.warnings, id: \.self) { Text($0).font(.footnote).foregroundStyle(Theme.warn) }
        } header: {
            Text("Carpeta de datos")
        } footer: {
            Text("Tu coach lee y escribe en esta carpeta. Las instrucciones para el coach están en COACH.md.")
        }
    }

    private var importSection: some View {
        Section {
            TextField("Pega aquí el código de la web", text: $code, axis: .vertical)
                .lineLimit(2...6).font(.footnote.monospaced())
                .autocorrectionDisabled().textInputAutocapitalization(.never)
                .accessibilityIdentifier("codigo-importar")
            PasteButton(payloadType: String.self) { code = $0.first ?? code }
            Button("Importar") {
                importMessage = model.importLegacy(code)
                if importMessage.hasPrefix("Importados") { code = "" }
            }
            .disabled(code.isEmpty)
            .accessibilityIdentifier("importar-confirmar")
            if !importMessage.isEmpty { Text(importMessage).font(.footnote) }
        } header: {
            Text("Importar de la web antigua")
        } footer: {
            Text("En la web: Historial → Copia de seguridad, copia el texto y pégalo aquí.")
        }
    }
}

/// Lista de objetivos para añadir, editar o borrar.
private struct GoalList: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            ForEach(model.data.goals) { g in
                NavigationLink(g.title) { GoalForm(goal: g, isNew: false).navigationTitle("Objetivo") }
            }
            .onDelete { idx in
                var goals = model.data.goals
                goals.remove(atOffsets: idx)
                try? model.saveGoals(goals)
            }
            NavigationLink("Añadir objetivo") {
                GoalForm(goal: Goal(id: "objetivo-\(Int(Date().timeIntervalSince1970))", title: "", category: .run,
                                    metric: "race_time", status: "active"), isNew: true)
                    .navigationTitle("Nuevo objetivo")
            }
        }
        .navigationTitle("Objetivos")
    }
}

/// La cuenta de COROS: se guarda solo en el llavero de este iPhone.
private struct CorosSection: View {
    @Environment(AppModel.self) private var model
    @State private var email = ""
    @State private var password = ""
    @State private var region = CorosClient.Region.eu
    @State private var busy = false

    var body: some View {
        Section {
            if let saved = model.corosEmail {
                LabeledContent("Cuenta", value: saved)
                Button(model.corosSyncing ? "Descargando…" : "Descargar ahora") { Task { await model.syncCoros(force: true) } }
                    .disabled(model.corosSyncing)
                Button("Borrar mi cuenta de COROS de este iPhone", role: .destructive) { model.forgetCoros() }
            } else {
                TextField("Correo de COROS", text: $email)
                    .keyboardType(.emailAddress).textContentType(.username)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                SecureField("Contraseña de COROS", text: $password).textContentType(.password)
                Picker("Región de la cuenta", selection: $region) {
                    ForEach(CorosClient.Region.allCases, id: \.self) { Text($0.name).tag($0) }
                }
                Button(busy ? "Comprobando…" : "Guardar y probar") {
                    busy = true
                    Task {
                        await model.saveCoros(email: email, password: password, region: region)
                        if model.corosEmail != nil { password = "" }
                        busy = false
                    }
                }
                .disabled(email.isEmpty || password.isEmpty || busy)
            }
            if !model.corosMessage.isEmpty { Text(model.corosMessage).font(.footnote).foregroundStyle(Theme.muted) }
        } header: {
            Text("COROS")
        } footer: {
            Text("Descarga tus actividades (solo lectura) a la carpeta coros/, para ti y para tu coach. El correo y la "
                + "contraseña se guardan solo en el llavero de este iPhone. Usa una conexión no oficial: si COROS "
                + "cambia su web, puede dejar de funcionar.")
        }
    }
}

/// Apple Salud: solo si la app se compiló con HEALTHKIT = YES.
private struct HealthSection: View {
    @Environment(AppModel.self) private var model
    @State private var on = false

    var body: some View {
        Section {
            if HealthSync.isCompiled {
                Toggle("Sincronizar con Salud", isOn: $on)
                    .disabled(!HealthSync.isAvailable)
                    .onChange(of: on) { _, value in
                        if value != model.healthOn { Task { await model.setHealth(value); on = model.healthOn } }
                    }
                    .accessibilityIdentifier("salud")
                if on {
                    Button("Leer Salud ahora") { Task { await model.syncHealth() } }
                }
            } else {
                Text("Esta copia de la app se instaló sin Apple Salud. En el README se explica cómo activarlo.")
                    .font(.subheadline)
            }
            if !model.healthMessage.isEmpty { Text(model.healthMessage).font(.footnote).foregroundStyle(Theme.muted) }
        } header: {
            Text("Apple Salud")
        } footer: {
            Text("Lee las carreras, salidas en bici y entrenos de fuerza que tu reloj guarda en Salud, y guarda en "
                + "Salud los entrenos de fuerza que terminas aquí (si el reloj no los grabó ya).")
        }
        .onAppear { on = model.healthOn }
    }
}
