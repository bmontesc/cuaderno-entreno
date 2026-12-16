import XCTest

/// Recorre la app con los datos de ejemplo (usuaria ficticia) y guarda capturas en SCREENSHOT_DIR.
final class MainFlowUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = false
        app.launchArguments += ["-AppleLanguages", "(es)", "-AppleLocale", "es_ES"]
    }

    /// Primera vez: bienvenida, carpeta solo en el iPhone y perfil.
    func testOnboarding() {
        app.launch()
        if !app.buttons["ELEGIR CARPETA EN ICLOUD DRIVE"].waitForExistence(timeout: 5) {
            try? app.debugDescription.write(toFile: dir + "/onboarding-debug.txt", atomically: true, encoding: .utf8)
            XCTFail("No sale la bienvenida")
        }
        shot("00-bienvenida")
        app.buttons["Usar solo este iPhone"].tap()
        let name = app.textFields["Nombre"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Prueba\n")
        shot("01-perfil")
        scrollTo(app.buttons["Guardar y empezar"])
        app.buttons["Guardar y empezar"].tap()
        XCTAssertTrue(app.staticTexts["Hola, Prueba"].waitForExistence(timeout: 5))
    }

    /// Jueves de fuerza B con rodilla 3/10 y energía baja: la app elige la versión de rodilla.
    func testDayWithCheckin() throws {
        app.launchEnvironment["CUADERNO_CARPETA"] = try exampleCopy()
        app.launchEnvironment["CUADERNO_HOY"] = "2026-12-17"
        app.launch()
        XCTAssertTrue(app.staticTexts["Hola, Marta Ejemplo"].waitForExistence(timeout: 8))
        shot("02-hoy-checkin")

        app.buttons["energia-2"].tap()
        let more = app.steppers["nivel-dolor"].buttons.element(boundBy: 1)
        for _ in 0..<3 { more.tap() }
        scrollTo(app.buttons["guardar-checkin"])
        app.buttons["guardar-checkin"].tap()
        let why = app.staticTexts["porque"]
        XCTAssertTrue(why.waitForExistence(timeout: 3))
        XCTAssertEqual(why.label, "Rodilla con dolor 3/10: versión que cuida la rodilla.")
        app.swipeDown()
        shot("03-hoy-variante")

        type("60", into: "in-peso-muerto-0-load")
        type("6", into: "in-peso-muerto-0-count")
        app.buttons["Listo"].firstMatch.tap()
        app.buttons["hecha-peso-muerto-0"].tap()
        XCTAssertTrue(app.staticTexts["DESCANSO"].waitForExistence(timeout: 2))
        shot("04-sesion-descanso")
        app.buttons["Parar"].tap()

        scrollTo(app.buttons["terminar"])
        app.buttons["Bien"].tap()
        app.textFields["notas"].tap()
        app.textFields["notas"].typeText("La rodilla aguanta")
        app.buttons["Listo"].firstMatch.tap()
        app.buttons["terminar"].tap()
        XCTAssertTrue(app.buttons["seguir"].waitForExistence(timeout: 3))
        shot("05-terminar")
        app.buttons["seguir"].tap()
        XCTAssertTrue(app.buttons["seguir"].waitForNonExistence(timeout: 3))
        app.buttons["Compartir resumen"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["Copiar"].firstMatch.waitForExistence(timeout: 10))
        shot("06-compartir")
        app.swipeDown(velocity: .fast)

        tab("Semana", shot: "07-semana")
        tab("Objetivos", shot: "08-objetivos")
        app.swipeUp()
        app.swipeUp()
        shot("09-objetivos-hitos")
        tab("Notas", shot: nil)
        app.textFields["nota-nueva"].tap()
        app.textFields["nota-nueva"].typeText("¿Podemos cambiar el jueves por el viernes?")
        app.buttons["GUARDAR NOTA"].tap()
        shot("10-notas")
        tab("Ajustes", shot: "11-ajustes")
    }

    /// Actividades de COROS (de los datos de ejemplo) e insights.
    func testActivitiesAndInsights() throws {
        app.launchEnvironment["CUADERNO_CARPETA"] = try exampleCopy()
        app.launchEnvironment["CUADERNO_HOY"] = "2026-12-17"
        app.launch()
        XCTAssertTrue(app.staticTexts["Hola, Marta Ejemplo"].waitForExistence(timeout: 8))
        tab("Actividades", shot: "12-actividades")
        app.staticTexts["Rodaje suave"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Parciales"].waitForExistence(timeout: 5))
        sleep(3)
        shot("13-actividad-mapa")
        app.swipeUp()
        shot("14-actividad-parciales")
        tab("Insights", shot: "15-insights")
        XCTAssertTrue(app.staticTexts["Rodaje suave demasiado rápido"].exists)
    }

    /// Apple Salud: pedir permiso (solo si la app se compiló con HEALTHKIT = YES).
    func testHealthPermission() throws {
        app.launchEnvironment["CUADERNO_CARPETA"] = try exampleCopy()
        app.launchEnvironment["CUADERNO_HOY"] = "2026-12-17"
        app.launch()
        XCTAssertTrue(app.staticTexts["Hola, Marta Ejemplo"].waitForExistence(timeout: 8))
        tab("Ajustes", shot: nil)
        let toggle = app.switches["salud"]
        scrollTo(toggle)
        guard toggle.exists else { throw XCTSkip("Compilada sin Apple Salud (HEALTHKIT = NO)") }
        shot("16-ajustes-coros-salud")
        toggle.switches.firstMatch.tap()
        let allowAll = app.cells["UIA.Health.AuthSheet.AllCategoryButton"]
        if !allowAll.waitForExistence(timeout: 10) {
            shot("17-debug")
            try? app.debugDescription.write(toFile: dir + "/salud-debug.txt", atomically: true, encoding: .utf8)
            XCTFail("No sale la hoja de permisos de Salud")
        }
        shot("17-salud-permiso")
        XCTAssertTrue(app.staticTexts["¿Permitir que Cuaderno acceda a los datos de la app Salud?"].exists)
        app.swipeUp()
        shot("18-salud-permiso-escritura")
        // «Continuar» es de una hoja del sistema que XCUITest no puede pulsar en el simulador:
        // aquí se comprueba que se pide el permiso con nuestros textos; la lectura se prueba en HealthTests.
    }

    // MARK: - Ayudas

    private var dir: String { ProcessInfo.processInfo.environment["SCREENSHOT_DIR"] ?? NSTemporaryDirectory() }

    /// Copia ios/Examples a una carpeta nueva y devuelve su ruta (la app la usa como carpeta de datos).
    private func exampleCopy() throws -> String {
        let src = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Examples")
        let dest = URL(fileURLWithPath: ProcessInfo.processInfo.environment["DATA_DIR"] ?? NSTemporaryDirectory())
            .appendingPathComponent("Cuaderno-prueba")
        try? FileManager.default.removeItem(at: dest)
        try FileManager.default.copyItem(at: src, to: dest)
        return dest.path
    }

    /// Con más de 5 pestañas, iOS mete las últimas en «Más».
    private func tab(_ name: String, shot name2: String?) {
        let direct = app.tabBars.buttons[name]
        if direct.exists {
            direct.tap()
        } else {
            app.tabBars.buttons["Más"].tap()
            app.staticTexts[name].firstMatch.tap()
        }
        if let name2 { shot(name2) }
    }

    private func type(_ text: String, into id: String) {
        let field = app.textFields[id]
        scrollTo(field)
        field.tap()
        field.typeText(text)
    }

    private func scrollTo(_ element: XCUIElement) {
        var tries = 0
        while !element.isHittable && tries < 12 {
            app.swipeUp(velocity: .slow)
            tries += 1
        }
    }

    private func shot(_ name: String) {
        let png = XCUIScreen.main.screenshot().pngRepresentation
        try? png.write(to: URL(fileURLWithPath: dir).appendingPathComponent(name + ".png"))
    }
}
