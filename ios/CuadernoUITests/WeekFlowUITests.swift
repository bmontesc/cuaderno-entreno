import XCTest

/// La semana en Hoy: ver otro día, mover y deshacer, hacer otra sesión, saltar y celebrar al
/// terminar.
/// Usa los datos de ejemplo, o una copia de otra carpeta con SOURCE_DIR (nunca la carpeta
/// original).
final class WeekFlowUITests: XCTestCase {
    private let app = XCUIApplication()
    private var env: [String: String] { ProcessInfo.processInfo.environment }
    private var today: String { env["HOY"] ?? "2026-12-17" }

    override func setUp() {
        continueAfterFailure = false
        app.launchArguments += ["-AppleLanguages", "(es)", "-AppleLocale", "es_ES"]
    }

    func testWeekMovesSkipAndCelebrate() throws {
        app.launchEnvironment["CUADERNO_CARPETA"] = try dataCopy()
        app.launchEnvironment["CUADERNO_HOY"] = today
        app.launch()
        XCTAssertTrue(app.staticTexts["progreso-semana"].waitForExistence(timeout: 8))
        shot("19-hoy-semana")
        moveFromAnotherDay()
        chooseAnother()
        skipAndUndo()
        doLeftoverAndFinish()
    }

    /// Ver otro día y mover una de sus sesiones con el menú, y deshacer.
    private func moveFromAnotherDay() {
        app.descendants(matching: .any)["dia-\(addDays(today, 2))"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Volver a hoy"].waitForExistence(timeout: 3))
        shot("20-otro-dia")
        let options = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'opciones-'"))
        if options.firstMatch.exists {
            options.firstMatch.tap()
            shot("21-opciones")
            app.buttons["Mover a…"].tap()
            shot("22-mover-a")
            let name = dayName(addDays(today, 3))
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch.tap()
            XCTAssertTrue(app.buttons["deshacer"].waitForExistence(timeout: 3))
            shot("23-deshacer")
            app.buttons["deshacer"].tap()
        }
        app.buttons["Volver a hoy"].tap()
    }

    /// Hacer otra sesión en lugar de la de hoy (solo se mira la lista).
    private func chooseAnother() {
        let other = app.buttons["hacer-otra"]
        scrollTo(other)
        guard other.exists else { return }
        other.tap()
        XCTAssertTrue(app.navigationBars["¿Qué hacemos hoy?"].waitForExistence(timeout: 3))
        shot("24-hacer-otra")
        app.buttons["Cerrar"].tap()
    }

    /// Saltar la de hoy con un motivo, y deshacer.
    private func skipAndUndo() {
        let move = app.buttons["mover-hoy"]
        scrollTo(move)
        move.tap()
        app.buttons["Saltar…"].tap()
        XCTAssertTrue(app.buttons["confirmar-saltar"].waitForExistence(timeout: 3))
        app.buttons["Sin tiempo"].tap()
        shot("25-saltar")
        app.buttons["confirmar-saltar"].tap()
        app.swipeDown()
        app.swipeDown()
        shot("26-saltada")
        XCTAssertTrue(app.buttons["deshacer"].waitForExistence(timeout: 3))
        app.buttons["deshacer"].tap()
    }

    /// Lo que quedó de otro día: hacerlo hoy, terminar y ver la celebración.
    private func doLeftoverAndFinish() {
        app.swipeDown()
        let leftover = app.buttons["hacer-hoy-pendiente"]
        if leftover.waitForExistence(timeout: 2) { leftover.tap() }
        let finish = app.buttons["terminar"]
        scrollTo(finish)
        finish.tap()
        XCTAssertTrue(app.staticTexts["celebracion"].waitForExistence(timeout: 3))
        sleep(2)
        shot("27-celebracion")
        app.buttons["seguir"].tap()
        XCTAssertTrue(app.buttons["seguir"].waitForNonExistence(timeout: 3))
        for _ in 0..<6 { app.swipeDown(velocity: .fast) }
        shot("28-hoy-hecha")
    }

    // MARK: - Ayudas

    private var dir: String { env["SCREENSHOT_DIR"] ?? NSTemporaryDirectory() }

    /// Copia de los ejemplos (o de SOURCE_DIR) a una carpeta nueva.
    private func dataCopy() throws -> String {
        let examples = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Examples")
        let src = env["SOURCE_DIR"].map { URL(fileURLWithPath: $0) } ?? examples
        let dest = URL(fileURLWithPath: env["DATA_DIR"] ?? NSTemporaryDirectory())
            .appendingPathComponent("Cuaderno-semana")
        try? FileManager.default.removeItem(at: dest)
        try FileManager.default.copyItem(at: src, to: dest)
        return dest.path
    }

    private func addDays(_ iso: String, _ n: Int) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: f.date(from: iso)!.addingTimeInterval(Double(n) * 86_400 + 3_600))
    }

    private func dayName(_ iso: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "es_ES")
        f.dateFormat = "yyyy-MM-dd"
        let d = f.date(from: iso)!
        f.dateFormat = "EEEE"
        return f.string(from: d)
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
