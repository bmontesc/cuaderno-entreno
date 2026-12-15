import Foundation

/// Historial, enviar la semana, importar y copia de seguridad.
extension AppModel {
    func lastDone(_ day: Day) -> String {
        let last = notebook.sessions.first {
            $0.session.day == day.id && $0.session.date <= date && $0.id != Notebook.id(date: date, day: day.id)
        }
        guard let last else { return day.optional == true ? "Opcional" : "Sin hacer aún" }
        let ago = Format.daysAgo(last.session.date)
        return ago == 0 ? "Hoy" : "Hace \(ago) d"
    }

    func weekText() -> String {
        plan.map { notebook.weekSummary(plan: $0) } ?? "Esta semana no he apuntado nada."
    }

    func backupText() -> String { notebook.json.stringify() }

    /// Devuelve el mensaje para la pantalla, igual que la web.
    func importCode(_ text: String) -> String {
        var copy = notebook
        guard let n = try? copy.importCode(text) else { return "Ese código no es válido. Cópialo entero otra vez." }
        do {
            try storage.save(copy)
        } catch {
            return "No se pudo guardar en el móvil."
        }
        notebook = copy
        if dayId != nil, !touched { loadSession() }
        return "Importados \(n) entrenos."
    }

    func delete(_ id: String) {
        var copy = notebook
        copy.delete(id)
        guard (try? storage.save(copy)) != nil else { return }
        notebook = copy
        if id == currentId { loadSession() }
    }
}
