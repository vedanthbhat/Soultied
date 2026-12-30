import Foundation
import Observation

/*
 * A couple's place, live: everything the screens show, and everything they can do. Reads and writes
 * the same documents the website does (through a Backend: Firestore in the app, memory in the demo
 * room and the tests), so a phone and a laptop share one place.
 */

@Observable
public final class PlaceModel {
    public let sid: String
    public let me: String
    public let isDemo: Bool
    @ObservationIgnored public let db: Backend
    @ObservationIgnored private var listeners: [Listener] = []
    @ObservationIgnored private var earnSent: Set<String> = []
    @ObservationIgnored private var opening: Set<String> = []
    @ObservationIgnored private var playedTouch: String?
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var demoPartner: DemoPartner?

    public internal(set) var space: SpaceDoc?
    public internal(set) var members: [String: MemberDoc] = [:]
    public internal(set) var letters = LettersState()
    public internal(set) var couch = CouchState()
    public internal(set) var decorDoc = DecorDoc()
    public internal(set) var moods = MoodsDoc()
    /// the next time you'll be together
    public internal(set) var ourSong: AppleRoomSong?
    public internal(set) var visit = VisitDoc()
    /// today's photo (a new one each day)
    public internal(set) var snapDoc = SnapDoc()
    /// what each of you said about the two of you, when you moved in (meta/about: by uid, question to answer)
    public internal(set) var aboutDoc: [String: [String: String]] = [:]
    /// how far apart: each of you's time zone, and roughly where (meta/where, once you share it)
    public internal(set) var whereDoc = WhereDoc()
    /// our list: the things you want to do together (meta/bucket)
    public internal(set) var bucket = BucketDoc()
    /// the couples board: who's said yes, and your name on it (meta/ranks)
    public internal(set) var ranksDoc = RanksDoc()
    /// your best games together, for the board (meta/bests)
    public internal(set) var bests = BestsDoc()
    /// how far you've got in the new escape rooms (Quests.swift)
    public internal(set) var quests: [QuestId: QuestState] = [:]
    /// the pet you both raise: who looked after it when (meta/pet)
    public internal(set) var petDoc = PetDoc()
    /// what you've watched together and where you left off, on YouTube, Netflix and Prime Video (meta/stream)
    public internal(set) var streamDoc: Doc = [:]
    /// notifications: each of your phones, and what each of you wants to hear about (meta/push, functions/push.js)
    public internal(set) var pushDoc: Doc = [:]
    /// your invite so far, while the other seat's empty: when you first sent it and how, and when it was first
    /// opened (InviteKit.swift; nil until the invite card loads it)
    public internal(set) var inviteStatus: InviteStatus?
    /// tells your person's phone (the app sends it to Soultied's server, which decides whether and what it says):
    /// a kind (letter, ask, answer, touch, turn, live, watch, wall, voice, snap, pet) and a little about it
    @ObservationIgnored public var nudger: ((_ kind: String, _ args: Doc) -> Void)?
    @ObservationIgnored private var rankKey: String?
    @ObservationIgnored private var bestsSent: String?
    @ObservationIgnored private var escapesSynced = false
    public internal(set) var touch = TouchDoc()
    public internal(set) var board = BoardDoc()
    /// the notes and doodles up on the wall, newest first
    public internal(set) var notes: [Note] = []
    public internal(set) var photos: [Photo] = []
    /// what the two of you have said to each other lately, oldest first (Chat.swift)
    public internal(set) var chat: [ChatMessage] = []
    public internal(set) var chatDoc = ChatDoc()
    /// how many days of it are loaded, and whether asking for earlier ones found any
    public private(set) var chatDays = Chat.days
    public private(set) var chatMore = true
    @ObservationIgnored private var chatListener: Listener?
    /// voice notes on the wall (newest first)
    public internal(set) var voices: [VoiceNote] = []
    public internal(set) var memoryItems: [String: Memory] = [:]
    public internal(set) var activities: [Activity] = []
    public internal(set) var askItems: [String: Ask] = [:]
    /// every game's current match
    public internal(set) var games: [GameKind: Match] = [:]
    /// the record player (nil until anyone's put a record on, ever)
    public internal(set) var turntable: TurntableState?
    /// which game your person has open, since when, and when we last heard (GameCall.swift)
    public internal(set) var theirSeat: GameSeat?
    /// the game open on this phone
    public internal(set) var myGame: GameKind?
    /// Soultied Plus's counters: the Netflix / Prime Video nights you've had
    public internal(set) var plusDoc = PlusDoc()
    /// which documents have arrived at least once
    public internal(set) var loaded: Set<String> = []

    /// today, on this phone's calendar (moves on at midnight)
    public internal(set) var today = Day.today()
    /// ticks every half minute, for who's around and moods that run out
    public internal(set) var now = Date()
    /// something went wrong saving (shown briefly)
    public var problem: String?
    /// "+20 stitches: you showed up, and you're both here today."
    public var stitchNote: String?
    /// a touch the couch should play now (one you sent, or one that just came in)
    public var playing: Touch?

    public init(db: Backend, sid: String, me: String, demo: Bool = false) {
        self.db = db
        self.sid = sid
        self.me = me
        isDemo = demo
    }

    deinit { stop() }

    /* ---------- listening ---------- */

    private func path(_ rest: String) -> String { "spaces/\(sid)/\(rest)" }
    func meta(_ name: String) -> String { path("meta/\(name)") }

