import Foundation

/* ---------- sound: Android plays and records, under the names the app already uses ---------- */

@MainActor @preconcurrency public protocol AVAudioPlayerDelegate: AnyObject { func audioPlayerDidFinishPlaying(_ p: AVAudioPlayer, successfully ok: Bool) }
@MainActor @preconcurrency public protocol AVAudioRecorderDelegate: AnyObject { func audioRecorderDidFinishRecording(_ r: AVAudioRecorder, successfully ok: Bool) }
public final class AVAudioPlayer: @unchecked Sendable {
    @MainActor static var all: [Int: Weak] = [:]; final class Weak { weak var p: AVAudioPlayer?; init(_ p: AVAudioPlayer) { self.p = p } }
    nonisolated(unsafe) static var next = 1
    let id: Int
    public weak var delegate: (any AVAudioPlayerDelegate)?
    public private(set) var isPlaying = false
    public private(set) var duration: Double = 0
    public var numberOfLoops = 0 { didSet { tell("loops", numberOfLoops) } }
    public var volume: Float = 1 { didSet { tell("volume", Double(volume)) } }
    public var enableRate = false
    public var rate: Float = 1 { didSet { tell("rate", Double(rate)) } }
    public var isMeteringEnabled = false
    private var at = 0.0, since = 0.0
    public var currentTime: Double { get { isPlaying ? min(duration > 0 && numberOfLoops == 0 ? duration : .infinity, at + (Mono.now - since) * Double(rate)) : at } set { at = newValue; since = Mono.now; tell("seek", newValue) } }
    public convenience init(contentsOf u: URL) throws { try self.init(path: u.path) }
    public convenience init(contentsOf u: URL, fileTypeHint: String?) throws { try self.init(path: u.path) }
    public convenience init(data: Data, fileTypeHint: String? = nil) throws { let u = FileManager.default.temporaryDirectory.appendingPathComponent("snd-\(UUID().uuidString).m4a"); try data.write(to: u); try self.init(path: u.path) }
    private init(path: String) throws {
        guard FileManager.default.fileExists(atPath: path) else { throw CocoaError(.fileNoSuchFile) }
        id = AVAudioPlayer.next; AVAudioPlayer.next += 1
        let i = id; let me = self
        onMain { AVAudioPlayer.all[i] = Weak(me); if AVAudioPlayer.all.count == 1 { Remote.hear("player") { d in if let k = d["player"] as? Int, let p = AVAudioPlayer.all[k]?.p { p.isPlaying = false; p.at = 0; p.delegate?.audioPlayerDidFinishPlaying(p, successfully: d["ok"] as? Bool ?? true) } } } }
        duration = SwiftUI.Host.fact("audio-length", path).flatMap(Double.init) ?? 0
        tell("make", path)
    }
    deinit { let i = id; DispatchQueue.main.async { MainActor.assumeIsolated { AVAudioPlayer.all[i] = nil; Remote.call("player", ["player": i, "do": "drop"]) } } }
    private func tell(_ w: String, _ v: Any = 0) { let i = id; nonisolated(unsafe) let v = v; onMain { Remote.call("player", ["player": i, "do": w, "with": v]) } }
    @discardableResult public func prepareToPlay() -> Bool { true }
    @discardableResult public func play() -> Bool { if !isPlaying { isPlaying = true; since = Mono.now; tell("play", at) }; return true }
    @discardableResult public func play(atTime t: Double) -> Bool { play() }
    public var deviceCurrentTime: Double { Mono.now }
    public func pause() { at = currentTime; isPlaying = false; tell("pause") }
    public func stop() { at = currentTime; isPlaying = false; tell("pause") }
    public func setVolume(_ v: Float, fadeDuration d: Double) { let i = id; onMain { Remote.call("player", ["player": i, "do": "fade", "with": Double(v), "secs": d]) } }
    public func updateMeters() {}
    public func averagePower(forChannel: Int) -> Float { -20 }
}
enum Mono { static var now: Double { ProcessInfo.processInfo.systemUptime } }
func onMain(_ f: @escaping @MainActor () -> Void) { if Thread.isMainThread { MainActor.assumeIsolated { f() } } else { DispatchQueue.main.async { MainActor.assumeIsolated { f() } } } }

