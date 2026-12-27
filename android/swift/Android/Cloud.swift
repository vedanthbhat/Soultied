import Foundation
import UIKit
import SoultiedCore

/*
 * Firestore and signing in, on Android: Firebase's Android libraries do the work (android/app/…/Cloud.kt), and what goes
 * back and forth is JSON. What JSON can't say is wrapped: {"$t": [seconds, nanoseconds]} a time, {"$now": 1} the server's
 * own time, {"$delete": 1}, {"$union": […]}.
 */

/// a time, as Firestore keeps it
struct Timestamp: Comparable {
    var seconds: Int64, nanoseconds: Int32
    init(seconds: Int64, nanoseconds: Int32) { self.seconds = seconds; self.nanoseconds = nanoseconds }
    init(date: Date) { let t = date.timeIntervalSince1970, s = t.rounded(.down); seconds = Int64(s); nanoseconds = Int32((t - s) * 1e9) }
    func dateValue() -> Date { Date(timeIntervalSince1970: Double(seconds) + Double(nanoseconds) / 1e9) }
    static func < (a: Timestamp, b: Timestamp) -> Bool { (a.seconds, a.nanoseconds) < (b.seconds, b.nanoseconds) }
}

enum Wire {
    static func out(_ v: Any) -> Any {
        switch v {
        case let s as Sentinel:
            switch s {
            case .arrayUnion(let items): return ["$union": items.map(out)]
            case .delete: return ["$delete": 1]
            }
        case let t as Timestamp: return ["$t": [t.seconds, Int64(t.nanoseconds)]]
        case let d as Date: return out(Timestamp(date: d))
        case let d as Doc: return d.mapValues(out)
        case let a as [Any]: return a.map(out)
        case let x as Double where !x.isFinite: return NSNull()
        default: return v
        }
    }
    static func into(_ v: Any) -> Any {
        if let d = v as? Doc {
            if d.count == 1, let t = d["$t"] as? [NSNumber], t.count == 2 { return Timestamp(seconds: t[0].int64Value, nanoseconds: t[1].int32Value) }
            return d.mapValues(into)
        }
        if let a = v as? [Any] { return a.map(into) }
        return v
    }
    static func doc(_ v: Any?) -> Doc? { (v as? Doc).map { $0.mapValues(into) } }
    static func query(_ q: QuerySpec) -> [String: Any] {
        var o: [String: Any] = ["in": q.collection, "where": q.filters.map { f in
            let op = switch f.op { case .equal: "=="; case .greaterOrEqual: ">="; case .less: "<"; case .arrayContains: "has" }
            return ["field": f.field == Filter.documentId ? "" : f.field, "op": op, "value": out(f.value)] as [String: Any]
        }]
        if let b = q.orderBy { o["by"] = b; o["down"] = q.descending }
        if let n = q.limit { o["limit"] = n }
        return o
    }
    static func error(_ d: [String: Any]) -> NSError? { (d["error"] as? String).map { NSError(domain: "soultied", code: d["code"] as? Int ?? 1, userInfo: [NSLocalizedDescriptionKey: $0]) } }
}

/// (Remote is the main thread's)
func phone(_ what: String, _ with: [String: Any]) async throws -> [String: Any] {
    nonisolated(unsafe) let with = with
    let d = await MainActor.run { Task { @MainActor in nonisolated(unsafe) let r = await Remote.ask(what, with); return Boxed(r) } }.value.v
    if let e = Wire.error(d) { throw e }
    return d
}
struct Boxed: @unchecked Sendable { let v: [String: Any]; init(_ v: [String: Any]) { self.v = v } }

