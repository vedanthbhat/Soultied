import XCTest

/*
 * The app used by hand, on video. GitHub runs each of these on a simulated iPhone while it records the screen
 * (.github/workflows/native-check.yml), and keeps the recordings and the CHECK lines on the native-check branch.
 * Everything happens in the demo room, so nothing's saved and nobody's told.
 */
class Check: XCTestCase {
    let app = XCUIApplication()
    var bad: [String] = []

    override func setUp() {
        continueAfterFailure = true
        Touches.dontWaitForQuiet()
    }

    override func tearDown() {
        XCTAssertTrue(bad.isEmpty, bad.joined(separator: "; "))
        if app.state != .runningForeground { say("the app is still open", false, "state \(app.state.rawValue)") }
    }

    func say(_ what: String, _ ok: Bool, _ detail: String = "") {
        print("CHECK \(ok ? "ok  " : "FAIL") \(name) \(what) \(detail)")
        if !ok { bad.append(what) }
    }

    func open(_ args: String...) {
        app.launchArguments = ["-demo", "-noIntro"] + args
        app.launch()
        pause(3)
    }

    func pause(_ s: Double) { RunLoop.current.run(until: Date().addingTimeInterval(s)) }

    func el(_ label: String) -> XCUIElement { app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch }
    func starting(_ s: String) -> XCUIElement { app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", s)).firstMatch }

    /// the middle of something on screen (or a place in it, 0 to 1 each way)
    func at(_ e: XCUIElement, _ u: Double = 0.5, _ v: Double = 0.5) -> CGPoint {
        let f = e.frame
        return CGPoint(x: f.minX + f.width * u, y: f.minY + f.height * v)
    }

    /// a finger down at a point and held there, dead still
    @discardableResult
    func hold(_ p: CGPoint, _ secs: Double, wait: Bool = true) -> Bool {
        Touches.play([[[p.x, p.y, 0], [p.x, p.y, secs]].map { $0.map { NSNumber(value: Double($0)) } }], wait: wait)
    }

    @discardableResult
    func fingers(_ f: [[(CGPoint, Double)]], wait: Bool = true) -> Bool {
        Touches.play(f.map { $0.map { [NSNumber(value: Double($0.0.x)), NSNumber(value: Double($0.0.y)), NSNumber(value: $0.1)] } }, wait: wait)
    }

    func tap(_ x: Double, _ y: Double) {
        let w = app.windows.firstMatch.frame
        hold(CGPoint(x: w.width * x, y: w.height * y), 0.06)
    }

    /// taps something if it's there
    @discardableResult
    func press(_ label: String, wait: Double = 2) -> Bool {
        let e = el(label)
        guard e.waitForExistence(timeout: wait) else {
            print("CHECK note \(name) no \"\(label)\"")
            return false
        }
        hold(at(e), 0.06)
        return true
    }

    /// up the page and back, slowly enough to look at
    func scroll(_ times: Int = 3) {
        let w = app.windows.firstMatch.frame
        for _ in 0..<times {
            fingers([[(CGPoint(x: w.midX, y: w.height * 0.72), 0), (CGPoint(x: w.midX, y: w.height * 0.25), 0.45), (CGPoint(x: w.midX, y: w.height * 0.25), 0.6)]])
            pause(1.1)
        }
        for _ in 0..<times { fingers([[(CGPoint(x: w.midX, y: w.height * 0.3), 0), (CGPoint(x: w.midX, y: w.height * 0.8), 0.2)]]) }
        pause(0.6)
    }

    /* the climbing games say where you are (Probe.swift) */

    func probe() -> [String: Int] {
        var out: [String: Int] = [:]
        for p in app.staticTexts["probe"].label.split(separator: " ") {
            let kv = p.split(separator: "=")
            if kv.count == 2, let n = Int(kv[1]) { out[String(kv[0])] = n }
        }
        return out
    }

    func untilLive(_ secs: Double = 25) -> Bool {
        let end = Date().addingTimeInterval(secs)
        while Date() < end {
            if probe()["live"] == 1 { return true }
            pause(0.2)
        }
        return false
    }
}

/// the three climbing games' buttons, pressed every way a thumb does
class Pads: Check {
    func climb(_ game: String, _ more: [String] = []) {
        app.launchArguments = ["-demo", "-noIntro", "-probe", "-game", game, "-invite"] + more
        app.launch()
        let right = el("Run right"), left = el("Run left"), jump = el("Jump")
        guard right.waitForExistence(timeout: 30) else { return say("the buttons are there", false) }

        // a thumb already down when "go" comes
        let early = at(right)
        hold(early, 12, wait: false)
        let live = untilLive()
        say("the game starts", live)
        guard live else { return }
        pause(0.5)
        say("a thumb already down when it starts runs", probe()["dir"] == 1, "\(probe())")
        pause(12)
        say("lifting it stops you", probe()["dir"] == 0, "\(probe())")

        // held dead still, in the middle and out at the edges of each button
        for (e, dir, side) in [(left, -1, "left"), (right, 1, "right")] {
            for (u, v, place) in [(0.5, 0.5, "middle"), (0.5, 0.93, "bottom"), (0.1, 0.5, "outer side"), (0.5, 0.07, "top")] {
                let before = probe()["x"] ?? 0
                hold(at(e, u, v), 1.4, wait: false)
                pause(0.5)
                let p = probe()
                say("\(side) \(place): pressed", p["dir"] == dir, "\(p)")
                pause(1.6)
                let after = probe()
                say("\(side) \(place): moved, then stopped", after["dir"] == 0, "x \(before) to \(after["x"] ?? 0)")
            }
        }

        // from one to the other without lifting
        fingers([[(at(left), 0), (at(left), 1.2), (at(right), 1.35), (at(right), 3.2)]], wait: false)
        pause(0.5)
        say("slide: left first", probe()["dir"] == -1, "\(probe())")
        pause(1.3)
        say("slide: then right", probe()["dir"] == 1, "\(probe())")
        pause(2)
        say("slide: stopped", probe()["dir"] == 0, "\(probe())")

        // running and jumping with two thumbs
        let y0 = probe()["y"] ?? 0
        fingers([[(at(right), 0), (at(right), 2)], [(at(jump), 0.5), (at(jump), 0.6)], [(at(jump), 1.2), (at(jump), 1.3)]], wait: false)
        var high = y0
        for _ in 0..<6 { high = min(high, probe()["y"] ?? y0); pause(0.05) }
        say("running and jumping together", high < y0 - 4, "y \(y0), highest \(high)")
        pause(1.5)

        // interrupted with a thumb down: out of the app and back
        hold(at(right), 2.5, wait: false)
        pause(0.6)
        XCUIDevice.shared.press(.home)
        pause(3)
        app.activate()
        pause(1.5)
        say("coming back, nobody's running", probe()["dir"] == 0, "\(probe())")
        if probe()["live"] == 1 {
            hold(at(left), 1.5, wait: false)
            pause(0.5)
            say("coming back, the first press works", probe()["dir"] == -1, "\(probe())")
            pause(1.5)
        }
        for _ in 0..<6 {
            fingers([[(at(right), 0), (at(right), 0.8)], [(at(jump), 0.2), (at(jump), 0.3)]])
            fingers([[(at(left), 0), (at(left), 0.5)], [(at(jump), 0.1), (at(jump), 0.2)]])
        }
    }

