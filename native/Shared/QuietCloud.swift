import Foundation
import SoultiedCore

/*
 * Firestore and Soultied's server, asked directly over the web: for the widgets, which don't carry Firebase, and for
 * the app when it's only been woken up in the background (a reply typed on a notification, a voice note recorded from
 * the widget). Signed in with what the app leaves in WidgetShare.
 */
enum QuietCloud {
    struct Bad: Error {}

    static var cacheDir: URL {
        let d = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("soultied-widget", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }

    static func root(_ c: WidgetShare.Config) -> String {
        "https://firestore.googleapis.com/v1/projects/\(c.project)/databases/(default)/documents/spaces/\(c.sid)"
    }

    static func name(_ c: WidgetShare.Config, _ id: String) -> String {
        "projects/\(c.project)/databases/(default)/documents/spaces/\(c.sid)/meta/\(id)"
    }

    /// a short-lived sign-in (kept until it's nearly out of date)
    private struct Token: Codable { var id: String; var until: Double; var uid: String }

    static func token(_ c: WidgetShare.Config) async throws -> String {
        let file = cacheDir.appendingPathComponent("token.json")
        if let d = try? Data(contentsOf: file), let t = try? JSONDecoder().decode(Token.self, from: d), t.uid == c.me, t.until > Date().timeIntervalSince1970 + 120 {
            return t.id
        }
        guard !c.refresh.isEmpty, let url = URL(string: "https://securetoken.googleapis.com/v1/token?key=\(c.apiKey)") else { throw Bad() }
        var r = URLRequest(url: url)
        r.httpMethod = "POST"
        r.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        r.setValue(c.bundle, forHTTPHeaderField: "X-Ios-Bundle-Identifier")
        var form = URLComponents()
        form.queryItems = [URLQueryItem(name: "grant_type", value: "refresh_token"), URLQueryItem(name: "refresh_token", value: c.refresh)]
        r.httpBody = form.percentEncodedQuery?.data(using: .utf8)
        let (d, resp) = try await URLSession.shared.data(for: r)
        guard (resp as? HTTPURLResponse)?.statusCode == 200, let j = try JSONSerialization.jsonObject(with: d) as? [String: Any],
              let id = j["id_token"] as? String else { throw Bad() }
        let life = Double(j["expires_in"] as? String ?? "") ?? 3600
        if let t = try? JSONEncoder().encode(Token(id: id, until: Date().timeIntervalSince1970 + life, uid: c.me)) { try? t.write(to: file) }
        // (Firebase may hand back a new refresh token)
        if let fresh = j["refresh_token"] as? String, !fresh.isEmpty, fresh != c.refresh {
            var s = WidgetShare.load()
            s.config?.refresh = fresh
            WidgetShare.store(s)
        }
        return id
    }

    static func request(_ url: String, _ token: String) throws -> URLRequest {
        guard let u = URL(string: url) else { throw Bad() }
        var r = URLRequest(url: u)
        r.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        r.timeoutInterval = 15
        return r
    }

    /// one document's fields, as plain values (nil if it isn't there)
    static func get(_ url: String, _ token: String) async throws -> [String: Any]? {
        let (d, resp) = try await URLSession.shared.data(for: try request(url, token))
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        if code == 404 { return nil }
        guard code == 200, let j = try JSONSerialization.jsonObject(with: d) as? [String: Any] else { throw Bad() }
        return fields(j["fields"])
    }

    /// documents from a query: (id, fields)
    static func query(_ c: WidgetShare.Config, _ token: String, _ q: [String: Any]) async throws -> [(String, [String: Any])] {
        var r = try request(root(c) + ":runQuery", token)
        r.httpMethod = "POST"
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.httpBody = try JSONSerialization.data(withJSONObject: ["structuredQuery": q])
        let (d, resp) = try await URLSession.shared.data(for: r)
        guard (resp as? HTTPURLResponse)?.statusCode == 200, let rows = try JSONSerialization.jsonObject(with: d) as? [[String: Any]] else { throw Bad() }
        return rows.compactMap { row in
            guard let doc = row["document"] as? [String: Any], let n = doc["name"] as? String else { return nil }
            return (String(n.split(separator: "/").last ?? ""), fields(doc["fields"]))
        }
    }

    static func fields(_ f: Any?) -> [String: Any] {
        var out: [String: Any] = [:]
        for (k, v) in (f as? [String: Any]) ?? [:] { if let x = plain(v) { out[k] = x } }
        return out
    }

    static func plain(_ v: Any) -> Any? {
        guard let v = v as? [String: Any] else { return nil }
        if let s = v["stringValue"] as? String { return s }
        if let s = v["integerValue"] as? String { return Double(s) }
        if let n = v["doubleValue"] as? NSNumber { return n.doubleValue }
        if let b = v["booleanValue"] as? Bool { return b }
        if let m = v["mapValue"] as? [String: Any] { return fields(m["fields"]) }
        if let a = v["arrayValue"] as? [String: Any] { return ((a["values"] as? [Any]) ?? []).compactMap(plain) }
        return nil
    }

    static func mask(_ paths: [String]) -> String { paths.map { "mask.fieldPaths=\($0)" }.joined(separator: "&") }

    /* ---------- writing ---------- */

    /// a plain value, as Firestore's REST API wants it
    static func value(_ v: Any) -> [String: Any] {
        switch v {
        case let s as String: return ["stringValue": s]
        case let b as Bool: return ["booleanValue": b]
        case let n as Int: return ["integerValue": String(n)]
        case let n as Double: return ["doubleValue": n]
        case let d as [String: Any]: return ["mapValue": ["fields": d.mapValues { value($0) }] as [String: Any]]
        default: return ["nullValue": NSNull()]
        }
    }

    /// one document to write: only the fields at `paths` change (nil: the whole document)
    struct Write {
        var doc: String
        var data: [String: Any]
        var paths: [[String]]?
    }

    static func commit(_ c: WidgetShare.Config, _ token: String, _ writes: [Write]) async throws {
        var r = try request("https://firestore.googleapis.com/v1/projects/\(c.project)/databases/(default)/documents:commit", token)
        r.httpMethod = "POST"
        r.timeoutInterval = 25
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let list: [[String: Any]] = writes.map { w in
            let update: [String: Any] = ["name": name(c, w.doc), "fields": w.data.mapValues { value($0) }]
            var one: [String: Any] = ["update": update]
            if let p = w.paths {
                // (ids have dashes in them, so each part goes in backticks)
                one["updateMask"] = ["fieldPaths": p.map { $0.map { "`\($0)`" }.joined(separator: ".") }]
            }
            return one
        }
        r.httpBody = try JSONSerialization.data(withJSONObject: ["writes": list])
        let (_, resp) = try await URLSession.shared.data(for: r)
        guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw Bad() }
    }

