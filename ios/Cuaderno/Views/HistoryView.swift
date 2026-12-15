import SwiftUI

/// Pestaña Historial: lo apuntado, enviar la semana, importar y copia de seguridad.
struct HistoryView: View {
    @Environment(AppModel.self) private var model
    @State private var importing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Historial").font(Theme.display(28))
            tools
            if importing { ImportBox() }
            let sessions = model.notebook.sessions
            if sessions.isEmpty {
                Text("Aún no hay entrenos. Los que apuntes se guardan en este móvil; envíaselos a Ester desde aquí.")
                    .foregroundStyle(Theme.muted)
            }
            ForEach(sessions, id: \.id) { SessionCard(id: $0.id, session: $0.session) }
        }
    }

    private var tools: some View {
        VStack(spacing: 8) {
            Button("Enviar la semana a Ester") { Share.text(model.weekText()) }
            HStack(spacing: 8) {
                Button("Importar") { importing.toggle() }
                Button("Copia de seguridad") { Share.text(model.backupText()) }
            }
        }
        .buttonStyle(GhostButtonStyle())
    }
}

/// Pegar el código JSON (de la web o de otra copia) para añadir entrenos.
private struct ImportBox: View {
    @Environment(AppModel.self) private var model
    @State private var code = ""
    @State private var message = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topLeading) {
                TextEditor(text: $code)
                    .font(.footnote.monospaced())
                    .scrollContentBackground(.hidden)
                    .frame(height: 140)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .accessibilityIdentifier("codigo-importar")
                if code.isEmpty {
                    Text("Pega aquí el código que te pase Ester").foregroundStyle(Theme.muted)
                        .padding(.top, 8).padding(.leading, 5).allowsHitTesting(false)
                }
            }
            .padding(6)
            .background(Theme.surface, in: .rect(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.line))
            HStack(spacing: 8) {
                PasteButton(payloadType: String.self) { code = $0.first ?? code }
                    .labelStyle(.titleAndIcon)
                    .buttonBorderShape(.roundedRectangle(radius: 10))
                    .tint(Theme.muted)
                    .frame(minHeight: 54)
                Button("Importar") {
                    hideKeyboard()
                    message = model.importCode(code)
                    if message.hasPrefix("Importados") { code = "" }
                }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("importar-confirmar")
            }
            if !message.isEmpty { Text(message).font(.subheadline).foregroundStyle(Theme.muted) }
        }
    }
}

private struct SessionCard: View {
    @Environment(AppModel.self) private var model
    @State private var confirming = false
    var id: String
    var session: Session

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(session.day)
                    .font(Theme.display(16)).foregroundStyle(Theme.surface)
                    .frame(width: 28, height: 28).background(Theme.day(session.day), in: .circle)
                Text(Format.date(session.date)).bold()
                Text(model.plan?.day(session.day)?.name ?? "").font(.subheadline).foregroundStyle(Theme.muted)
                    .lineLimit(1)
                Spacer()
                Button("Borrar", role: .destructive) { confirming = true }
                    .font(.subheadline).foregroundStyle(Theme.warn)
                    .frame(minWidth: 64, minHeight: 40)
            }
            if let feel = session.feel, Format.feel.indices.contains(feel - 1) {
                Text("Sensación: \(Format.feel[feel - 1])\(session.finishedAt != nil ? "" : " · sin terminar")")
                    .font(.subheadline).foregroundStyle(Theme.muted)
            }
            let lines = session.log.filter { $0.entries.contains(where: \.isFilled) }
            if lines.isEmpty {
                Text("Sin series apuntadas").font(.subheadline).foregroundStyle(Theme.muted)
            }
            ForEach(lines, id: \.id) { line in
                let item = model.plan?.itemsById[line.id]
                (Text("\(item?.short ?? item?.name ?? line.id): ").bold() + Text(Format.entries(item, line.entries)))
                    .font(.subheadline).monospacedDigit()
            }
            if !session.notes.isEmpty { Text("“\(session.notes)”").font(.subheadline) }
        }
        .card()
        .confirmationDialog("¿Borrar este entreno?", isPresented: $confirming, titleVisibility: .visible) {
            Button("Borrar", role: .destructive) { model.delete(id) }
            Button("Cancelar", role: .cancel) {}
        }
    }
}