@MainActor @preconcurrency public final class AVAudioRecorder {
    public weak var delegate: (any AVAudioRecorderDelegate)?
    public private(set) var isRecording = false; public var isMeteringEnabled = false; public let url: URL
    private var since = 0.0, took = 0.0, power: Float = -60
    public init(url: URL, settings: [String: Any]) throws { self.url = url; Remote.hear("recorder") { [weak self] d in if let p = d["power"] as? Double { self?.power = Float(p) } } }
    public var currentTime: Double { isRecording ? Mono.now - since : took }
    @discardableResult public func record() -> Bool { isRecording = true; since = Mono.now; Remote.call("recorder", ["do": "start", "path": url.path]); return true }
    @discardableResult public func record(forDuration d: Double) -> Bool { record(); DispatchQueue.main.asyncAfter(deadline: .now() + d) { [weak self] in if self?.isRecording == true { self?.stop() } }; return true }
    @discardableResult public func prepareToRecord() -> Bool { true }
    public func pause() { stop() }
    public func stop() { guard isRecording else { return }; took = currentTime; isRecording = false; Remote.call("recorder", ["do": "stop"]) { [weak self] d in if let self { self.delegate?.audioRecorderDidFinishRecording(self, successfully: d["ok"] as? Bool ?? true) } } }
    @discardableResult public func deleteRecording() -> Bool { try? FileManager.default.removeItem(at: url); return true }
    public func updateMeters() {}
    public func averagePower(forChannel: Int) -> Float { power }
    public func peakPower(forChannel: Int) -> Float { power }
}
public final class AVAudioApplication: @unchecked Sendable { public static let shared = AVAudioApplication(); public enum Permission { case undetermined, denied, granted }; public var recordPermission: Permission { switch SwiftUI.Host.fact("mic", "") { case "1": .granted; case "0": .denied; default: .undetermined } }; public static func requestRecordPermission() async -> Bool { await Remote.ask("permission", ["what": "mic"])["ok"] as? Bool ?? false } }
/// (Android sorts out who's playing by itself; what's kept is what the app last asked for)
public final class AVAudioSession: @unchecked Sendable {
    static let one = AVAudioSession(); public static func sharedInstance() -> AVAudioSession { one }
    public struct Category: Equatable, Sendable { let n: Int; public static let ambient = Category(n: 0), playback = Category(n: 1), playAndRecord = Category(n: 2), record = Category(n: 3), soloAmbient = Category(n: 4) }
    public enum Mode: Sendable { case `default`, spokenAudio, moviePlayback, voiceChat, measurement }
    public struct CategoryOptions: OptionSet, Sendable { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue }; public static let mixWithOthers = CategoryOptions(rawValue: 1), duckOthers = CategoryOptions(rawValue: 2), defaultToSpeaker = CategoryOptions(rawValue: 4), allowBluetooth = CategoryOptions(rawValue: 8), allowBluetoothA2DP = CategoryOptions(rawValue: 16), allowBluetoothHFP = CategoryOptions(rawValue: 32) }
    public struct SetActiveOptions: OptionSet, Sendable { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue }; public static let notifyOthersOnDeactivation = SetActiveOptions(rawValue: 1) }
    public private(set) var category = Category.ambient; public private(set) var mode = Mode.default; public private(set) var categoryOptions: CategoryOptions = []; public var isOtherAudioPlaying: Bool { SwiftUI.Host.fact("other-audio", "") == "1" }; public var secondaryAudioShouldBeSilencedHint: Bool { isOtherAudioPlaying }; public var sampleRate = 44100.0
    public func setCategory(_ c: Category, mode: Mode = .default, options: CategoryOptions = []) throws { category = c; self.mode = mode; categoryOptions = options }
    public func setActive(_ on: Bool, options: SetActiveOptions = []) throws {}
    public static let interruptionNotification = Notification.Name("audio-interruption"), routeChangeNotification = Notification.Name("audio-route"), mediaServicesWereResetNotification = Notification.Name("audio-reset")
}
public enum AVAudioQuality: Int { case min = 0, low = 32, medium = 64, high = 96, max = 127 }
public struct AVFileType { public let rawValue: String; public static let m4a = AVFileType(rawValue: "m4a"), mp3 = AVFileType(rawValue: "mp3"), wav = AVFileType(rawValue: "wav") }
public let AVFormatIDKey = "format", AVSampleRateKey = "rate", AVNumberOfChannelsKey = "channels", AVEncoderBitRateKey = "bits", AVEncoderAudioQualityKey = "quality", kAudioFormatMPEG4AAC: UInt32 = 1

