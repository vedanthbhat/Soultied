import Foundation

/*
 * The two of you, texting (src/together/chat.ts). Messages are kept a day to a document
 * (spaces/{id}/meta/chat-2026-12-23, by UTC day): { m: { [message id]: { by, text, at } } } (one you took back has
 * gone: true and no text), so opening Soultied reads a few documents, not one for every message. Beside them,
 * meta/chat keeps what the widgets and the unread mark need:
 *   { last: { [uid]: { id, text, at } }, seen: { [uid]: at of the newest message they've seen } }
 */

public struct ChatMessage: Equatable, Identifiable, Sendable {
    public var id: String
    public var by: String
    public var text: String
    public var at: Double
    public init(id: String, by: String, text: String, at: Double) {
        self.id = id
        self.by = by
        self.text = text
        self.at = at
    }
}

public enum Chat {
    public static let prefix = "chat-"
    public static let max = 500
    /// how many days are loaded to begin with, and how many more each time you ask for earlier ones
    public static let days = 7
    public static let more = 30

    /// the document a message from this moment goes in
    public static func docName(_ at: Double) -> String { prefix + Values.iso(Date(timeIntervalSince1970: at / 1000)).prefix(10) }

    /// what you typed, ready to send: no spaces round it, no more than two line breaks in a row, not too long
    public static func clean(_ s: String) -> String {
        var t = s.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        while t.contains("\n\n\n") { t = t.replacingOccurrences(of: "\n\n\n", with: "\n\n") }
        return String(t.prefix(max))
    }

    /// a day's document, as messages (what was taken back left out)
    public static func day(_ raw: Doc) -> [ChatMessage] {
        raw.map("m").compactMap { id, v in
            guard let d = v as? Doc, let by = d.str("by"), !by.isEmpty, let text = d.str("text"), !text.isEmpty, !d.bool("gone") else { return nil }
            return ChatMessage(id: id, by: by, text: String(text.prefix(max * 2)), at: d.num("at") ?? 0)
        }
    }

    /// every message, oldest first
    public static func sorted(_ all: [ChatMessage]) -> [ChatMessage] { all.sorted { $0.at != $1.at ? $0.at < $1.at : $0.id < $1.id } }
}

public struct ChatDoc: Equatable, Sendable {
    public struct Last: Equatable, Sendable {
        public var id: String
        public var text: String
        public var at: Double
    }
    /// the last thing each of you said
    public var last: [String: Last] = [:]
    /// the newest message each of you has seen (its time)
    public var seen: [String: Double] = [:]

    public init(_ raw: Doc? = nil) {
        for (uid, v) in (raw ?? [:]).map("last") {
            if let d = v as? Doc, let id = d.str("id"), let text = d.str("text") { last[uid] = Last(id: id, text: text, at: d.num("at") ?? 0) }
        }
        for (uid, v) in (raw ?? [:]).map("seen") { if let n = Values.num(v), n.isFinite, n > 0 { seen[uid] = n } }
    }
}