    func testTied() { climb("tied") }
    func testTrapSwap() { climb("trapswap", ["-trapShot"]) }
    func testTrustFall() { climb("trustfall") }
}

/// every tab and the sheets off them, the way someone new would look round
class Around: Check {
    func testTabs() {
        open("-tab", "home")
        scroll(4)
        for t in ["Letters", "Watch together", "Play", "Us"] {
            say("tab \(t)", press(t))
            pause(1.5)
            scroll(t == "Us" ? 6 : 4)
        }
        say("back home", press("Home"))
        pause(2)
    }

    func testChat() {
        open("-open", "chat")
        pause(1)
        let box = app.textFields.firstMatch.exists ? app.textFields.firstMatch : app.textViews.firstMatch
        guard box.waitForExistence(timeout: 4) else { return say("somewhere to type", false) }
        hold(at(box), 0.06)
        pause(1.2)
        app.typeText("just checking this works, and that a longer message wraps nicely")
        pause(0.8)
        say("send", press("Send"))
        pause(2.5)
        scroll(1)
    }

    func testRoom() {
        for sheet in ["decor", "wall", "doodle", "voices", "countdown", "pet", "music", "me", "them"] {
            open("-open", sheet)
            scroll(2)
            say("\(sheet) opens", app.state == .runningForeground)
        }
    }

    func testLetter() {
        open("-tab", "letters")
        // the first answer to each question, whatever they are
        for _ in 0..<14 {
            tap(0.5, 0.62)
            pause(0.9)
        }
        scroll(2)
    }
}

/// a little of every other game, with taps and drags
class Games: Check {
    func game(_ g: String, _ secs: Int = 12, _ more: [String] = [], _ play: (Int) -> Void) {
        app.launchArguments = ["-demo", "-noIntro", "-game", g] + more
        app.launch()
        pause(more.contains("-invite") ? 8 : 3)
        for i in 0..<secs { play(i) }
        say("\(g) is still open", app.state == .runningForeground)
    }

    /// here and there on the board
    func poke(_ i: Int) {
        let xs = [0.3, 0.5, 0.7, 0.4, 0.6], ys = [0.45, 0.6, 0.5, 0.7, 0.55, 0.4, 0.65]
        tap(xs[i % xs.count], ys[i % ys.count])
        pause(0.7)
    }

    func testBoards() {
        for g in ["fireflies", "noughts", "boats", "ludo", "chess", "carrom"] { game(g, 7, []) { poke($0) } }
    }

    func testQuick() {
        for g in ["tug", "rps", "quickdraw", "copyme", "guesswho", "doodle"] { game(g, 9, ["-invite"]) { poke($0) } }
    }

    func testKitchen() {
        game("kitchen", 26, ["-invite"]) { poke($0) }
    }

    func testCoasters() {
        game("coasters", 10, ["-invite"]) { i in
            let w = app.windows.firstMatch.frame
            let a = CGPoint(x: w.width * 0.5, y: w.height * 0.72), b = CGPoint(x: w.width * (i % 2 == 0 ? 0.25 : 0.75), y: w.height * 0.62)
            fingers([[(a, 0), (b, 0.3), (a, 0.6), (b, 0.9)]])
        }
    }

    func ways(_ i: Int, _ labels: [String]) {
        let e = el(labels[i % labels.count])
        if e.exists { hold(at(e), 0.12) }
        pause(0.35)
    }

    func testSnackAndHalfway() {
        game("snack", 16, ["-invite"]) { ways($0, ["Go right", "Go down", "Go left", "Go up"]) }
        game("halfway", 16, ["-invite"]) { ways($0, ["Hop forward", "Hop forward", "Hop left", "Hop right"]) }
    }

    func testMoveIn() {
        game("movein", 18, ["-invite"]) { ways($0, ["Slide left", "Turn", "Slide right", "Drop"]) }
    }
}
