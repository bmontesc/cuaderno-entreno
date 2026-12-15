import Foundation

/// Apple Salud (opcional): leer los entrenos del reloj y guardar los de fuerza terminados.
extension AppModel {
    var healthOn: Bool {
        get { HealthSync.isCompiled && UserDefaults.standard.bool(forKey: "salud") }
        set { UserDefaults.standard.set(newValue, forKey: "salud") }
    }

    private var savedToHealth: Set<String> {
        get { Set(UserDefaults.standard.stringArray(forKey: "guardadosEnSalud") ?? []) }
        set { UserDefaults.standard.set(Array(newValue), forKey: "guardadosEnSalud") }
    }

    func setHealth(_ on: Bool) async {
        guard on else {
            healthOn = false
            healthMessage = "Salud desactivada."
            return
        }
        do {
            try await HealthSync().requestAccess()
            healthOn = true
            await syncHealth()
        } catch {
            healthMessage = "Salud no ha dado permiso (\(error.localizedDescription))."
        }
    }

    /// Lee los entrenos de las dos últimas semanas y los pasa al cuaderno.
    func syncHealth() async {
        guard healthOn, repo != nil else { return }
        do {
            let since = Calendar.current.date(byAdding: .day, value: -14, to: Date())!
            let found = HealthMapping.withoutDuplicates(try await HealthSync().activities(since: since), coros: data.activities)
            let changed = WatchSync.apply(found, to: data, source: "salud")
            for s in changed { try write(s, to: DataWriter.sessionPath(s)) }
            if !changed.isEmpty { reload() }
            let time = Date().formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
            healthMessage = "Salud al día (\(time))." + (changed.isEmpty ? "" : " \(changed.count) entrenos apuntados.")
        } catch {
            healthMessage = "Salud: no se pudo leer (\(error.localizedDescription))."
        }
    }

    /// Tras terminar: si el reloj no grabó el entreno de fuerza, se guarda en Salud.
    func saveFinishedToHealth(_ s: LogSession) async {
        guard healthOn, let span = HealthMapping.strengthToSave(s, alreadySaved: savedToHealth) else { return }
        do {
            try await HealthSync().saveStrength(start: span.start, end: span.end)
            savedToHealth.insert(s.id)
            healthMessage = "Entreno guardado en Salud."
        } catch {
            healthMessage = "No se pudo guardar en Salud (\(error.localizedDescription))."
        }
    }
}