/// things Firestore goes on telling us about
@MainActor enum Ears {
    static var fns: [Int: ([String: Any]) -> Void] = [:], next = 1
    static func add(_ what: String, _ with: [String: Any], _ f: @escaping ([String: Any]) -> Void) -> Int {
        if next == 1 { Remote.hear("cloud") { d in if let i = d["ear"] as? Int { fns[i]?(d) } } }
        let i = next; next += 1; fns[i] = f
        var w = with; w["ear"] = i; Remote.call(what, w)
        return i
    }
    static func drop(_ i: Int) { fns[i] = nil; Remote.call("cloud.hush", ["ear": i]) }
}
func onMainNow<T>(_ f: @MainActor () -> T) -> T { nonisolated(unsafe) var out: T?; if Thread.isMainThread { MainActor.assumeIsolated { out = f() } } else { nonisolated(unsafe) let f = f; DispatchQueue.main.sync { MainActor.assumeIsolated { out = f() } } }; return out! }

final class FirestoreBackend: Backend {
    final class Handle: Listener {
        private var ear: Int?
        init(_ i: Int) { ear = i }
        func stop() { if let e = ear { ear = nil; onMainNow { Ears.drop(e) } } }
    }

    func listen(_ path: String, _ fn: @escaping (Doc?) -> Void) -> Listener {
        nonisolated(unsafe) let fn = fn
        return Handle(onMainNow { Ears.add("cloud.doc", ["path": path]) { d in
            if let e = Wire.error(d) { print("[soultied] \(path): \(e.localizedDescription)"); return }
            fn(Wire.doc(d["doc"]))
        } })
    }

    func listen(_ q: QuerySpec, _ fn: @escaping ([Row]) -> Void) -> Listener {
        nonisolated(unsafe) let fn = fn; nonisolated(unsafe) let w = Wire.query(q); let name = q.collection
        return Handle(onMainNow { Ears.add("cloud.rows", w) { d in
            if let e = Wire.error(d) { print("[soultied] \(name): \(e.localizedDescription)"); return }
            fn(Self.rows(d))
        } })
    }
    private static func rows(_ d: [String: Any]) -> [Row] { (d["rows"] as? [Doc] ?? []).map { Row(id: $0["id"] as? String ?? "", data: Wire.doc($0["doc"]) ?? [:]) } }

    func get(_ path: String) async throws -> Doc? { Wire.doc(try await phone("cloud.get", ["path": path])["doc"]) }
    func query(_ q: QuerySpec) async throws -> [Row] { Self.rows(try await phone("cloud.query", Wire.query(q))) }
    func set(_ path: String, _ data: Doc, merge: Bool) async throws { _ = try await phone("cloud.set", ["path": path, "doc": Wire.out(data), "merge": merge]) }
    func update(_ path: String, _ data: Doc) async throws { _ = try await phone("cloud.update", ["path": path, "doc": Wire.out(data)]) }
    func commit(_ writes: [Write]) async throws { _ = try await phone("cloud.commit", ["writes": writes.map { ["path": $0.path, "doc": Wire.out($0.data), "merge": $0.merge] as [String: Any] }]) }
    func delete(_ path: String) async throws { _ = try await phone("cloud.delete", ["path": path]) }

    func millis(_ v: Any?) -> Double? {
        if let t = v as? Timestamp { return Double(t.seconds) * 1000 + Double(t.nanoseconds) / 1e6 }
        if let d = v as? Date { return d.timeIntervalSince1970 * 1000 }
        return Values.num(v)
    }
    func timestamp(ms: Double) -> Any { Timestamp(date: Date(timeIntervalSince1970: ms / 1000)) }
    func live(_ collection: String) -> LiveChannel { FirestoreChannel(collection) }
}

/// Short messages between the two of you (native/Soultied/Cloud.swift has the same, and why it works this way)
final class FirestoreChannel: LiveChannel {
    private static let keep: TimeInterval = 24 * 60 * 60
    private let col: String
    private var fn: ((Doc) -> Void)?
    private var ear: Int?
    private var outbox: [Doc]? = []
    private var closed = false
    var isLocal: Bool { false }

