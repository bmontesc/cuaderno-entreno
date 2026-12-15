import SwiftUI

/// "¿Cómo ha ido?": sensación, notas, terminar y enviar a Ester.
struct FinishBox: View {
    @Environment(AppModel.self) private var model
    @State private var justSaved = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("¿Cómo ha ido?").font(Theme.display(22))
            FlowChips(selected: model.session.feel) { model.setFeel($0) }
            ZStack(alignment: .topLeading) {
                TextEditor(text: Binding(get: { model.session.notes }, set: { model.setNotes($0) }))
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 90)
                if model.session.notes.isEmpty {
                    Text("Notas para Ester: molestias, qué te costó, qué cambiarías…")
                        .foregroundStyle(Theme.muted.opacity(0.8))
                        .padding(.top, 8).padding(.leading, 5)
                        .allowsHitTesting(false)
                }
            }
            .padding(6)
            .background(Theme.sunk, in: .rect(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.line))
            Button(finishTitle) { finish() }.buttonStyle(PrimaryButtonStyle())
            Button("Enviar a Ester") { Share.text(model.summaryToSend()) }.buttonStyle(GhostButtonStyle())
            Text(model.saveStatus).font(.footnote).foregroundStyle(Theme.muted)
        }
        .card()
    }

    private var finishTitle: String {
        if justSaved { return "Guardado. ¡A estirar!" }
        return model.session.finishedAt != nil ? "Terminado ✓ (guardar cambios)" : "Terminar entreno"
    }

    private func finish() {
        hideKeyboard()
        model.finish()
        justSaved = true
        Task {
            try? await Task.sleep(for: .seconds(0.9))
            justSaved = false
            model.tab = .stretch
        }
    }
}

/// Las cinco sensaciones, de "Muy fácil" a "Muy duro".
private struct FlowChips: View {
    var selected: Int?
    var choose: (Int) -> Void

    var body: some View {
        ViewThatFits {
            HStack(spacing: 6) { ForEach(0..<5, id: \.self, content: chip) }
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) { ForEach(0..<3, id: \.self, content: chip) }
                HStack(spacing: 6) { ForEach(3..<5, id: \.self, content: chip) }
            }
        }
    }

    private func chip(_ i: Int) -> some View {
        let on = selected == i + 1
        return Button(Format.feel[i]) { choose(i + 1) }
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 12)
            .frame(minHeight: 40)
            .foregroundStyle(on ? Theme.bg : Theme.ink)
            .background(on ? Theme.ink : Theme.surface, in: .capsule)
            .overlay(Capsule().stroke(on ? Theme.ink : Theme.line))
            .buttonStyle(.plain)
            .accessibilityAddTraits(on ? .isSelected : [])
    }
}