    public func start() {
        stop()
        let since = Day.add(today, -60)
        listeners = listenQuests() + [
            db.listen("spaces/\(sid)") { [weak self] d in
                guard let self else { return }
                self.space = SpaceDoc(d, millis: self.db.millis)
                self.loaded.insert("space")
                self.afterChange()
            },
            db.listen(QuerySpec(path("members"))) { [weak self] rows in
                guard let self else { return }
                var m: [String: MemberDoc] = [:]
                for r in rows { m[r.id] = MemberDoc(r.data, fallback: r.id == self.space?.creatorId ? Wardrobe.defaultA : Wardrobe.defaultB) }
                self.members = m
                self.loaded.insert("members")
                self.afterChange()
            },
            db.listen(QuerySpec(path("letters"), filters: [Filter("dateKey", .greaterOrEqual, since)])) { [weak self] rows in
                guard let self else { return }
                var l = self.letters
                l.applyRows(rows)
                self.letters = l
                self.loaded.insert("letters")
                self.openWhatBothSealed()
                self.afterChange()
            },
            db.listen(meta("letters")) { [weak self] d in
                guard let self else { return }
                var l = self.letters
                l.applyMeta(d ?? [:])
                self.letters = l
                self.loaded.insert("lettersMeta")
            },
            db.listen(meta("couch")) { [weak self] d in
                guard let self else { return }
                self.couch = CouchState(d)
                self.loaded.insert("couch")
                self.afterChange()
            },
            db.listen(meta("decor")) { [weak self] d in
                guard let self else { return }
                self.decorDoc = DecorDoc(d)
                self.loaded.insert("decor")
                self.afterChange()
            },
            db.listen(meta("moods")) { [weak self] d in
                self?.moods = MoodsDoc(d)
                self?.loaded.insert("moods")
            },
            db.listen(meta("ourSong")) { [weak self] d in
                self?.ourSong = AppleRoomSong(d)
            },
            db.listen(meta("visit")) { [weak self] d in
                self?.visit = VisitDoc(d)
                self?.loaded.insert("visit")
            },
            db.listen(meta("bucket")) { [weak self] d in
                self?.bucket = BucketDoc(d)
                self?.loaded.insert("bucket")
            },
            db.listen(meta("stream")) { [weak self] d in
                self?.streamDoc = d ?? [:]
            },
            db.listen(meta("push")) { [weak self] d in
                self?.pushDoc = d ?? [:]
            },
            db.listen(meta("pet")) { [weak self] d in
                guard let self else { return }
                self.petDoc = PetDoc(d)
                self.loaded.insert("pet")
                self.countPetDays()
                self.afterChange()
            },
            db.listen(meta("ranks")) { [weak self] d in
                guard let self else { return }
                self.ranksDoc = RanksDoc(d)
                self.loaded.insert("ranks")
                self.keepRank()
            },
            db.listen(meta("bests")) { [weak self] d in
                guard let self else { return }
                self.bests = BestsDoc(d)
                self.loaded.insert("bests")
                self.noteBests()
                self.syncEscapes()
                self.keepRank()
            },
            db.listen(meta("where")) { [weak self] d in
                guard let self else { return }
                self.whereDoc = WhereDoc(d)
                self.loaded.insert("where")
                self.keepZone()
            },
            db.listen(meta("about")) { [weak self] d in
                var by: [String: [String: String]] = [:]
                for (uid, v) in (d ?? [:]).map("by") { if let a = v as? Doc { by[uid] = a.compactMapValues { $0 as? String } } }
                self?.aboutDoc = by
                self?.loaded.insert("about")
            },
            // (today's; listening starts again at midnight, for the next day's)
            db.listen(meta(snapDocName(today))) { [weak self] d in
                self?.snapDoc = SnapDoc(d)
                self?.loaded.insert("snap")
            },
            db.listen(meta("touch")) { [weak self] d in
                guard let self else { return }
                self.touch = TouchDoc(d)
                self.loaded.insert("touch")
                // a touch just came in (or was waiting when you arrived): the couch plays it once
                if let t = self.touchNews.first, t.id != self.playedTouch {
                    self.playedTouch = t.id
                    self.playing = t
                }
            },
            db.listen(meta("board")) { [weak self] d in
                self?.board = BoardDoc(d)
                self?.loaded.insert("board")
            },
            db.listen(prefixQuery("note-")) { [weak self] rows in
                self?.notes = rows.compactMap { Note(id: $0.id, $0.data) }.sorted { $0.at > $1.at }
                self?.loaded.insert("notes")
            },
            db.listen(meta("chat")) { [weak self] d in
                self?.chatDoc = ChatDoc(d)
                self?.loaded.insert("chatDoc")
            },
            db.listen(prefixQuery("voice-")) { [weak self] rows in
                self?.voices = rows.compactMap { VoiceNote(id: $0.id, $0.data) }.sorted { $0.at > $1.at }
                self?.loaded.insert("voices")
            },
            db.listen(prefixQuery("photo-")) { [weak self] rows in
                self?.photos = rows.compactMap { Photo(id: $0.id, $0.data) }.sorted { $0.at > $1.at }
                self?.loaded.insert("photos")
            },
            db.listen(meta("asks")) { [weak self] d in
                self?.askItems = asks(d)
                self?.loaded.insert("asks")
            },
            db.listen(meta("memories")) { [weak self] d in
                self?.memoryItems = memories(d)
                self?.loaded.insert("memories")
            },
            db.listen(prefixQuery("game-")) { [weak self] rows in
                guard let self else { return }
                var next: [GameKind: Match] = [:]
                for r in rows {
                    guard let m = Match(r.data), r.id == m.kind.docName else { continue }
                    // an older copy arriving after our own newer move
                    if let cur = self.games[m.kind], cur.id == m.id, cur.seq > m.seq { next[m.kind] = cur } else { next[m.kind] = m }
                }
                self.games = next
                self.loaded.insert("games")
                self.noteBests()
                self.demoPartner?.games()
            },
            db.listen(QuerySpec(path("activities"), orderBy: "at", descending: true, limit: 30)) { [weak self] rows in
                self?.activities = rows.map { Activity(row: $0) }
                self?.loaded.insert("activities")
            },
            db.listen(meta("playing")) { [weak self] d in self?.heardPlaying(d) },
            db.listen(meta("turntable")) { [weak self] d in
                self?.turntable = TurntableState(d)
                self?.loaded.insert("turntable")
            },
            db.listen(meta("plus")) { [weak self] d in
                self?.plusDoc = PlusDoc(d)
                self?.loaded.insert("plus")
            },
        ]
        listenToChat()
        let t = Timer(timeInterval: 30, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
        heartbeat()
        if isDemo { demoPartner = DemoPartner(place: self) }
    }

    public func stop() {
        listeners.forEach { $0.stop() }
        listeners = []
        chatListener?.stop()
        chatListener = nil
        timer?.invalidate()
        timer = nil
    }

    private func prefixQuery(_ prefix: String) -> QuerySpec {
        QuerySpec(path("meta"), filters: [Filter(Filter.documentId, .greaterOrEqual, prefix), Filter(Filter.documentId, .less, prefix + "\u{f8ff}")])
    }

    /// everything's arrived that the first screen needs
    public var ready: Bool { ["space", "members", "letters", "couch"].allSatisfy(loaded.contains) }

    func tick() {
        now = Date()
        let t = Day.today()
        if t != today {
            today = t
            start()
        }
        // let your person know you're around, every two minutes
        if Int(now.timeIntervalSince1970) % 120 < 30 { heartbeat() }
    }

    /// say you're here (the app calls this when it comes to the front, too)
    public func heartbeat() {
        save(path("members/\(me)"), ["lastActive": Values.isoNow()], "presence")
    }

    private func afterChange() {
        guard ready, space != nil else { return }
        checkIn()
        earnStitches()
        keepRank()
    }

    /* ---------- writing ---------- */

    func save(_ p: String, _ data: Doc, _ what: String) {
        let db = self.db
        Task {
            do { try await db.merge(p, data) } catch { self.failed(what, error) }
        }
    }

    private func commit(_ writes: [Write], _ what: String) {
        let db = self.db
        Task {
            do { try await db.commit(writes) } catch { self.failed(what, error) }
        }
    }

    func failed(_ what: String, _ error: Error) {
        print("[soultied] \(what): \(error)")
        DispatchQueue.main.async { self.problem = "That didn’t save. Check your connection and try again." }
    }

    private func activity(_ a: Activity) { save(path("activities/\(a.id)"), a.doc, "activity") }

    /* ---------- who's who ---------- */

    public var them: String? { space?.partner(of: me) }
    public var hostId: String { space?.creatorId ?? me }
    public var guestId: String? { space?.partnerId }
    public var partnerHere: Bool { them != nil }

    public func member(_ uid: String?) -> MemberDoc? { uid.flatMap { members[$0] } }

    public var myName: String { members[me]?.name ?? "You" }
    public var myLook: AvatarConfig { members[me]?.avatar ?? (me == hostId ? Wardrobe.defaultA : Wardrobe.defaultB) }
    public var theirName: String {
        if let t = them, let n = members[t]?.name, !n.isEmpty { return n }
        let p = space?.partnerPlaceholderName ?? ""
        // ("my person": what a place without their name was started with)
        return p.isEmpty ? "Your person" : p == "my person" ? "your person" : p
    }
    public var theirLook: AvatarConfig? { them.flatMap { members[$0]?.avatar } }

    public func status(_ uid: String) -> SeatStatus { uid == me ? .online : (members[uid]?.status(now: now) ?? .away) }

    /// the two seats on the couch: whoever started the place on the left
    public var seats: (left: Seat, right: Seat) {
        func seat(_ uid: String?) -> Seat {
            guard let uid, let m = members[uid] else { return .empty }
            return Seat(avatar: m.avatar, name: m.name, status: status(uid))
        }
        return (seat(hostId), seat(guestId))
    }

    /* ---------- the couch ---------- */

    public var couchLevel: Int { couch.level }
    public var couchShown: Int { couch.shown[me] ?? 0 }
    public var togetherToday: Bool { couch.together.contains(today) }
    /// the fire behind the couch: the days in a row you've both shown up, and how it burns (0 embers … 3 roaring);
    /// until your person moves in, it just burns steady
    public var fire: (streak: Int, level: Int) { partnerHere ? couch.fire(today: today) : (0, 2) }
    /// whether someone's been in today (each of you puts a log on the fire)
    public func hereToday(_ uid: String?) -> Bool { uid.map { couch.seen[$0] == today } ?? false }

    private func checkIn() {
        guard let w = couch.checkIn(me: me, partner: them, today: today) else { return }
        if opening.contains("couch|\(today)|\(w.together)") { return }
        opening.insert("couch|\(today)|\(w.together)")
        var d: Doc = ["seen": [me: today]]
        if w.together { d["together"] = Sentinel.arrayUnion([today]) }
        save(meta("couch"), d, "couch")
    }

    /// you've watched yourselves scoot closer
    public func markCouchShown(_ level: Int) {
        if couchShown < level { save(meta("couch"), ["shown": [me: level]], "couch") }
    }

    /* ---------- letters ---------- */

    /// After dark's heat: Hot needs Soultied Plus (without it, the cards stay flirty)
    public var heat: Int { min(letters.heat([hostId, guestId].compactMap { $0 }), plusOpen ? 2 : 1) }
    /// tonight's Hot deck is open (both of you picked Hot, with Plus)
    public var hotOpen: Bool { afterDarkOpen && heat >= 2 }
    public var afterDarkOpen: Bool { letters.afterDarkOpen(me, them) }
    public var afterDarkMine: Bool { letters.afterDarkOn[me] == true }
    public var startKey: String { space?.startKey ?? today }

    /// a letter day as it is (or as it will be, the first time either of you touches it)
    public func letter(_ kind: LetterKind, _ key: String? = nil) -> LetterDay {
        let k = key ?? today
        if let d = letters[kind][k] { return d }
        return LetterDay(dateKey: k, cardIds: Shuffle.cardsFor(kind, coupleId: sid, dateKey: k, startKey: startKey))
    }

    public func answer(_ kind: LetterKind, _ key: String, card: String, _ a: CardAnswer) {
        let d = letter(kind, key)
        guard !d.sealed(me), d.cardIds.contains(card) else { return }
        // shown straight away; the database catches up
        var l = letters
        var day = d
        var mine = day.by[me] ?? UserLetter()
        mine.cards[card] = a
        day.by[me] = mine
        l[kind][key] = day
        letters = l
        save(path("letters/\(LetterDay.docId(kind, key))"), kind.fields.merging(["dateKey": key, "cardIds": d.cardIds, "by": [me: ["cards": [card: a.doc]]]] as Doc, uniquingKeysWith: { a, _ in a }), "answer")
    }

    /// every card answered (and guessed, where there's a guess)
    public func ready(toSeal kind: LetterKind, _ key: String) -> Bool {
        let d = letter(kind, key)
        guard let mine = d.by[me] else { return false }
        return Cards.of(d.cardIds).allSatisfy { Cards.isAnswered($0, mine.cards[$0.id]) }
    }

    public func seal(_ kind: LetterKind, _ key: String) {
        let d = letter(kind, key)
        guard let mine = d.by[me], mine.sealedAt == nil, ready(toSeal: kind, key) else { return }
        let at = Values.isoNow()
        let both = them.map { d.sealed($0) } ?? false
        var m: Doc = ["sealedAt": at]
        if both { m["seenAt"] = at }
        var doc: Doc = kind.fields.merging(["dateKey": key, "cardIds": d.cardIds, "by": [me: m]] as Doc, uniquingKeysWith: { a, _ in a })
        if both { doc["revealedAt"] = at }
        var l = letters
        var day = d
        day.by[me]?.sealedAt = at
        if both {
            day.by[me]?.seenAt = at
            day.revealedAt = at
        }
        l[kind][key] = day
        letters = l
        save(path("letters/\(LetterDay.docId(kind, key))"), doc, "seal")
        if both, let t = them { opened(kind, day, partner: t) }
        nudge("letter", ["stage": both ? "open" : "waiting", "letter": kind.rawValue])
    }

    private func opened(_ kind: LetterKind, _ day: LetterDay, partner: String) {
        if kind == .daily {
            let s = scoreDay(day, me: me, them: partner)
            activity(.new(.questionRevealed, "Letter opened together", "In sync on \(s.same) of \(s.total)."))
        }
        if kind == .journey, let m = journeyMilestone(day.dateKey) { activity(.new(.questionRevealed, m.title, m.description)) }
    }

    /// Two people can seal at the same moment and each miss the other's seal: whoever notices opens it.
    private func openWhatBothSealed() {
        guard let t = them else { return }
        for kind in LetterKind.allCases {
            for d in letters[kind].values where d.revealedAt == nil && d.sealed(me) && d.sealed(t) {
                let k = "\(kind.rawValue)|\(d.dateKey)"
                if opening.contains(k) { continue }
                opening.insert(k)
                save(path("letters/\(LetterDay.docId(kind, d.dateKey))"), kind.fields.merging(["dateKey": d.dateKey, "cardIds": d.cardIds, "revealedAt": Values.isoNow()] as Doc, uniquingKeysWith: { a, _ in a }), "open letter")
            }
        }
    }

    public func markSeen(_ kind: LetterKind, _ key: String) {
        let d = letter(kind, key)
        guard d.opened, let mine = d.by[me], mine.seenAt == nil, !opening.contains("seen|\(kind)|\(key)") else { return }
        opening.insert("seen|\(kind)|\(key)")
        save(path("letters/\(LetterDay.docId(kind, key))"), kind.fields.merging(["dateKey": key, "cardIds": d.cardIds, "by": [me: ["seenAt": Values.isoNow()]]] as Doc, uniquingKeysWith: { a, _ in a }), "seen")
    }

    public func setAfterDark(_ on: Bool) { save(meta("letters"), ["afterDarkOn": [me: on]], "after dark") }
    public func setHeat(_ h: Int) { save(meta("letters"), ["afterDarkHeat": [me: h >= 2 ? 2 : 1]], "after dark") }

    public var journey: JourneyInfo { journeyInfo(letters, me: me, today: today) }
    public func startJourney() {
        if letters.journeyStart == nil { save(meta("letters"), ["journeyStart": today], "the 30 days") }
    }

    public var streak: StreakInfo { streakInfo(letters, today: today, sinceKey: space?.startKey) }
    public func mendStreak() {
        if let k = streak.mendable { save(meta("letters"), ["repairs": Sentinel.arrayUnion([k])], "mend") }
    }

    /// today's letter is waiting for you (or opened and you haven't looked)
    public var letterWaiting: Bool {
        let d = letter(.daily)
        return !d.sealed(me) || (d.opened && d.by[me]?.seenAt == nil)
    }

    /// The letter whoever made the place left for you before you moved in: they've sealed theirs, you haven't answered,
    /// and its day has passed (so Today doesn't show it). The newest of them, until you've answered it.
    public var waitingLetter: LetterDay? {
        guard let t = them, me != hostId else { return nil }
        return letters[.daily].values
            .filter { $0.dateKey < today && $0.sealed(t) && !$0.sealed(me) && $0.revealedAt == nil && $0.dateKey <= (movedInKey ?? "") }
            .max { $0.dateKey < $1.dateKey }
    }
    /// the day you took your seat (nil for whoever made the place)
    private var movedInKey: String? { members[me]?.joinedMs.map { Day.today(Date(timeIntervalSince1970: $0 / 1000)) } }

    /// older letters than the live copy keeps (newest first)
    public func olderLetters(before key: String, _ n: Int = 30) async -> [LetterDay] {
        // (After dark's letters are in the same place: keep going until there are enough of the daily ones, or no more)
        var found: [LetterDay] = [], before = key
        while found.count < n {
            let rows = (try? await db.query(QuerySpec(path("letters"), filters: [Filter("dateKey", .less, before)], orderBy: "dateKey", descending: true, limit: n * 3))) ?? []
            let days = rows.compactMap { LetterDay.parse($0.data) }
            found += days.filter { $0.0 == .daily }.map(\.1)
            guard rows.count == n * 3, let last = days.last?.1.dateKey, last < before else { break }
            before = last
        }
        return found
    }

    /* ---------- moods and touches ---------- */

    public var myMood: MoodEntry? { moods.current(me, now: now.timeIntervalSince1970 * 1000) }
    public var theirMood: MoodEntry? { moods.current(them, now: now.timeIntervalSince1970 * 1000) }
    public var moodNews: MoodEntry? {
        guard let m = theirMood, m.at > (moods.seen[me] ?? 0) else { return nil }
        return m
    }

    public func setMood(_ mood: MoodId?, _ text: String) {
        let words = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(MOOD_TEXT_MAX))
        let entry: Any = mood != nil || !words.isEmpty ? ["mood": mood?.rawValue ?? NSNull(), "text": words, "at": Values.nowMs()] as Doc : NSNull()
        save(meta("moods"), ["by": [me: entry]], "mood")
    }

