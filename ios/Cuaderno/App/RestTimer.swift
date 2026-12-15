import Observation
import UIKit

/// El temporizador de descanso y de estiramientos que sale abajo.
@MainActor @Observable
final class RestTimer {
    private(set) var label = "Descanso"
    private(set) var left = 0
    private(set) var visible = false { didSet { UIApplication.shared.isIdleTimerDisabled = visible } }

    private var end = Date()
    private var next: (() -> Void)?
    private var task: Task<Void, Never>?

    /// Arranca una cuenta atrás. `next` se lanza al acabar (el segundo lado de un estiramiento).
    func start(_ label: String, seconds: Int, then next: (() -> Void)? = nil) {
        guard seconds > 0 else { return }
        self.label = label
        self.next = next
        end = Date().addingTimeInterval(TimeInterval(seconds))
        visible = true
        run()
    }

    func addFifteen() {
        end = max(end, Date()).addingTimeInterval(15)
        run()
    }

    func stop() {
        task?.cancel()
        next = nil
        visible = false
    }

    private func run() {
        task?.cancel()
        tick()
        task = Task { [weak self] in
            while !Task.isCancelled, let self, self.left > 0 {
                try? await Task.sleep(for: .milliseconds(250))
                if !Task.isCancelled { self.tick() }
            }
        }
    }

    private func tick() {
        left = max(0, Int(end.timeIntervalSinceNow.rounded(.up)))
        guard left == 0 else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        if let next {
            self.next = nil
            return next()
        }
        label = "¡Vamos!"
        let finishedAt = end
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.5))
            if let self, self.end == finishedAt, Date() >= self.end { self.visible = false }
        }
    }
}
