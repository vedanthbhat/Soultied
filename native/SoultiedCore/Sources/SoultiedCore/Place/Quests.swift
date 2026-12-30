import Foundation

/// The new escape rooms, as the place keeps them (one document each: meta/quest-train, meta/quest-hotel), so whatever
/// either of you does is there for the other, now or on Thursday.
extension PlaceModel {
    func listenQuests() -> [Listener] {
        QuestId.allCases.map { id in
            db.listen(meta("quest-\(id.rawValue)")) { [weak self] d in
                guard let self else { return }
                self.loaded.insert("quest-\(id.rawValue)")
                guard let theirs = QuestState(d) else { return }
                self.quests[id] = self.quests[id].map { $0.merged(with: theirs) } ?? theirs
            }
        }
    }

    /// start one (again)
    public func beginQuest(_ id: QuestId) {
        let st = QuestState(run: Values.newKey("q-"), startedAt: Values.nowMs())
        quests[id] = st
        let db = self.db, p = meta("quest-\(id.rawValue)")
        Task { do { try await db.set(p, st.doc, merge: false) } catch { self.failed("your room", error) } }
    }

    /// what's just been done in one
    public func saveQuest(_ id: QuestId, _ st: QuestState) {
        let was = quests[id] ?? QuestState(run: "", startedAt: 0)
        quests[id] = st
        save(meta("quest-\(id.rawValue)"), st.news(since: was), "your room")
    }

    public func canQuest(_ id: QuestId) -> Bool { plusOpen || PlusRules.freeQuests.contains(id) }
}
