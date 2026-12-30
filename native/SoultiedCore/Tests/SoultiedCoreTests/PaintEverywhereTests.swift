import XCTest
@testable import SoultiedCore

/// The climbing games, painted from every height, on short screens and tall ones, in every look: the camera can stop
/// anywhere, and none of those places may ask for a range that runs backwards (that stops the app).
final class PaintEverywhereTests: XCTestCase {
    private let painter = PlatformArt.Painter()

    /// from under the bottom of the level to over its top
    private func sweep(_ level: Platform.Level, _ theme: PlatformArt.Theme, heights: [Int] = [417], step: Int = 9, _ more: (inout PlatformArt.Frame, Int) -> Void) {
        for height in heights {
            for (n, cam) in stride(from: -80, through: level.height * PlatformArt.T + 40, by: step).enumerated() {
                let top = Double(cam) / Double(PlatformArt.S)
                var fr = PlatformArt.Frame(level: level, theme: theme, top: top, height: height, t: Double(n) * 0.13, clock: Double(n) * 0.37)
                let mid = top + Double(height) / Double(PlatformArt.S) * Double(n % 5) / 4
                fr.runners = [
                    PlatformArt.Runner(look: Wardrobe.defaultA, x: 40, y: mid, vx: 30, vy: n % 2 == 0 ? -90 : 90, g: n % 3 == 0, f: 1, walk: Double(n)),
                    PlatformArt.Runner(look: Wardrobe.defaultB, x: 90, y: mid - 12, vx: 0, vy: 0, g: true, f: -1, walk: 0),
                ]
                more(&fr, n)
                XCTAssertEqual(painter.paint(fr).h, height)
            }
        }
    }

    /// Trap Swap: each round's flavour on every course, with the chocolate anywhere from over the screen to under it
    func testTrapSwap() {
        for n in 0..<TrapSwap.courseCount {
            let L = TrapSwap.course(n)
            sweep(L.level, PlatformArt.trapTheme(n), heights: n == 0 ? [240, 342, 417, 640] : [417]) { fr, i in
                fr.rising = fr.top + Double(fr.height) / Double(PlatformArt.S) * (Double(i % 9) / 6 - 0.2)
                fr.runners[0].dizzy = i % 2 == 0 ? 0.6 : 0
            }
        }
    }

    /// Tied: every floor, with its thread and its water
    func testTied() {
        for f in Tied.allFloors {
            sweep(f.level, PlatformArt.theme(f), step: 23) { fr, i in
                fr.rope = 26
                fr.t = Double(i) * 0.37 - 3   // (from the countdown on)
                fr.lit = f.dark ? 0.2 : nil
                fr.fuse = Double(i % 3) / 2
                fr.keepsake = f.keepsake
                fr.water = fr.top + Double(fr.height) / Double(PlatformArt.S) * (Double(i % 9) / 6 - 0.2)
                fr.door = Double(i % 4) / 3
            }
        }
    }

    /// Trust Fall: every level, as the one who sees the traps and as the one who doesn't
    func testTrustFall() {
        for L in TrustFall.allLevels {
            sweep(L.level, PlatformArt.trustTheme(L.index), step: 23) { fr, i in
                fr.trust = L
                fr.seer = i % 2 == 0
                fr.gates = Double(i % 4) / 3
            }
        }
    }
}
