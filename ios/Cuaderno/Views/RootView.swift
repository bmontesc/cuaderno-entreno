import SwiftUI

/// Primera vez: elegir carpeta y crear el perfil. Después, las pestañas.
struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        Group {
            if model.hasFolder && !model.needsProfile {
                tabs
            } else {
                OnboardingView()
            }
        }
        .tint(Theme.accent)
        .overlay(alignment: .bottom) {
            UndoToast().padding(.bottom, 58)
                .animation(Motion.snappy(reduce), value: model.undo)
        }
        .overlay {
            if let c = model.celebration { CelebrationView(c: c).transition(.opacity) }
        }
        .animation(Motion.snappy(reduce), value: model.celebration)
        .onChange(of: phase) { _, now in
            if now == .active {
                model.today = AppModel.currentDay()
                Task { await model.sync() }
            }
        }
    }

    private var tabs: some View {
        @Bindable var model = model
        return TabView(selection: $model.tab) {
            Screen { TodayView() }.tabItem { Label("Hoy", systemImage: "figure.strengthtraining.traditional") }
                .tag(Tab.today)
            Screen { WeekView() }.tabItem { Label("Semana", systemImage: "calendar") }.tag(Tab.week)
            Screen { GoalsView() }.tabItem { Label("Objetivos", systemImage: "target") }.tag(Tab.goals)
            ActivitiesView().tabItem { Label("Actividades", systemImage: "map") }.tag(Tab.activities)
            Screen { InsightsView() }.tabItem { Label("Insights", systemImage: "lightbulb") }.tag(Tab.insights)
            Screen { NotesView() }.tabItem { Label("Notas", systemImage: "text.bubble") }.tag(Tab.notes)
            SettingsView().tabItem { Label("Ajustes", systemImage: "gearshape") }.tag(Tab.settings)
        }
        .sheet(item: $model.skipping) { SkipSheet(s: $0) }
    }
}

/// Fondo, márgenes, temporizador abajo y botón para cerrar el teclado.
struct Screen<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) { content }
                .padding(.horizontal, 16)
                .padding(.vertical, 18)
                .frame(maxWidth: 560, alignment: .leading)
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

/// Texto en markdown (mensajes del coach), con párrafos y listas sencillas.
struct MarkdownText: View {
    var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(text.components(separatedBy: "\n").enumerated()), id: \.offset) { _, line in
                if line.hasPrefix("#") {
                    Text(line.drop { $0 == "#" }.trimmingCharacters(in: .whitespaces)).font(Theme.display(20))
                } else if !line.trimmingCharacters(in: .whitespaces).isEmpty {
                    Text(inline(line))
                }
            }
        }
    }

    private func inline(_ line: String) -> AttributedString {
        let bullet = line.hasPrefix("- ") ? "• " + line.dropFirst(2) : line
        return (try? AttributedString(markdown: bullet)) ?? AttributedString(bullet)
    }
}