/* made-up sounds: a function that fills a buffer (Chiptune.swift) */
public typealias OSStatus = Int32
public let noErr: OSStatus = 0
public typealias AVAudioFrameCount = UInt32
public final class AVAudioFormat { public let sampleRate: Double, channelCount: UInt32; public init?(standardFormatWithSampleRate r: Double, channels c: UInt32) { sampleRate = r; channelCount = c } }
public struct AudioBuffer { public var mNumberChannels: UInt32 = 1, mDataByteSize: UInt32 = 0, mData: UnsafeMutableRawPointer? }
public struct AudioBufferList { public var mNumberBuffers: UInt32 = 1, mBuffers = AudioBuffer() }
public struct UnsafeMutableAudioBufferListPointer: RandomAccessCollection { let p: UnsafeMutablePointer<AudioBufferList>; public init(_ p: UnsafeMutablePointer<AudioBufferList>) { self.p = p }; public var startIndex: Int { 0 }; public var endIndex: Int { 1 }; public var count: Int { 1 }; public subscript(_ i: Int) -> AudioBuffer { get { p.pointee.mBuffers } nonmutating set { p.pointee.mBuffers = newValue } } }
open class AVAudioNode { public init() {}; public func inputFormat(forBus: Int) -> AVAudioFormat { AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)! }; public func outputFormat(forBus: Int) -> AVAudioFormat { inputFormat(forBus: 0) } }
public final class AVAudioMixerNode: AVAudioNode { public var outputVolume: Float = 1 }
public final class AVAudioSourceNode: AVAudioNode { public typealias Fill = (UnsafeMutablePointer<Bool>, UnsafePointer<Int>, AVAudioFrameCount, UnsafeMutablePointer<AudioBufferList>) -> OSStatus; let fill: Fill; public init(format: AVAudioFormat, renderBlock: @escaping Fill) { fill = renderBlock } }
public final class AVAudioEngine: @unchecked Sendable {
    nonisolated(unsafe) static var sources: [AVAudioSourceNode] = []; static let lock = NSLock()
    public init() {}; public let outputNode = AVAudioNode(), mainMixerNode = AVAudioMixerNode(); public private(set) var isRunning = false; private var mine: [AVAudioSourceNode] = []
    public func attach(_ n: AVAudioNode) { if let s = n as? AVAudioSourceNode { mine.append(s) } }; public func detach(_ n: AVAudioNode) { mine.removeAll { $0 === n } }
    public func connect(_ a: AVAudioNode, to b: AVAudioNode, format: AVAudioFormat?) {}; public func prepare() {}
    public func start() throws { isRunning = true; AVAudioEngine.lock.lock(); for m in mine where !AVAudioEngine.sources.contains(where: { $0 === m }) { AVAudioEngine.sources.append(m) }; AVAudioEngine.lock.unlock(); onMain { SwiftUI.Host.shared.ask("synth", "1") } }
    public func pause() { stop() }
    public func stop() { isRunning = false; AVAudioEngine.lock.lock(); AVAudioEngine.sources.removeAll { m in mine.contains { $0 === m } }; let none = AVAudioEngine.sources.isEmpty; AVAudioEngine.lock.unlock(); if none { onMain { SwiftUI.Host.shared.ask("synth", "0") } } }
    /// (from Android's sound thread)
    public static func fill(_ out: UnsafeMutablePointer<Float>, _ n: Int) {
        for i in 0..<n { out[i] = 0 }
        lock.lock(); let s = sources; lock.unlock()
        let tmp = UnsafeMutablePointer<Float>.allocate(capacity: n); defer { tmp.deallocate() }
        for m in s { for i in 0..<n { tmp[i] = 0 }; var l = AudioBufferList(); l.mBuffers = AudioBuffer(mNumberChannels: 1, mDataByteSize: UInt32(n * 4), mData: UnsafeMutableRawPointer(tmp)); var quiet = false, t = 0; if m.fill(&quiet, &t, UInt32(n), &l) == noErr, !quiet { for i in 0..<n { out[i] += tmp[i] } } }
        for i in 0..<n { out[i] = max(-1, min(1, out[i])) }
    }
}

/* ---------- photos, places, calls ---------- */

public struct PhotosPickerItem: Equatable { let path: String; public func loadTransferable<T>(type: T.Type) async throws -> T? { try Data(contentsOf: URL(fileURLWithPath: path)) as? T } }
public struct PHPickerFilter { public static let images = PHPickerFilter() }
public struct PhotosPicker<L: View>: View { let b: Binding<PhotosPickerItem?>, l: L; public init(selection: Binding<PhotosPickerItem?>, matching: PHPickerFilter? = nil, @ViewBuilder label: () -> L) { b = selection; l = label() }; public var body: some View { Button { Pick.ask(b) } label: { l } } }
@MainActor enum Pick { static func ask(_ b: Binding<PhotosPickerItem?>) { Remote.call("photo", [:]) { d in if let p = d["path"] as? String { b.wrappedValue = PhotosPickerItem(path: p) } } } }
public extension View { func photosPicker(isPresented p: Binding<Bool>, selection b: Binding<PhotosPickerItem?>, matching: PHPickerFilter? = nil) -> some View { onChange(of: p.wrappedValue) { _, on in if on { p.wrappedValue = false; Pick.ask(b) } } } }

