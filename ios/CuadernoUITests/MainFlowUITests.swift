import XCTest

/// Recorre la app como en el gimnasio: importa la copia de la web, apunta un día B dejando
/// campos vacíos, termina, estira y envía a Ester. Guarda capturas en SCREENSHOT_DIR.
final class MainFlowUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = false
        app.launchArguments += ["-AppleLanguages", "(es)", "-AppleLocale", "es_ES"]
        app.launch()
    }

    func testDayBFlow() throws {
        shot("01-entrenar")

        app.tabBars.buttons["Historial"].tap()
        app.buttons["Importar"].firstMatch.tap()
        UIPasteboard.general.string = try webExport()
        app.buttons["Pegar"].tap()
        app.buttons["importar-confirmar"].tap()
        XCTAssertTrue(app.staticTexts["Importados 2 entrenos."].waitForExistence(timeout: 3))
        shot("02-historial-importado")

        app.tabBars.buttons["Entrenar"].tap()
        app.buttons["dia-B"].tap()
        type("60", into: "in-B-dl-0-load")
        type("8", into: "in-B-dl-0-count")
        type("3", into: "in-B-pull-0-count")
        app.buttons["Listo"].firstMatch.tap()
        app.buttons["hecha-B-dl-0"].tap()
        XCTAssertTrue(app.staticTexts["Descanso".uppercased()].waitForExistence(timeout: 2))
        app.swipeUp(velocity: .slow)
        shot("03-dia-b")
        app.buttons["Parar"].tap()

        scrollTo(app.buttons["Terminar entreno"])
        app.buttons["Bien"].tap()
        app.textViews.firstMatch.tap()
        app.textViews.firstMatch.typeText("Rodilla bien")
        app.buttons["Listo"].firstMatch.tap()
        shot("04-como-ha-ido")
        app.buttons["Terminar entreno"].tap()

        XCTAssertTrue(app.staticTexts["Estiramientos"].waitForExistence(timeout: 3))
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH '▶'")).firstMatch.tap()
        shot("05-estirar-temporizador")
        app.buttons["Parar"].tap()

        app.tabBars.buttons["Historial"].tap()
        shot("06-historial")
        app.tabBars.buttons["Plan"].tap()
        shot("07-plan")

        app.tabBars.buttons["Entrenar"].tap()
        scrollTo(app.buttons["Enviar a Ester"])
        app.buttons["Enviar a Ester"].tap()
        let copy = app.descendants(matching: .any)["Copiar"].firstMatch
        if !copy.waitForExistence(timeout: 10) {
            try? app.debugDescription.write(toFile: dir + "/share-debug.txt", atomically: true, encoding: .utf8)
        }
        XCTAssertTrue(copy.exists)
        shot("08-enviar-a-ester")
        app.swipeDown(velocity: .fast)
    }

    // MARK: - Ayudas

    private var dir: String { ProcessInfo.processInfo.environment["SCREENSHOT_DIR"] ?? NSTemporaryDirectory() }

    private func webExport() throws -> String {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("CuadernoTests/web-export.json")
        return try String(contentsOf: url, encoding: .utf8)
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
