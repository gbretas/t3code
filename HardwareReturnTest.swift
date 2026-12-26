import XCTest
final class T: XCTestCase {
  // App must already be on a thread. Sends with a hardware Return, then keeps typing.
  @MainActor func testReturnKeepsFocus() {
    let app = XCUIApplication(bundleIdentifier: ProcessInfo.processInfo.environment["APP"] ?? "com.t3tools.t3code.dev")
    app.activate()
    let box = app.textViews.firstMatch
    XCTAssertTrue(box.waitForExistence(timeout: 15))
    box.tap()
    sleep(1)
    for c in "first" { app.typeKey(String(c), modifierFlags: []) }
    sleep(1)
    print("HWKEY before-return value=\(String(describing: box.value)) focus=\(box.value(forKey: "hasKeyboardFocus") ?? "?")")
    app.typeKey("\n", modifierFlags: [])
    sleep(5)
    print("HWKEY after-return value=\(String(describing: box.value)) focus=\(box.value(forKey: "hasKeyboardFocus") ?? "?")")
    for c in "second" { app.typeKey(String(c), modifierFlags: []) }
    sleep(2)
    print("HWKEY after-typing value=\(String(describing: box.value)) focus=\(box.value(forKey: "hasKeyboardFocus") ?? "?")")
  }
}