    /* ---------- about the two of you ---------- */

    /// your answers, once you've given them
    public var aboutMine: [String: String]? { aboutDoc[me] }

    /// keep what you said about the two of you (question id to answer id)
    public func saveAbout(_ answers: [String: String]) {
        var d: Doc = answers
        d["at"] = String(Int(Values.nowMs()))
        save(meta("about"), ["by": [me: d]], "your answers")
    }

    /* ---------- your month together ---------- */

    /// the month a recap's about (the one just gone, in a month's first three days), worked out from what's kept
    public var recap: Recap {
        let them = self.them ?? ""
        func day(_ ms: Double) -> String { Day.today(Date(timeIntervalSince1970: ms / 1000)) }
        let input = RecapInput(
            together: couch.together,
            letters: letters.daily.values.map { d -> (day: String, opened: Bool, same: Int, total: Int) in
                let s = d.opened && !them.isEmpty ? scoreDay(d, me: me, them: them) : Score()
                return (d.dateKey, d.opened, s.same, s.total)
            },
            photos: photos.filter { !$0.gone }.map { day($0.at) },
            notes: notes.filter { !$0.gone }.map { (day($0.at), $0.kind == .doodle) }
        )
        return monthRecap(input, month: recapMonth(today).month)
    }

    /* ---------- today's photo ---------- */