public struct CLLocationCoordinate2D { public var latitude: Double, longitude: Double; public init(latitude: Double, longitude: Double) { self.latitude = latitude; self.longitude = longitude } }
public final class CLLocation { public let coordinate: CLLocationCoordinate2D; public init(latitude: Double, longitude: Double) { coordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude) } }
public enum CLAuthorizationStatus { case notDetermined, restricted, denied, authorizedAlways, authorizedWhenInUse }
public let kCLLocationAccuracyReduced = 3000.0
@MainActor @preconcurrency public protocol CLLocationManagerDelegate: AnyObject { func locationManager(_ m: CLLocationManager, didUpdateLocations l: [CLLocation]); func locationManager(_ m: CLLocationManager, didFailWithError e: Error); func locationManagerDidChangeAuthorization(_ m: CLLocationManager) }
public extension CLLocationManagerDelegate { func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {} }
public struct CLError: Error { public enum Code { case denied, locationUnknown }; public let code: Code; public static let denied = Code.denied, locationUnknown = Code.locationUnknown }
@MainActor @preconcurrency public final class CLLocationManager { public init() {}; public weak var delegate: (any CLLocationManagerDelegate)?; public var desiredAccuracy = 0.0
    public var authorizationStatus: CLAuthorizationStatus { switch SwiftUI.Host.fact("place", "") { case "1": .authorizedWhenInUse; case "0": .denied; default: .notDetermined } }
    public func requestWhenInUseAuthorization() { Remote.call("permission", ["what": "place"]) { [weak self] _ in if let self { self.delegate?.locationManagerDidChangeAuthorization(self) } } }
    public func requestLocation() { Remote.call("place", [:]) { [weak self] d in guard let self else { return }; if let a = d["lat"] as? Double, let o = d["lon"] as? Double { self.delegate?.locationManager(self, didUpdateLocations: [CLLocation(latitude: a, longitude: o)]) } else { self.delegate?.locationManager(self, didFailWithError: CLError(code: .locationUnknown)) } } } }

@MainActor @preconcurrency public final class CXCall { public var hasConnected = true, hasEnded = false }
@MainActor @preconcurrency public protocol CXCallObserverDelegate: AnyObject { func callObserver(_ o: CXCallObserver, callChanged c: CXCall) }
/// (Android has no floating call window to make room for in the same place, so there's never a call here)
@MainActor @preconcurrency public final class CXCallObserver { public init() {}; public var calls: [CXCall] = []; public func setDelegate(_ d: (any CXCallObserverDelegate)?, queue: DispatchQueue?) {} }

/* ---------- objects that say when they've changed (Combine) ---------- */

@MainActor public final class ObservableObjectPublisher { var ears: [() -> Void] = []; public func add(_ f: @escaping () -> Void) { ears.append(f) }; public func send() { for f in ears { f() } } }
public protocol ObservableObject: AnyObject {}
@MainActor private var publishers: [ObjectIdentifier: (Weakly, ObservableObjectPublisher)] = [:]
final class Weakly { weak var o: AnyObject?; init(_ o: AnyObject) { self.o = o } }
public extension ObservableObject { @MainActor var objectWillChange: ObservableObjectPublisher { let k = ObjectIdentifier(self); if let p = publishers[k], p.0.o === self { return p.1 }; let p = ObservableObjectPublisher(); publishers[k] = (Weakly(self), p); return p } }
@propertyWrapper public struct Published<V> { var v: V; public init(wrappedValue: V) { v = wrappedValue }
    @available(*, unavailable) public var wrappedValue: V { get { fatalError() } set { fatalError() } }
    public static subscript<O: ObservableObject>(_enclosingInstance o: O, wrapped w: ReferenceWritableKeyPath<O, V>, storage s: ReferenceWritableKeyPath<O, Self>) -> V { get { o[keyPath: s].v } set { o[keyPath: s].v = newValue; nonisolated(unsafe) let o = o; onMain { o.objectWillChange.send() } } } }

/// a sound file that's really one
public struct AVAudioFile { public init(forReading u: URL) throws { let n = (try FileManager.default.attributesOfItem(atPath: u.path)[.size] as? NSNumber)?.intValue ?? 0; if n < 2000 { throw CocoaError(.fileReadCorruptFile) } } }
