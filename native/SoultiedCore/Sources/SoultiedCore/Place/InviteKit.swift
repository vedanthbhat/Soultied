import Foundation

/*
 * Saving your person a seat: the invite link, the three ways to say it, and what's happened to it so far.
 *
 * The link goes to soultied.app/seat/, a page with its own preview for WhatsApp and Messages ("I saved you a seat.
 * Come sit with me.", over the couch with one seat empty) that takes them on to the invite. When you send it, the
 * app notes it in spaces/{sid}/meta/seat (sharedAtMs the first time, lastSharedAtMs, via); soultied.app notes the
 * first time the link is opened (invites/{code}.openedAtMs). Soultied's server reads both, nudges you (at most three
 * times) while the seat's empty, and keeps the totals (functions/seat.js).
 */

public enum InviteKit {
    /// the link to send
    public static func link(_ code: String) -> String { "https://soultied.app/seat/?c=\(code)" }

    /// the three ways to ask
    public enum Tone: String, CaseIterable, Identifiable, Sendable {
        case sweet, plan, playful
        public var id: String { rawValue }
        public var label: String {
            switch self {
            case .sweet: "Sweet"
            case .plan: "Movie night"
            case .playful: "Playful"
            }
        }
    }

    /// the message, with the link at the end (`name`: what you call your person; empty for no name). Written the way
    /// you'd text it yourself: they don't know what Soultied is yet, so it says what it is to the two of you, not
    /// what it does
    public static func message(_ tone: Tone, name: String, link: String) -> String {
        let said = name.trimmingCharacters(in: .whitespacesAndNewlines)
        // (no name given: don't call them "my person" to their face)
        let n = ["my person", "your person"].contains(said.lowercased()) ? "" : said
        let hey = n.isEmpty ? "" : "\(n) "
        switch tone {
        case .sweet:
            return "\(hey)🥺 i made us a tiny little home online, and there’s a seat on the couch with your name on it. come sit with me? \(link)"
        case .plan:
            return "movie night? 🍿 found this cute app where we can watch the same thing at the same time, even when we’re not together. get in here: \(link)"
        case .playful:
            return "\(n.isEmpty ? "ok" : "ok \(n)") don’t laugh but i made little pixel versions of us 🙈 yours is missing though. come make yourself before i pick your outfit: \(link)"
        }
    }

    /// WhatsApp with the message ready to send (it asks who to)
    public static func whatsApp(_ text: String) -> URL? {
        var c = URLComponents(string: "https://wa.me/")
        c?.queryItems = [URLQueryItem(name: "text", value: text)]
        return c?.url
    }

    /// how an invite went out, as the server counts them
    public enum Via: String, Sendable { case whatsapp, share, copy }
}

/// your invite so far
public struct InviteStatus: Equatable, Sendable {
    /// when you first sent it, and how you last did
    public var sharedAtMs: Double?
    public var via: String?
    /// the first time someone opened the link
    public var openedAtMs: Double?
    /// nudges the server has sent you about it
    public var nudges: Int

    public init(sharedAtMs: Double? = nil, via: String? = nil, openedAtMs: Double? = nil, nudges: Int = 0) {
        self.sharedAtMs = sharedAtMs
        self.via = via
        self.openedAtMs = openedAtMs
        self.nudges = nudges
    }

    public init(seat: Doc?, invite: Doc?) {
        sharedAtMs = seat?.num("sharedAtMs")
        via = seat?.str("via")
        openedAtMs = invite?.num("openedAtMs")
        nudges = Int(seat?.num("nudges") ?? 0)
    }

    /// a line for the invite card: "Sent on WhatsApp · Rohan opened it 2 hours ago"
    public func line(name: String, now: Date) -> String? {
        let n = name.isEmpty ? "They" : name
        if let o = openedAtMs { return "\(n) opened it \(Self.ago(o, now: now)). Nearly there." }
        guard let s = sharedAtMs else { return nil }
        let how = via == "whatsapp" ? "on WhatsApp " : via == "copy" ? "(copied) " : ""
        return "Sent \(how)\(Self.ago(s, now: now)). Not opened yet."
    }

    static func ago(_ ms: Double, now: Date) -> String {
        let m = max(0, Int((now.timeIntervalSince1970 * 1000 - ms) / 60000))
        if m < 2 { return "just now" }
        if m < 60 { return "\(m) minutes ago" }
        let h = m / 60
        if h < 24 { return h == 1 ? "an hour ago" : "\(h) hours ago" }
        let d = h / 24
        return d == 1 ? "yesterday" : "\(d) days ago"
    }
}

public extension PlaceModel {
    /// reads how your invite is going (the card calls it when it shows)
    func loadSeat() {
        guard let code = space?.inviteCode, !code.isEmpty, !partnerHere else { return }
        let db = self.db, sid = self.sid
        Task { @MainActor in
            let seat = try? await db.get("spaces/\(sid)/meta/seat")
            let invite = try? await db.get("invites/\(code)")
            self.inviteStatus = InviteStatus(seat: seat, invite: invite)
        }
    }

    /// you sent the invite (on WhatsApp, from the share sheet, or copied it)
    func seatShared(_ via: InviteKit.Via) {
        guard !isDemo, !partnerHere else { return }
        let ms = (Values.nowMs()).rounded()
        var patch: Doc = ["lastSharedAtMs": ms, "via": via.rawValue]
        var s = inviteStatus ?? InviteStatus()
        if s.sharedAtMs == nil {
            patch["sharedAtMs"] = ms
            s.sharedAtMs = ms
        }
        s.via = via.rawValue
        inviteStatus = s
        let db = self.db, sid = self.sid, p = patch
        Task {
            do { try await db.set("spaces/\(sid)/meta/seat", p, merge: true) } catch { self.failed("seat", error) }
        }
    }
}
