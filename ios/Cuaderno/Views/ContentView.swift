import SwiftUI

struct ContentView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        TabView(selection: $model.tab) {
            screen(TrainView()).tabItem { Label("Entrenar", systemImage: "dumbbell") }.tag(Tab.train)
            screen(HistoryView()).tabItem { Label("Historial", systemImage: "clock.arrow.circlepath") }
                .tag(Tab.hist)
            screen(StretchView()).tabItem { Label("Estirar", systemImage: "figure.cooldown") }.tag(Tab.stretch)
            screen(PlanView()).tabItem { Label("Plan", systemImage: "list.bullet.rectangle") }.tag(Tab.plan)
        }
        .tint(Theme.accent)
    }

    private func screen(_ content: some View) -> some View {
        ScrollView {
            content
                .padding(.horizontal, 16)
                .padding(.vertical, 18)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.bg)
        .foregroundStyle(Theme.ink)
        .safeAreaInset(edge: .bottom) { TimerBar() }
        .overlay(alignment: .top) {
            // Fondo detrás de la barra de estado, para que no se vea el texto al hacer scroll.
            GeometryReader { geo in
                Theme.bg.frame(height: geo.safeAreaInsets.top).ignoresSafeArea(edges: .top)
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Listo") { hideKeyboard() }
            }
        }
    }
}

@MainActor
func hideKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}

/// El temporizador que aparece abajo mientras cuenta.
struct TimerBar: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let timer = model.timer
        if timer.visible {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(timer.label.uppercased()).font(.caption.weight(.semibold)).tracking(1).opacity(0.75)
                    Text(Format.clock(timer.left)).font(Theme.display(40)).monospacedDigit()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Button("+15 s") { timer.addFifteen() }.buttonStyle(TimerButtonStyle())
                Button("Parar") { timer.stop() }.buttonStyle(TimerButtonStyle())
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .foregroundStyle(Theme.bg)
            .background(Theme.ink)
            .accessibilityElement(children: .contain)
        }
    }
}

private struct TimerButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .frame(minWidth: 64, minHeight: 48)
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.bg.opacity(0.4)))
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}
