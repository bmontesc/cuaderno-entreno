import SwiftUI

/// "¿Cómo ha ido?": sensación, notas, terminar y compartir el resumen.
struct FinishCard: View {
    @Environment(AppModel.self) private var model
    @State private var justSaved = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("¿Cómo ha ido?").font(Theme.display(22))
            ViewThatFits {
                HStack(spacing: 6) { ForEach(0..<5, id: \.self, content: chip) }
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) { ForEach(0..<3, id: \.self, content: chip) }
                    HStack(spacing: 6) { ForEach(3..<5, id: \.self, content: chip) }
                }
            }
            TextField("Notas para tu coach: molestias, qué te costó…",
                      text: Binding(get: { model.current?.notes ?? "" }, set: { model.setNotes($0) }), axis: .vertical)
                .lineLimit(3...8)
                .padding(10)
                .background(Theme.sunk, in: .rect(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.line))
                .accessibilityIdentifier("notas")
            Button(title) { finish() }.buttonStyle(PrimaryButtonStyle()).accessibilityIdentifier("terminar")
            Button("Compartir resumen") { Share.text(model.summaryToSend()) }.buttonStyle(GhostButtonStyle())
        }
        .card()
    }

    private var title: String {
        if justSaved { return "Guardado ✓" }
        return model.current?.isFinished == true ? "Terminado ✓ (guardar cambios)" : "Terminar entreno"
    }

    private func chip(_ i: Int) -> some View {
        let on = model.current?.feel == i + 1
        return Button(Format.feel[i]) { model.setFeel(i + 1) }
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 12)
            .frame(minHeight: 40)
            .foregroundStyle(on ? Theme.bg : Theme.ink)
            .background(on ? Theme.ink : Theme.surface, in: .capsule)
            .overlay(Capsule().stroke(on ? Theme.ink : Theme.line))
            .buttonStyle(.plain)
            .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func finish() {
        hideKeyboard()
        model.finish()
        justSaved = true
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            justSaved = false
        }
    }
}