    /// today's prompt, the same for both of you
    public var snapPromptToday: String { snapPrompt(sid, today) }
    public var snapStageToday: SnapStage { snapStage(snapDoc, me: me, them: them) }
    public var mySnap: SnapShot? { snapDoc.by[me] }
    /// theirs, once you've posted yours
    public var theirSnap: SnapShot? { snapStageToday == .open ? them.flatMap { snapDoc.by[$0] } : nil }

    /// post (or retake) your photo for today: `photo` is a small JPEG data: URL
    public func postSnap(photo: String, w: Int, h: Int, caption: String) {
        let words = String(caption.trimmingCharacters(in: .whitespacesAndNewlines).prefix(SNAP_CAPTION_MAX))
        save(meta(snapDocName(today)), ["by": [me: ["photo": photo, "w": w, "h": h, "caption": words, "at": Values.nowMs()] as Doc]], "your photo")
        nudge("snap")
    }

    /// one of today's photos, up on the wall with the rest (`thumb` a smaller copy for the grid)
    public func pinSnap(_ shot: SnapShot, by who: String, thumb: String) {
        let id = Values.newKey("photo-")
        db.setLater(meta("photobig-" + id.dropFirst(6)), ["data": shot.photo], self)
        db.setLater(meta(id), ["by": who, "caption": String(shot.caption.prefix(CAPTION_MAX)), "thumb": thumb, "w": shot.w, "h": shot.h, "at": Values.nowMs(), "day": today, "kept": true], self)
        pinned(.photo)
    }

    /* ---------- the next time you're together ---------- */

    /// days until you're together (nil: no day set, or it's been)
    public var visitDays: Int? { visit.daysLeft(today: today) }

    /* ---------- our list ---------- */

    /// add something to do together (for next time, or some day)
    public func addWish(_ text: String, next: Bool = false) {
        let t = cleanText(text)
        guard !t.isEmpty else { return }
        let item = BucketItem(id: Values.newKey("wish-"), text: t, by: me, at: Values.nowMs(), next: next)
        // (a long list loses its oldest done things first)
        var after = bucket
        after.items[item.id] = item
        var items: Doc = [item.id: item.doc]
        for id in after.overflow { items[id] = NSNull() }
        save(meta("bucket"), ["items": items], "your list")
    }

    /// tick it done (or not done after all)
    public func tickWish(_ id: String, done: Bool) {
        save(meta("bucket"), ["items": [id: ["done": done ? Values.nowMs() : 0, "doneBy": done ? me : ""] as Doc]], "your list")
    }

    /// star it for the next time you're together (or not)
    public func starWish(_ id: String, next: Bool) {
        save(meta("bucket"), ["items": [id: ["next": next] as Doc]], "your list")
    }

    /// take it off the list
    public func dropWish(_ id: String) {
        save(meta("bucket"), ["items": [id: NSNull()] as Doc], "your list")
    }

    /* ---------- the couples board (src/together/RanksContext.tsx) ---------- */

    /// off, you've asked, they've asked, or you're on it
    public var rankStage: RankStage { ranksDoc.stage(me: me, them: them) }

    /// say yes to the board, under this name (your person says yes too before you're on it)
    public func askRanks(_ name: RankName) {
        ranksDoc.yes[me] = Values.nowMs()
        ranksDoc.name = name
        save(meta("ranks"), ["yes": [me: Int(Values.nowMs())], "name": name.list], "the board")
        demoPartner?.ranks()
    }

    /// your person asked: yes (you're both on it), or not now (neither of you is)
    public func answerRanks(_ yes: Bool) {
        if yes {
            ranksDoc.yes[me] = Values.nowMs()
            save(meta("ranks"), ["yes": [me: Int(Values.nowMs())]], "the board")
        } else {
            leaveRanks()
        }
    }

    /// a new name on the board
    public func renameRanks(_ name: RankName) {
        ranksDoc.name = name
        save(meta("ranks"), ["name": name.list], "the board")
    }

    /// take the two of you off the board (and take back an ask)
    public func leaveRanks() {
        var yes: Doc = [me: NSNull()]
        if let t = them { yes[t] = NSNull() }
        for uid in ranksDoc.yes.keys { yes[uid] = NSNull() }
        ranksDoc.yes = [:]
        rankKey = nil
        // (your yes goes first, so neither of you can put the line back up after it's gone)
        let db = self.db, p = meta("ranks"), line = "leaderboard/\(sid)", y = yes
        Task {
            do {
                try await db.merge(p, ["yes": y])
                try await db.delete(line)
            } catch { self.failed("the board", error) }
        }
    }

    /// your line on the board, as it would be now
    public var rankEntry: RankEntry? {
        guard let name = ranksDoc.name, let t = them else { return nil }
        let host = hostId == me ? myLook : (member(t)?.avatar ?? Wardrobe.defaultA)
        let guest = hostId == me ? (member(t)?.avatar ?? Wardrobe.defaultB) : myLook
        return RankEntry(name: name, looks: [host, guest], couch: couch, today: today, bests: bests, now: Values.nowMs())
    }

    /// keeps your line on the board up to date while you're both on it
    private func keepRank() {
        guard ready, ["ranks", "bests"].allSatisfy(loaded.contains), rankStage == .on, let e = rankEntry else {
            if rankStage != .on { rankKey = nil }
            return
        }
        guard e.key != rankKey else { return }
        rankKey = e.key
        let db = self.db, p = "leaderboard/\(sid)", d = e.doc
        Task {
            do { try await db.set(p, d, merge: false) } catch {
                print("[soultied] the board: \(error)")
                await MainActor.run { self.rankKey = nil }
            }
        }
    }

    /// a finished Kitchen Rush shift or Doodle Guess game that beats your best
    private func noteBests() {
        guard loaded.contains("bests"), loaded.contains("games") else { return }
        guard let p = bests.patch(kitchen: games[.kitchen], doodle: games[.doodle], now: Values.nowMs()) else { return }
        let key = "\(p["kitchen"] ?? "")|\(p["doodle"] ?? "")|\((p["week"] as? Doc).map { "\($0["w"] ?? "")/\($0["kitchen"] ?? "")/\($0["doodle"] ?? "")" } ?? "")"
        guard key != bestsSent else { return }
        bestsSent = key
        save(meta("bests"), p, "your bests")
    }

    /// how a Kitchen Rush shift went (kept if it's your most stars on it; either phone may say so)
    public func noteShift(_ n: Int, stars: Int) {
        guard loaded.contains("bests"), stars > (bests.shifts[n] ?? 0) else { return }
        bests.shifts[n] = stars
        save(meta("bests"), ["shifts": ["\(n)": stars] as Doc], "your stars")
    }

    /// how a level of Meet Me Halfway went, the same way
    public func noteHalfway(_ n: Int, stars: Int) {
        guard loaded.contains("bests"), stars > (bests.halfway[n] ?? 0) else { return }
        bests.halfway[n] = stars
        save(meta("bests"), ["halfway": ["\(n)": stars] as Doc], "your stars")
    }

    /// how high you've climbed in Tied, the same way
    public func noteTied(_ floors: Int) {
        guard loaded.contains("bests"), floors > bests.tied else { return }
        bests.tied = floors
        save(meta("bests"), ["tied": floors], "your keepsakes")
    }

    /// how far you've got in Trust Fall, the same way
    public func noteTrust(_ rooms: Int) {
        guard loaded.contains("bests"), rooms > bests.trust else { return }
        bests.trust = rooms
        save(meta("bests"), ["trust": rooms], "your rooms")
    }

    /// a way out of an escape room (kept if it's your fastest)
    public func noteEscape(_ room: RoomId, ms: Double) {
        guard loaded.contains("bests"), let p = bests.escapePatch(room, ms: ms) else { return }
        bests.escape[room] = Int(ms.rounded())
        save(meta("bests"), p, "your bests")
    }

    /// escapes from before the board (kept on this phone): once, when your bests arrive
    private func syncEscapes() {
        guard !escapesSynced, !isDemo else { return }
        escapesSynced = true
        for (room, ms) in EscapeSave.load(sid).best { noteEscape(room, ms: ms) }
    }