    init(_ c: String) {
        col = c
        onMainNow { Remote.call("cloud.query", ["in": c, "where": [[String: Any]](), "by": "ts", "down": true, "limit": 1]) { [weak self] d in
            guard let self, !self.closed else { return }
            if d["error"] == nil {
                let newest = (d["rows"] as? [Doc])?.first.flatMap { Wire.doc($0["doc"]) }?["ts"] as? Timestamp
                self.listen(since: newest ?? Timestamp(seconds: 0, nanoseconds: 0), skip: nil)
            } else {
                let opened = Date()
                self.listen(since: Timestamp(date: opened.addingTimeInterval(-60))) { ts in ts.map { $0.dateValue() < opened.addingTimeInterval(-1.5) } ?? true }
            }
        } }
    }

    @MainActor private func listen(since: Timestamp, skip: ((Timestamp?) -> Bool)?) {
        guard !closed else { return }
        var first = true
        ear = Ears.add("cloud.added", ["in": col, "where": [["field": "ts", "op": ">", "value": Wire.out(since)] as [String: Any]]]) { [weak self] d in
            guard let self, !self.closed, d["error"] == nil else { return }
            let history = first
            first = false
            for r in d["rows"] as? [Doc] ?? [] {
                guard var x = Wire.doc(r["doc"]) else { continue }
                if history, let skip, skip(x["ts"] as? Timestamp) { continue }
                x["ts"] = nil
                x["expireAt"] = nil
                x["at"] = Date().timeIntervalSince1970 * 1000 - 150
                self.fn?(x)
            }
        }
        let waiting = outbox ?? []
        outbox = nil
        waiting.forEach(write)
    }

    private func write(_ e: Doc) {
        var d = e.mapValues(Wire.out)
        d["ts"] = ["$now": 1]
        d["expireAt"] = Wire.out(Timestamp(date: Date().addingTimeInterval(Self.keep)))
        let c = col
        nonisolated(unsafe) let doc = d
        onMainNow { Remote.call("cloud.add", ["in": c, "doc": doc]) }
    }
    func send(_ e: Doc) { guard !closed else { return }; if outbox != nil { outbox?.append(e) } else { write(e) } }
    func subscribe(_ fn: @escaping (Doc) -> Void) { self.fn = fn }
    func close() {
        closed = true
        if let e = ear { ear = nil; onMainNow { Ears.drop(e) } }
        if let waiting = outbox { waiting.forEach(write) }
        outbox = nil
        fn = nil
    }
}

/* ---------- signing in ---------- */

final class FirebaseAuthService: AuthService {
    final class Handle: Listener { private var ear: Int?; init(_ i: Int) { ear = i }; func stop() { if let e = ear { ear = nil; onMainNow { Ears.drop(e) } } } }
    func observe(_ fn: @escaping (AuthUser?) -> Void) -> Listener {
        nonisolated(unsafe) let fn = fn
        return Handle(onMainNow { Ears.add("auth.watch", [:]) { d in
            let u = (d["uid"] as? String).map { AuthUser(uid: $0, name: d["name"] as? String, email: d["email"] as? String) }
            Auth.auth().currentUser = u.map { Auth.User(uid: $0.uid) }
            fn(u)
        } })
    }
    func signIn(_ way: SignInWay) async throws { _ = try await phone("auth.in", ["with": way == .apple ? "apple" : "google"]) }
    func signOut() throws { onMainNow { Remote.call("auth.out", [:]) } }
    func deleteAccount() async throws { _ = try await phone("auth.delete", [:]) }
    // (the Continue with Apple button)
    func prepareApple(_ r: ASAuthorizationAppleIDRequest) {}
    func finishApple(_ r: Result<ASAuthorization, Error>) async throws { try await signIn(.apple) }
}
/// who's signed in, for the few places that ask Firebase itself
final class Auth: @unchecked Sendable {
    private static let one = Auth()
    static func auth() -> Auth { one }
    struct User: Sendable { let uid: String; func getIDToken() async throws -> String { try await phone("auth.token", [:])["token"] as? String ?? "" } }
    fileprivate(set) var currentUser: User?
}