    /// tell your person's phone (functions/index.js pushNote); it's fine if this doesn't get there
    static func nudge(_ c: WidgetShare.Config, _ token: String, _ kind: String, _ args: [String: Any]) async {
        guard let u = URL(string: "https://asia-south1-\(c.project).cloudfunctions.net/pushNote"),
              let body = try? JSONSerialization.data(withJSONObject: ["sid": c.sid, "kind": kind, "args": args] as [String: Any]) else { return }
        var r = URLRequest(url: u)
        r.httpMethod = "POST"
        r.timeoutInterval = 15
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        r.httpBody = body
        _ = try? await URLSession.shared.data(for: r)
    }

    /* ---------- what you can send without opening Soultied ---------- */

    /// text your person (what PlaceModel.say does); says whether it went
    static func say(_ text: String) async -> Bool {
        let t = Chat.clean(text), s = WidgetShare.load()
        guard let c = s.config, !t.isEmpty else { return false }
        do {
            let token = try await Self.token(c)
            // (never before what they last said, if one of your clocks is a little off)
            let theirs = s.us?.saidAt ?? 0
            let at = max(Values.nowMs(), theirs + 1), id = Values.newKey("m-")
            let last: [String: Any] = ["id": id, "text": t, "at": at]
            var chat: [String: Any] = ["last": [c.me: last] as [String: Any]]
            var paths = [["last", c.me]]
            // (you've answered it, so you've seen it)
            if theirs > 0 {
                chat["seen"] = [c.me: theirs] as [String: Any]
                paths.append(["seen", c.me])
            }
            let message: [String: Any] = ["by": c.me, "text": t, "at": at]
            try await commit(c, token, [
                Write(doc: Chat.docName(at), data: ["m": [id: message] as [String: Any]], paths: [["m", id]]),
                Write(doc: "chat", data: chat, paths: paths),
            ])
            await nudge(c, token, "chat", ["text": String(t.prefix(140))])
            return true
        } catch {
            return false
        }
    }

    /// leave your person a voice note (what PlaceModel.sendVoice does); says whether it went
    static func sendVoice(_ audio: Data, secs: Double, peaks: String) async -> Bool {
        let b64 = audio.base64EncodedString()
        guard let c = WidgetShare.load().config, !audio.isEmpty, b64.utf8.count <= VOICE_MAX_CHARS else { return false }
        do {
            let token = try await Self.token(c)
            let pinned: [String: Any] = ["at": Values.nowMs(), "kind": "voice"]
            try await commit(c, token, [
                Write(doc: Values.newKey("voice-"), data: VoiceNote.doc(by: c.me, secs: secs, audio: b64, peaks: peaks), paths: nil),
                Write(doc: "board", data: ["last": [c.me: pinned] as [String: Any]], paths: [["last", c.me]]),
            ])
            await nudge(c, token, "voice", ["secs": secs])
            return true
        } catch {
            return false
        }
    }

    /// one of their voice notes, ready to play
    static func voice(_ id: String) async -> Data? {
        guard let c = WidgetShare.load().config, let t = try? await token(c),
              let d = try? await get(root(c) + "/meta/\(id)?" + mask(["audio", "gone"]), t), d["gone"] as? Bool != true,
              let b64 = d["audio"] as? String else { return nil }
        return Data(base64Encoded: b64)
    }

    /// you've heard it
    static func heard(_ id: String) async {
        guard let c = WidgetShare.load().config, let t = try? await token(c) else { return }
        try? await commit(c, t, [Write(doc: id, data: ["heard": [c.me: Values.nowMs()] as [String: Any]], paths: [["heard", c.me]])])
    }
}