    /// one of the boards, best first (nil if it couldn't be fetched)
    public func board(_ id: BoardId) async -> [BoardRow]? {
        let q = id.query
        do {
            let rows = try await db.query(QuerySpec("leaderboard", orderBy: q.field, descending: q.descending, limit: Ranks.limit))
            return Ranks.rows(id, rows, mine: sid, today: today, now: Values.nowMs())
        } catch {
            print("[soultied] board \(id.rawValue): \(error)")
            return nil
        }
    }

    /* ---------- how far apart ---------- */

    /// yours and theirs (nil until there's anything kept)
    public var whereMine: WhereEntry? { whereDoc.by[me] }
    public var whereTheirs: WhereEntry? { them.flatMap { whereDoc.by[$0] } }
    /// how far apart you are, once you've both shared roughly where you are
    public var apartKm: Double? { whereDoc.apartKm(me: me, them: them) }
    /// your time zone (in the demo room, Aanya's)
    public var myZone: String { isDemo ? (whereMine?.tz ?? TimeZone.current.identifier) : TimeZone.current.identifier }

    /// keeps your time zone up to date, so your person can see what time it is for you
    private func keepZone() {
        let zone = TimeZone.current.identifier
        guard !isDemo, WhereDoc.isZone(zone), whereMine?.tz != zone else { return }
        save(meta("where"), ["by": [me: ["tz": zone, "at": Values.nowMs()] as Doc]], "your time zone")
    }

    /// share roughly where you are (rounded to a tenth of a degree, about 11 km, before it's kept)
    public func shareWhere(lat: Double, lon: Double) {
        let zone = TimeZone.current.identifier
        var e: Doc = ["lat": roundCoord(lat), "lon": roundCoord(lon), "at": Values.nowMs()]
        if WhereDoc.isZone(zone) && !isDemo { e["tz"] = zone }
        save(meta("where"), ["by": [me: e]], "where you are")
    }

    /// stop sharing where you are (your time zone stays)
    public func stopSharingWhere() {
        save(meta("where"), ["by": [me: ["lat": NSNull(), "lon": NSNull(), "at": Values.nowMs()] as Doc]], "where you are")
    }

    /// sets the day you'll be together next, and where or what for ("" for the day takes it down)
    public func setVisit(date: String, what: String) {
        let ok = VisitDoc.isKey(date)
        let words = ok ? String(what.trimmingCharacters(in: .whitespacesAndNewlines).prefix(VISIT_WHAT_MAX)) : ""
        save(meta("visit"), ["date": ok ? date : "", "what": words, "by": me, "at": Values.nowMs()], "the date")
    }

    public func markMoodSeen() {
        if let m = moodNews { save(meta("moods"), ["seen": [me: m.at]], "mood") }
    }

    public var touchNews: [Touch] { touch.unseen(me: me, them: them) }
    public var lastSent: Touch? { touch.lastSent(by: me) }

    public func sendTouch(_ kind: TouchKind, reply: Bool = false) {
        let t = Touch(id: Values.newKey("t-"), by: me, kind: kind, at: Values.nowMs())
        var items: Doc = [t.id: t.doc]
        for id in touch.toDrop() { items[id] = NSNull() }
        save(meta("touch"), ["items": items], "touch")
        playing = t
        if !reply { demoPartner?.touched(kind) }
        nudge("touch", ["touch": kind.rawValue, "reply": reply])
    }

    public func markTouchesSeen() {
        if let t = touchNews.first { save(meta("touch"), ["seen": [me: t.at]], "touch") }
    }

    /// "Rohan hugged you back." / "Rohan sent you two hugs and a kiss."
    public var touchLine: String? {
        let news = touchNews
        guard let newest = news.first, partnerHere else { return nil }
        if news.count > 1 { return "\(theirName) sent you \(touchSummary(news))." }
        let back = lastSent.map { $0.kind == newest.kind && newest.at - $0.at > 0 && newest.at - $0.at < 3 * 60e3 && newest.kind != .hands } ?? false
        let ago = now.timeIntervalSince1970 * 1000 - newest.at
        return "\(theirName) \(touchDef(newest.kind).did)\(back ? " back" : "").\(ago > 5 * 60e3 ? " (\(Activity(id: "", type: "", title: "", description: "", at: Values.iso(Date(timeIntervalSince1970: newest.at / 1000))).ago(now: now).lowercased()))" : "")"
    }

    /* ---------- questions you ask each other ---------- */

    public var asksView: AsksView { viewAsks(askItems, me: me, them: them) }

    /// ask (and answer it yourself; your answer stays hidden until your person answers too)
    public func ask(_ prompt: String, options: [String], mine: AskAnswer) {
        let p = String(prompt.trimmingCharacters(in: .whitespacesAndNewlines).prefix(ASK_PROMPT_MAX))
        guard !p.isEmpty else { return }
        let opts = options.map { String($0.trimmingCharacters(in: .whitespaces).prefix(ASK_OPTION_MAX)) }.filter { !$0.isEmpty }
        let id = Values.newKey("ask-")
        let at = Values.nowMs()
        var m = mine
        m.at = at
        let item: Doc = ["id": id, "by": me, "prompt": p, "options": opts.count >= 2 ? Array(opts.prefix(4)) : [String](), "at": at, "answers": [me: m.doc], "seen": Doc()]
        save(meta("asks"), ["items": [id: item]], "ask")
        demoPartner?.asked(id, options: opts.count >= 2 ? opts : [])
        nudge("ask", ["prompt": p])
    }

    public func answerAsk(_ a: Ask, _ mine: AskAnswer) {
        guard a.answers[me] == nil else { return }
        var m = mine
        m.at = Values.nowMs()
        save(meta("asks"), ["items": [a.id: ["answers": [me: m.doc]]]], "answer")
        if let t = them, a.answers[t] != nil { activity(.new(.questionRevealed, "A question, answered", "“\(a.prompt)”")) }
        nudge("answer", ["prompt": a.prompt])
    }

    public func markAskSeen(_ a: Ask) {
        if a.seen[me] == nil { save(meta("asks"), ["items": [a.id: ["seen": [me: Values.nowMs()]]]], "ask") }
    }

    /// take back a question nobody's answered yet
    public func withdrawAsk(_ a: Ask) {
        guard a.by == me, them.map({ a.answers[$0] == nil }) ?? true else { return }
        save(meta("asks"), ["items": [a.id: NSNull()]], "ask")
    }

    /* ---------- our wall ---------- */

    public var wallNews: (at: Double, kind: PinKind)? { board.news(me: me, them: them) }
    public func markWallSeen() {
        if let n = wallNews { save(meta("board"), ["seen": [me: n.at]], "wall") }
    }

    private func pinned(_ kind: PinKind, ref: String? = nil) {
        let at = Values.nowMs()
        var d: Doc = ["last": [me: ["at": at, "kind": kind.rawValue]]]
        // (your person's home-screen widget looks here for your latest doodle)
        if kind == .doodle, let ref { d["drew"] = [me: ["id": ref, "at": at]] }
        save(meta("board"), d, "wall")
        if kind != .voice { nudge("wall", ["what": kind.rawValue]) }
    }

    /* ---------- texting ---------- */

    /// the days of chat that are loaded, live
    private func listenToChat() {
        chatListener?.stop()
        let from = Chat.docName(Values.nowMs() - Double(chatDays) * 86_400_000)
        let q = QuerySpec(path("meta"), filters: [Filter(Filter.documentId, .greaterOrEqual, from), Filter(Filter.documentId, .less, Chat.prefix + "\u{f8ff}")])
        chatListener = db.listen(q) { [weak self] rows in
            self?.chat = Chat.sorted(rows.flatMap { Chat.day($0.data) })
            self?.loaded.insert("chat")
        }
    }

    /// what they've said since you last looked
    public var chatUnread: [ChatMessage] {
        guard let them else { return [] }
        let since = chatDoc.seen[me] ?? 0
        return chat.filter { $0.by == them && $0.at > since }
    }

    /// they've seen everything you've said up to this one
    public var chatSeenId: String? {
        guard let them, let at = chatDoc.seen[them] else { return nil }
        return chat.last { $0.by == me && $0.at <= at }?.id
    }

    /// when you last said something (it may not be back from the cloud yet), so two sent quickly stay in order
    @ObservationIgnored private var lastSaid = 0.0

