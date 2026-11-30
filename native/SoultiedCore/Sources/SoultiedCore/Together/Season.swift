import Foundation

/*
 * Christmas (src/season.ts): from 1 December to 6 January (each person's own calendar), the room gets a tree where
 * the plant was, fairy lights and two stockings on the mantel, a wreath on the dark door and snow outside. On the
 * website the Cozy look's terracotta and sage turn Christmas red and pine; on the iPhone the Christmas look comes on
 * (Looks.swift). Anyone can turn it off, just for their own phone.
 */

public enum Season {
    /// whether it's Christmas on a day (YYYY-MM-DD)
    public static func christmas(_ today: String) -> Bool {
        let u = Array(today.utf8)
        guard u.count >= 10 else { return false }
        func num(_ a: Int, _ b: Int) -> Int { Int(String(decoding: u[a..<b], as: UTF8.self)) ?? 0 }
        let m = num(5, 7), d = num(8, 10)
        return m == 12 || (m == 1 && d >= 1 && d <= 6)
    }

    /// the first day of the Christmas a day falls in (1 December), or nil when it isn't Christmas
    public static func christmasStart(_ today: String) -> String? {
        guard christmas(today) else { return nil }
        let u = Array(today.utf8)
        let y = Int(String(decoding: u[0..<4], as: UTF8.self)) ?? 0
        let m = Int(String(decoding: u[5..<7], as: UTF8.self)) ?? 0
        return String(format: "%04d-12-01", m == 12 ? y : y - 1)
    }
}
