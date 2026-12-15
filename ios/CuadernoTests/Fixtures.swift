import Foundation
@testable import Cuaderno

/// Datos de prueba: el PLAN que va dentro de la app y una copia de seguridad hecha en la web.
enum Fixtures {
    static var bundle: Bundle { Bundle(for: Marker.self) }

    static var plan: Plan {
        let url = Bundle.main.url(forResource: "plan", withExtension: "json")!
        return try! PlanLoader.decode(String(contentsOf: url, encoding: .utf8))
    }

    static var webExport: String {
        try! String(contentsOf: bundle.url(forResource: "web-export", withExtension: "json")!, encoding: .utf8)
    }

    static func item(_ id: String) -> Item { plan.itemsById[id]! }

    private final class Marker {}
}