    /// say something (false if there was nothing in it)
    @discardableResult
    public func say(_ text: String) -> Bool {
        let t = Chat.clean(text)
        guard !t.isEmpty else { return false }
        // (never before what they just said, if one of your clocks is a little off)
        let at = Swift.max(Values.nowMs(), (chat.last?.at ?? 0) + 1, lastSaid + 1)
        lastSaid = at
        let id = Values.newKey("m-")
        save(meta(Chat.docName(at)), ["m": [id: ["by": me, "text": t, "at": at]]], "message")
        save(meta("chat"), ["last": [me: ["id": id, "text": t, "at": at]]], "message")
        nudge("chat", ["text": String(t.prefix(140))])
        demoPartner?.told()
        return true
    }

    /// take back something you said
    public func unsay(_ m: ChatMessage) {
        guard m.by == me else { return }
        save(meta(Chat.docName(m.at)), ["m": [m.id: ["text": "", "gone": true]]], "message")
        if chatDoc.last[me]?.id == m.id {
            let before = chat.last { $0.by == me && $0.id != m.id }
            save(meta("chat"), ["last": [me: ["id": before?.id ?? "", "text": before?.text ?? "", "at": before?.at ?? 0]]], "message")
        }
    }

    /// you're looking at it
    public func markChatSeen() {
        if let at = chatUnread.last?.at { save(meta("chat"), ["seen": [me: at]], "chat") }
    }

    /// load another month of it
    public func earlierChat() async {
        let had = chat.count
        chatDays += Chat.more
        listenToChat()
        try? await Task.sleep(nanoseconds: 900_000_000)
        if chat.count == had { chatMore = false }
    }

    /* ---------- voice notes ---------- */

    /// the newest one your person left that you haven't heard
    public var unheardVoiceNote: VoiceNote? { unheardVoice(voices, me: me, them: them) }

    /// leave a voice note (AAC in MP4, as recorded); false if it's too big to send
    @discardableResult
    public func sendVoice(_ audio: Data, secs: Double, levels: [Double]) -> Bool {
        let b64 = audio.base64EncodedString()
        guard !audio.isEmpty, b64.utf8.count <= VOICE_MAX_CHARS else { return false }
        let id = Values.newKey("voice-")
        db.setLater(meta(id), VoiceNote.doc(by: me, secs: secs, audio: b64, peaks: peaksFrom(levels)), self)
        pinned(.voice)
        nudge("voice", ["secs": secs])
        return true
    }

    /// you've heard it (the first time)
    public func heardVoice(_ id: String) {
        guard let v = voices.first(where: { $0.id == id }), v.heard[me] == nil else { return }
        save(meta(id), ["heard": [me: Values.nowMs()]], "voice note")
    }

    /// take one of yours down
    public func removeVoice(_ id: String) {
        save(meta(id), ["gone": true, "audio": ""], "voice note")
    }

