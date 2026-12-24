import SwiftUI

/// -probe   a line over each climbing game saying what it's really doing (where you are, which way the pads say),
/// so the checks on GitHub (native/SoultiedCheck) can press a button and see that you moved. Never on for anyone else.
enum Probe {
    static let on = Launch.args.contains("-probe")
    static var line = "-"

    /// the last few things the buttons were told: down, up, taken (by iOS), gone (off the screen)
    static var touches: [String] = []
    static func touch(_ what: String) {
        guard on else { return }
        touches = Array((touches + [what]).suffix(4))
    }

    static func climber(x: Double, y: Double, dir: Int, live: Bool, floor: Int) {
        guard on else { return }
        line = "x=\(Int(x)) y=\(Int(y)) dir=\(dir) live=\(live ? 1 : 0) floor=\(floor) \(touches.joined(separator: ">"))"
    }
}

struct ProbeLine: View {
    let now: Double
    var body: some View {
        if Probe.on {
            Text(Probe.line)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(.white)
                .padding(3)
                .background(Color.black)
                .accessibilityIdentifier("probe")
                .allowsHitTesting(false)
        }
    }
}
