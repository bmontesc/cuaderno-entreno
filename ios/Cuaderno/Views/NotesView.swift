import SwiftUI

/// Notas libres para el coach (log/notes) y lo que ha escrito el coach (coach/).
struct NotesView: View {
    @Environment(AppModel.self) private var model
    @State private var text = ""
    @State private var message = ""

    var body: some View {
        Text("Notas").font(Theme.display(30))
        VStack(alignment: .leading, spacing: 8) {
            TextField("Escribe algo para tu coach…", text: $text, axis: .vertical)
                .lineLimit(3...10)
                .padding(10)
                .background(Theme.sunk, in: .rect(cornerRadius: 10))
                .accessibilityIdentifier("nota-nueva")
            Button("Guardar nota") {
                hideKeyboard()
                do {
                    try model.addNote(text)
                    text = ""
                    message = "Guardada. Tu coach la verá en log/notes."
                } catch { message = "No se pudo guardar: \(error.localizedDescription)" }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            if !message.isEmpty { Text(message).font(.footnote).foregroundStyle(Theme.muted) }
        }
        .card()
        ForEach(model.data.notes) { note in
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(noteDate(note.id)).font(.footnote).foregroundStyle(Theme.muted)
                    Spacer()
                    Button("Borrar", role: .destructive) { try? model.deleteNote(note) }
                        .font(.footnote).foregroundStyle(Theme.warn)
                }
                Text(note.text)
            }
            .card()
        }
        let coach = model.data.coachTexts
        if !coach.isEmpty {
            Text("Del coach").font(Theme.display(24)).padding(.top, 8)
            ForEach(coach) { MarkdownText(text: $0.text).card() }
        }
    }

    /// "2026-12-12T21-10-00.md" → "sáb, 12 dic · 21:10".
    private func noteDate(_ name: String) -> String {
        let parts = name.replacingOccurrences(of: ".md", with: "").split(separator: "T")
        guard parts.count == 2 else { return name }
        let time = parts[1].split(separator: "-").prefix(2).joined(separator: ":")
        return "\(Format.date(String(parts[0]))) · \(time)"
    }
}