    public func pinNote(_ text: String, paper: Int) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        let n = Note.new(by: me, text: t, paper: paper)
        db.setLater(meta(n.id), n.doc, self)
        pinned(.text)
    }

    /// pins a doodle up, and hangs it in the frame over the couch if you like
    public func pinDoodle(_ px: [UInt8], hang: Bool) {
        let s = Doodle.encode(px)
        let n = Note.new(by: me, doodle: s)
        db.setLater(meta(n.id), n.doc, self)
        pinned(.doodle, ref: n.id)
        if hang { hangArt(Doodle.art(s, ref: n.id, by: me)) }
    }

    public func love(_ note: Note) {
        let on = note.loved[me] == nil
        save(meta(note.id), ["loved": [me: on ? Values.nowMs() as Any : NSNull()]], "wall")
    }

    public func keep(_ note: Note, _ on: Bool = true) { save(meta(note.id), ["kept": on], "wall") }
    public func takeDown(_ note: Note) {
        save(meta(note.id), ["gone": true], "wall")
        if board.art?.ref == note.id { hangArt(nil) }
    }

    /// a photo for the wall: `big` and `thumb` are JPEG data: URLs, `art` the little version for the frame
    public func addPhoto(big: String, thumb: String, w: Int, h: Int, caption: String, day: String, art: WallArt?) {
        let id = Values.newKey("photo-")
        let at = Values.nowMs()
        db.setLater(meta("photobig-" + id.dropFirst(6)), ["data": big], self)
        db.setLater(meta(id), ["by": me, "caption": String(caption.prefix(CAPTION_MAX)), "thumb": thumb, "w": w, "h": h, "at": at, "day": isDayKey(day) ? day : "", "kept": true], self)
        pinned(.photo)
        if var a = art {
            a.ref = id
            a.by = me
            a.at = at
            hangArt(a)
        }
    }

    public func bigPhoto(_ p: Photo) async -> String? {
        (try? await db.get(meta(p.bigName)))?.str("data")
    }

    public func editPhoto(_ p: Photo, caption: String? = nil, day: String? = nil, kept: Bool? = nil) {
        var d: Doc = [:]
        if let c = caption { d["caption"] = String(c.prefix(CAPTION_MAX)) }
        if let x = day { d["day"] = isDayKey(x) ? x : "" }
        if let k = kept { d["kept"] = k }
        save(meta(p.id), d, "photo")
    }

    public func takeDown(_ p: Photo) {
        save(meta(p.id), ["gone": true], "photo")
        if board.art?.ref == p.id { hangArt(nil) }
    }

    public func hangArt(_ a: WallArt?) { save(meta("board"), ["art": a?.doc ?? NSNull()], "frame") }

    public func addMemory(title: String, day: String, text: String, photo: String = "") {
        let t = String(title.trimmingCharacters(in: .whitespacesAndNewlines).prefix(MEMORY_TITLE_MAX))
        guard !t.isEmpty, isDayKey(day) else { return }
        let m = Memory(id: Values.newKey("mem-"), by: me, title: t, day: day, text: String(text.prefix(MEMORY_TEXT_MAX)), photo: photo, at: Values.nowMs())
        save(meta("memories"), ["items": [m.id: m.doc]], "memory")
    }

    public func forget(_ m: Memory) { save(meta("memories"), ["items": [m.id: NSNull()]], "memory") }

    public var moments: [Moment] {
        timeline(memories: Array(memoryItems.values), notes: notes, photos: photos, togetherSince: space?.togetherSince, movedIn: space.map { $0.startKey })
    }

    /* ---------- games ---------- */

    /// whoever made the place is "a", the person who joined is "b"
    public var mySeat: Side { space == nil || space?.creatorId == me ? .a : .b }
    public func seatName(_ s: Side) -> String { s == mySeat ? myName : theirName }
    /// (practising before your person's made their character: someone stands in for them)
    public func seatLook(_ s: Side) -> AvatarConfig? {
        s == mySeat ? myLook : theirLook ?? (practising == nil ? nil : me == hostId ? Wardrobe.defaultB : Wardrobe.defaultA)
    }
    /// the live game you're practising against the bot, if you are (LiveSession)
    public internal(set) var practising: GameKind?

    /// the games waiting on you: your move, boats to hide, or an invitation
    public var gamesWaiting: [GameKind] {
        guard partnerHere else { return [] }
        let t = now.timeIntervalSince1970 * 1000
        return GameKind.allCases.filter { Play.needsMe(games[$0], mySeat, now: t) }
    }

    /// a move you made (or a new game you started)
    public func saveGame(_ m: Match) { commitGame(m, by: mySeat) }

    /// the line between the two of you for live things (games, for now)
    public func liveChannel(_ topic: String) -> LiveChannel { db.live(path("live/\(topic)/events")) }

    /// Netflix / Prime Video together: the episodes and films you've watched as a pair, and where you left off
    /// in each show (the website's TogetherLog, in meta/stream)
    public func watchStreamLog(_ fn: @escaping (Doc?) -> Void) -> Listener { db.listen(meta("stream"), fn) }
    /// (`dur`: how long the episode is, when the player knows; Netflix and Prime only note what you watch together)
    public func saveWatched(key: String, showKey: String, show: String, episode: String, url: String, pos: Double, dur: Double = 0) {
        let at = Values.nowMs()
        save(meta("stream"), [
            "seen": [key: ["show": show, "episode": episode, "at": at]],
            "shows": [showKey: ["show": show, "episode": episode, "key": key, "url": url, "pos": pos, "dur": dur > 0 && dur.isFinite ? Int(dur.rounded(.down)) : 0, "by": "both", "at": at]],
        ], "watched")
    }

    /// Continue watching: what you were part way through, newest first (the app's three sites)
    public var tapes: [Tape] { Tapes.from(streamDoc, now: now.timeIntervalSince1970 * 1000, max: 6, platforms: Tapes.appPlatforms) }

    /// where you got to in a YouTube video (with your person on the couch, or on your own)
    public func saveTape(videoId: String, title: String, pos: Double, dur: Double, together: Bool) {
        let patch = Tapes.youTubePatch(id: videoId, title: title, pos: pos, dur: dur, by: together ? "both" : me, at: Values.nowMs())
        streamDoc = Values.deepMerge(streamDoc, patch)
        save(meta("stream"), patch, "where you got to")
    }
    /// a line in what's happened lately ("Watched together: Dark S1:E2 on Netflix.")
    public func noteWatchedTogether(_ description: String) {
        activity(Activity.new(.watchedTogether, "Watched together", description))
    }

    /// Doodle Guess's page, as last saved by whoever's drawing
    public func watchDoodleCanvas(_ fn: @escaping (Doc?) -> Void) -> Listener { db.listen(meta("doodle-canvas"), fn) }
    public func saveDoodleCanvas(_ d: Doc) { db.setLater(meta("doodle-canvas"), d, self) }

    /// Stores a move by `writer` and, if it ended the game, counts the win and notes it in what's happened lately.
    func commitGame(_ m0: Match, by writer: Side) {
        let prev = games[m0.kind]
        // a second tap before the screen caught up would replay a move from an older board: ignore it
        if m0.kind.info.mode == .turns, let p = prev, p.id == m0.id, m0.seq < p.seq { return }
        var m = m0
        m.updatedAt = Values.nowMs()
        m.updatedBy = writer
        m.seq = prev.map { $0.id == m0.id ? $0.seq + 1 : 0 } ?? 0
        let justEnded = m.status == .over && !(prev?.id == m.id && prev?.status == .over)
        if justEnded, let w = m.winnerSeat { m.wins[w, default: 0] += 1 }
        games[m.kind] = m
        db.setLater(meta(m.kind.docName), m.doc, self)
        // your move made it their turn (or you've asked them to play a live game): tell them
        if writer == mySeat {
            let other: Side = mySeat == .a ? .b : .a
            if Play.needsMe(m, other, now: m.updatedAt) && !Play.needsMe(prev, other, now: m.updatedAt) {
                nudge(Play.isLiveInvite(m.kind) ? "live" : "turn", ["game": m.kind.info.name])
            }
        }
        if justEnded {
            let line = Play.endLine(m, name: seatName)
            if !line.isEmpty { activity(.new(.playedGame, m.kind.info.name, line)) }
        }
        demoPartner?.games()
    }

    /* ---------- the record player (src/music/TurntableContext.tsx) ---------- */

    /// a record (or a song) is on, for both of you
    public var recordOn: Bool { turntable?.isOn(Values.nowMs()) ?? false }

    /// writes the whole record player at once, as the website does
    private func turn(_ t: TurntableState?) {
        guard let t else { return }
        turntable = t
        let db = self.db, p = meta("turntable")
        Task {
            do { try await db.set(p, t.doc, merge: false) } catch { self.failed("record player", error) }
        }
    }

    /// Our song (Plus): save it for both of you and play it from the start
    public func chooseAppleSong(_ song: AppleRoomSong) {
        guard plusOpen else { return }
        save(meta("ourSong"), song.doc, "your song")
        controlAppleSong(song, position: 0, playing: true)
    }

    public func controlAppleSong(_ song: AppleRoomSong, position: Double, playing: Bool) {
        guard plusOpen else { return }
        let now = Values.nowMs()
        // Legacy clients see a stopped record and remain silent.
        var state = TurntableState(by: me, at: now)
        state.apple = song.positioned(position, playing: playing)
        turn(state)
    }

    public func playRecord(_ album: String = "jazz") { turn(.jazz(turntable, by: me, now: Values.nowMs(), album: album)) }

    /// put a song from YouTube on instead; what's wrong with the link, if it isn't one
    public func playSong(_ link: String) -> String? {
        guard let t = TurntableState.song(link, turntable, by: me, now: Values.nowMs()) else {
            return "That doesn’t look like a link to a song on YouTube. Try copying it again from Share > Copy link."
        }
        turn(t)
        return nil
    }

    public func liftNeedle() { turn(turntable?.lifted(by: me, now: Values.nowMs())) }
    public func nextTrack() { turn(turntable?.skipped(by: me, now: Values.nowMs())) }
    /// the song's title, once its player knows it (only whoever put it on writes it down)
    public func songTitle(_ id: String, _ title: String) { turn(turntable?.titled(id, title, me: me, now: Values.nowMs())) }
    /// the song finished, or can't play here: the needle lifts for both of you
    public func songEnded(_ id: String) { turn(turntable?.songEnded(id, by: me, now: Values.nowMs())) }

    /* ---------- Soultied Plus ---------- */

    /// this place has Soultied Plus (bought by either of you, on the App Store or the website, or its free week)
    public var hasPlus: Bool { paidPlus || onFreeWeek }
    /// Plus that's been paid for
    public var paidPlus: Bool { space?.paidPlus ?? false }
    /// the place's first week, when everything's open without paying (Place.freeWeekMs)
    public var onFreeWeek: Bool { !paidPlus && (freeWeekUntil ?? 0) > Values.nowMs() }
    /// when the free week ends (ms): it counts from when your person moved in, if that was after the place was made
    public var freeWeekUntil: Double? { space?.freeWeekUntil(joinedMs: member(space?.partnerId)?.joinedMs) }
    /// when it runs to (ms), if it has it
    public var plusUntil: Double? { space?.plusUntil }
    /// Plus can be bought here (the App Store's plans have loaded): until then nothing's locked
    public var plusForSale = false
    /// what Plus opens is open: with Plus, in the demo room (so everything can be tried), and while it can't be bought
    public var plusOpen: Bool { hasPlus || isDemo || !plusForSale }

    public func canPlay(_ k: GameKind) -> Bool { plusOpen || PlusRules.freeGames.contains(k) || PlusRules.partlyFree.contains(k) }
    /// every level of a game: with Plus, or when the whole game is free (Tied, Meet Me Halfway)
    public func allOf(_ k: GameKind) -> Bool { plusOpen || PlusRules.freeGames.contains(k) }
    public func canEscape(_ room: RoomId) -> Bool { plusOpen || PlusRules.freeRooms.contains(room) }

    /// tonight, as a Netflix / Prime Video night
    public var night: NightCheck { nightCheck(plusDoc, today: today, plus: plusOpen) }

    /// starting Netflix or Prime Video: counts tonight as one of the month's free nights (false when they're used up)
    @discardableResult
    public func takeNight() -> Bool {
        let n = night
        guard n.ok else { return false }
        if !plusOpen && !n.already {
            var d = plusDoc
            d.nights[PlusRules.month(today), default: []].insert(today)
            plusDoc = d
            save(meta("plus"), ["nights": [PlusRules.month(today): [today: true]]], "movie night")
        }
        return true
    }

    /* ---------- decorating ---------- */

    public var decor: Decor { decorDoc.decor }
    public var stitches: Int { decorDoc.balance }

    private func earnStitches() {
        guard loaded.contains("decor") else { return }
        let d = decorDoc
        func has(_ k: String) -> Bool { d.earned[k] != nil || earnSent.contains(k) }
        var credits: [(String, Int, String)] = []
        if !has(DecorDoc.earnWelcome) { credits.append((DecorDoc.earnWelcome, Catalogue.welcomeGift(couch.together.count), "welcome")) }
        // (paid Plus only: the free week opens everything, but the month's stitches stay a Plus gift)
        if paidPlus && !has(PlusRules.bonusKey(today)) { credits.append((PlusRules.bonusKey(today), PlusRules.bonusStitches, "this month’s Soultied Plus stitches")) }
        if partnerHere {
            let v = DecorDoc.earnVisit(today, me)
            if !has(v) { credits.append((v, Catalogue.visit, "you showed up")) }
            if togetherToday && !has(DecorDoc.earnTogether(today)) { credits.append((DecorDoc.earnTogether(today), Catalogue.together, "you’re both here today")) }
            if letter(.daily).opened && !has(DecorDoc.earnLetter(today)) { credits.append((DecorDoc.earnLetter(today), Catalogue.letter, "today’s letter is open")) }
            if decor.pet != "none" && petView?.mood == .both && !has(DecorDoc.earnPet(today)) {
                credits.append((DecorDoc.earnPet(today), Catalogue.pet, "you both looked after \(petName ?? "your pet")"))
            }
        }
        if credits.isEmpty { return }
        credits.forEach { earnSent.insert($0.0) }
        var earned: Doc = [:]
        for c in credits { earned[c.0] = c.1 }
        save(meta("decor"), ["earned": earned], "stitches")
        let amount = credits.reduce(0) { $0 + $1.1 }
        if credits.contains(where: { $0.2 == "welcome" }) {
            stitchNote = "A housewarming gift: \(amount) stitches to decorate the room with."
        } else {
            let r = credits.map(\.2)
            let why = r.count <= 1 ? (r.first ?? "") : r.dropLast().joined(separator: ", ") + ", and " + r.last!
            stitchNote = "+\(amount) stitches: \(why)."
        }
    }

    public func owns(_ i: DecorItem) -> Bool { decorDoc.owns(i) }

    /// buy it (if you can) and put it out; false when you're short
    @discardableResult
    public func buy(_ i: DecorItem) -> Bool {
        if owns(i) {
            place(i)
            return true
        }
        guard stitches >= i.price else { return false }
        save(meta("decor"), ["bought": [i.key: ["by": me, "at": Values.nowMs(), "price": i.price]], "placed": [i.slot.rawValue: i.id]], "decor")
        let a = Catalogue.announce(i, who: myName)
        activity(.new(.roomDecorated, a.title, a.description))
        return true
    }

    public func place(_ i: DecorItem) {
        if owns(i) { save(meta("decor"), ["placed": [i.slot.rawValue: i.id]], "decor") }
    }

    /// what the pet that's out is called (nil until someone names it)
    public var petName: String? { decor.pet == "none" ? nil : decorDoc.petNames[decor.pet] }
    public func petName(_ id: String) -> String? { decorDoc.petNames[id] }

    /// give a pet its name, or a new one
    public func namePet(_ i: DecorItem, _ raw: String) {
        let name = DecorDoc.cleanPetName(raw)
        guard i.slot == .pet, i.id != "none", !name.isEmpty else { return }
        let before = decorDoc.petNames[i.id]
        guard name != before else { return }
        save(meta("decor"), ["petNames": [i.id: name]], "decor")
        let what = i.name.lowercased()
        if let before {
            activity(.new(.roomDecorated, "A new name", "\(myName) renamed \(before) the \(what): now it’s \(name)."))
        } else {
            activity(.new(.roomDecorated, "A name for the pet", "\(myName) named the \(what) \(name)."))
        }
    }

    /* ---------- the pet you both raise (src/together/PetContext.tsx) ---------- */

    /// how the pet's doing today (nil while nobody sleeps on the cushion)
    public var petView: PetView? { decor.pet == "none" ? nil : petDoc.view(today: today, me: me, them: them) }

    /// its name, or "your ginger cat" while it hasn't got one
    public var petCallName: String {
        if let n = petName { return n }
        return "your \((Catalogue.item(.pet, decor.pet)?.name ?? "pet").lowercased())"
    }

    /// Look after it: what it did ("Biscuit wolfed it down."), and a line if today took it up a level (nil when
    /// you already have today).
    @discardableResult
    public func carePet(_ act: PetAct) -> (reaction: String, levelUp: String?)? {
        guard decor.pet != "none", let patch = petDoc.carePatch(today: today, me: me, them: them, act: act, now: Values.nowMs()) else { return nil }
        // the first thing you do for it today, before your person's been by: their turn
        if let v = petView, v.mine.isEmpty, v.theirs.isEmpty { nudge("pet", ["act": act.rawValue, "pet": petCallName]) }
        let before = Pet.level(petDoc.bond).level
        petDoc = PetDoc(Values.deepMerge(petDoc.doc, patch))
        save(meta("pet"), patch, "the pet")
        let after = Pet.level(petDoc.bond).level
        let name = petCallName
        earnStitches()
        return (Pet.reaction(act, name: name), after > before ? Pet.levelUp(after, name: name) : nil)
    }

    /// a day you both looked after it at the same moment (neither saw the other's yet): count it now
    private func countPetDays() {
        guard let p = petDoc.missingDays(me: me, them: them) else { return }
        save(meta("pet"), p, "the pet")
    }

    /* ---------- notifications on your person's phone (functions/push.js) ---------- */

    /// tell your person's phone (not in the demo room, and only once they've moved in)
    public func nudge(_ kind: String, _ args: Doc = [:]) {
        guard !isDemo, partnerHere else { return }
        nudger?(kind, args)
    }

    /// what you've turned off (letters, touches, games, watch, wall, pet: all on until you say)
    public var pushPrefs: [String: Bool] {
        ((pushDoc["prefs"] as? Doc)?[me] as? Doc)?.compactMapValues { $0 as? Bool } ?? [:]
    }
    public func pushOn(_ group: String) -> Bool { pushPrefs[group] ?? true }
    public func setPush(_ group: String, _ on: Bool) {
        let patch: Doc = ["prefs": [me: [group: on]]]
        pushDoc = Values.deepMerge(pushDoc, patch)
        save(meta("push"), patch, "notifications")
    }

    /// this phone, for notifications: its token from Firebase, and its time zone (so nothing arrives at night)
    public func savePushDevice(token: String, tz: String) {
        guard !isDemo, !token.isEmpty else { return }
        let key = "ios" + String(Shuffle.hashStr(token), radix: 36)
        let known = ((pushDoc["devices"] as? Doc)?[me] as? Doc)?[key] as? Doc
        // (once a day is plenty to say it's still here)
        if known?.str("token") == token, known?.str("tz") == tz, Values.nowMs() - (known?.num("at") ?? 0) < 86_400_000 { return }
        let patch: Doc = ["devices": [me: [key: ["token": token, "tz": tz, "platform": "ios", "at": Values.nowMs()] as Doc]]]
        pushDoc = Values.deepMerge(pushDoc, patch)
        save(meta("push"), patch, "notifications")
    }

    /* ---------- you two ---------- */

    public func setLook(_ a: AvatarConfig) {
        save(path("members/\(me)"), ["avatar": Wardrobe.dictionary(a)], "look")
        activity(.new(.avatarUpdated, "New look", "\(myName) changed their look."))
    }

    public func setName(_ n: String) {
        let name = String(n.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
        if !name.isEmpty { save(path("members/\(me)"), ["name": name], "name") }
    }

    public func rename(_ name: String, togetherSince: String?) {
        var patch: Doc = ["name": String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60))]
        if let t = togetherSince, isDayKey(t) { patch["togetherSince"] = t }
        let db = self.db, p = "spaces/\(sid)", d = patch
        Task {
            do { try await db.update(p, d) } catch { self.failed("place", error) }
        }
    }

    /// a fresh invite, for a week
    public func newInvite() {
        guard let sp = space, sp.creatorId == me, sp.partnerId == nil else { return }
        let code = Places.makeCode()
        let ms = (Values.nowMs() + Places.week).rounded()
        let host = members[me] ?? MemberDoc(name: myName, avatar: myLook)
        let invite = Places.invitePayload(spaceId: sid, creatorId: me, spaceName: sp.name, host: host, partnerName: sp.partnerPlaceholderName, expiresMs: ms, backend: db)
        let db = self.db, sid = self.sid
        Task {
            do {
                try await db.set("invites/\(code)", invite, merge: false)
                try await db.update("spaces/\(sid)", ["inviteCode": code, "inviteExpiresAt": Values.iso(Date(timeIntervalSince1970: ms / 1000)), "inviteExpiresAtMs": ms])
            } catch { self.failed("invite", error) }
        }
    }

    public var inviteLink: String? {
        guard let c = space?.inviteCode, !c.isEmpty else { return nil }
        return InviteKit.link(c)
    }

    public var inviteExpired: Bool { (space?.inviteExpiresAtMs ?? 0) < now.timeIntervalSince1970 * 1000 }

    /// days since you said you got together (nil if you haven't said)
    public var daysTogether: Int? {
        guard let t = space?.togetherSince else { return nil }
        return Day.number(today) - Day.number(t)
    }
}

extension Backend {
    /// a whole document, written once
    func setLater(_ path: String, _ data: Doc, _ place: PlaceModel) {
        Task {
            do { try await self.set(path, data, merge: false) } catch {
                print("[soultied] \(path): \(error)")
                DispatchQueue.main.async { place.problem = "That didn’t save. Check your connection and try again." }
            }
        }
    }
}

/// every change happens on the main thread (the screens, and the database's callbacks)
extension PlaceModel: @unchecked Sendable {}
