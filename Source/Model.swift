import AppKit
import SwiftUI
import Combine
import CryptoKit
import IOKit.pwr_mgt
import UniformTypeIdentifiers

struct Track: Equatable {
    var title = "Nothing playing"; var artist = "Open Spotify or Music to begin"; var album = ""
    var duration = 0.0; var position = 0.0; var playing = false; var app = ""; var art = ""
    var identifier = ""
    var key: String {
        let fields = [app, identifier, artist, title, album, String(Int(min(31_536_000,max(0, duration.isFinite ? duration : 0)).rounded()))]
        return String(data: try! JSONEncoder().encode(fields), encoding: .utf8)!
    }
    var songKey: String { key }
}

@MainActor final class Studio: ObservableObject {
    static let shared = Studio()
    @Published var selectedTab = "Lighting"
    let defaults: UserDefaults
    let cacheOverride: URL?
    var isRestoring = true
    @Published var horizontal = 0.5 { didSet { save() } }
    @Published var energySaving = true { didSet { save() } }
    @Published var respectReduceMotion = true { didSet { save() } }
    @Published var paletteStyle = "Vivid" { didSet { save(); extractPalette() } }
    @Published var hideDock = false { didSet { save(); if !isRestoring { applyDockPolicy() } } }
    @Published var hideFullScreen = false { didSet { save() } }
    @Published var excludedApps = "" { didSet { save() } }
    @Published var audioSource = "Music player" { didSet { save(); scheduleAudioReconcile() } }
    @Published var audioResponse = "Loudness" { didSet { save() } }
    @Published var sensitivity = 1.0 { didSet { save() } }
    @Published var interactiveCard = false { didSet { save() } }
    @Published var horizontalMargin = 4.0 { didSet { save() } }
    @Published var cornerRadius = 16.0 { didSet { save() } }
    @Published var pauseShortcut = "Command Shift L" { didSet { save(); if !isRestoring { shortcutsChanged?() } } }
    @Published var profiles: [String: ScreenProfile] = [:] { didSet { save() } }
    @Published var setupComplete = false { didSet { save() } }
    @Published var presentationMode = false { didSet { scheduleAudioReconcile(); updateSleep() } }
    @Published var automaticQuiet = false
    @Published var editLayout = false
    @Published var systemSleeping = false
    @Published var reduceMotion = false
    @Published var lowPower = false
    @Published var onBattery = false
    var powerCheckedAt = Date.distantPast
    @Published var statusMessage = ""
    @Published var shortcutStatus = ""
    @Published var loginEnabled = false
    @Published var cacheSummary = ""
    @Published var scenes: [SavedScene] = []
    @Published var searchTitle = ""
    @Published var searchArtist = ""
    @Published var searchResults: [LyricsRecord] = []
    @Published var profileSelection = ""
    @Published var searching = false
    @Published var searchStatus = ""
    @Published var automationDenied = false
    @Published var audioRequested = false { didSet { if !isRestoring { defaults.set(audioRequested,forKey:"audioRequested") }; scheduleAudioReconcile() } }
    var songOffsets: [String:Double] = [:]
    var shortcutsChanged: (() -> Void)?
    var audioTask: Task<Void,Never>?
    var searchTask: Task<Void,Never>?
    var currentAudioTarget: String?
    var previousAudioLevel = 0.0
    var audioRetry = Date.distantPast
    var initializedServices = false
    var trackChangedAt = Date()
    var lyricChoices: [String:LyricsRecord] = [:]
    @Published var enabled = UserDefaults.standard.object(forKey: "enabled") as? Bool ?? true { didSet { save() } }
    @Published var lights = UserDefaults.standard.object(forKey: "lights") as? Bool ?? true { didSet { save() } }
    @Published var lyrics = UserDefaults.standard.object(forKey: "lyrics") as? Bool ?? true { didSet { save() } }
    @Published var card = UserDefaults.standard.object(forKey: "card") as? Bool ?? true { didSet { save() } }
    @Published var autoColor = UserDefaults.standard.object(forKey: "autoColor") as? Bool ?? true { didSet { save(); extractPalette() } }
    @Published var motion = UserDefaults.standard.object(forKey: "motion") as? String ?? "Flow" { didSet { save() } }
    @Published var discoSpeed = UserDefaults.standard.object(forKey: "discoSpeed") as? Double ?? 1.0 { didSet { save() } }
    @Published var style = UserDefaults.standard.object(forKey: "style") as? String ?? "Karaoke" { didSet { save() } }
    @Published var thickness = UserDefaults.standard.object(forKey: "thickness") as? Double ?? 8 { didSet { save() } }
    @Published var glow = UserDefaults.standard.object(forKey: "glow") as? Double ?? 56 { didSet { save() } }
    @Published var brightness = UserDefaults.standard.object(forKey: "brightness") as? Double ?? 1.0 { didSet { save() } }
    @Published var fontSize = UserDefaults.standard.object(forKey: "fontSize") as? Double ?? 38 { didSet { save() } }
    @Published var vertical = UserDefaults.standard.object(forKey: "vertical") as? Double ?? 0.53 { didSet { save() } }
    @Published var lyricOffset = 0.0 { didSet { if !isRestoring { songOffsets[track.songKey] = lyricOffset; save() } } }
    @Published var display = UserDefaults.standard.string(forKey: "display") ?? "All displays" { didSet { save() } }
    @Published var keepAwake = UserDefaults.standard.bool(forKey: "keepAwake") { didSet { save(); updateSleep() } }
    @Published var primary = Color(red: 0.57, green: 0.42, blue: 1) { didSet { saveColors() } }
    @Published var secondary = Color(red: 0.16, green: 0.8, blue: 0.83) { didSet { saveColors() } }
    @Published var lyricColor = Color.white { didSet { saveColors() } }
    @Published var highlight = Color(red: 0.73, green: 0.9, blue: 1) { didSet { saveColors() } }
    @Published var artPrimary = Color.purple
    @Published var artSecondary = Color.cyan
    @Published var track = Track()
    @Published var artwork: NSImage?
    @Published var lines: [LyricLine] = []
    @Published var plainLyrics = ""
    @Published var lyricProvider = ""
    @Published var lyricsLoading = false
    @Published var autoReadPlain = UserDefaults.standard.object(forKey: "autoReadPlain") as? Bool ?? true { didSet { save() } }
    @Published var plainPage = 0
    @Published var lyricStatus = "Waiting for music"
    @Published var connection = "Waiting for Spotify or Music"
    @Published var audioStatus = "Audio capture is off"
    @Published var audioActive = false
    @Published var audioBusy = false
    var level: Double { AudioEnvelope.shared.level }
    @Published var demo = false
    @Published var locked = false
    var timer: Timer?
    var polling = false
    var nextPlayerPoll = Date.distantPast
    var task: Task<Void, Never>?
    var artworkTask: Task<Void, Never>?
    var paletteTask: Task<Void,Never>?
    var noticeTask: Task<Void,Never>?
    var anchor = Date()
    var anchorPosition = 0.0
    var demoStart = Date()
    var assertion: IOPMAssertionID = 0
    let meter = AudioMeter()
    // NSAppleScript is a main-thread-only Foundation API.
    let scriptQueue = DispatchQueue.main
    let lyricsClient: LyricsClient
    var nextRetry = Date.distantFuture
    var failureCount = 0
    var lookupGeneration = UUID()
    var plainPages: [String] {
        let rows = plainLyrics.components(separatedBy: .newlines).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        return stride(from: 0, to: rows.count, by: 4).map { rows[$0..<min(rows.count, $0 + 4)].joined(separator: "\n") }
    }
    var readingPage: Int { min(max(0, autoReadPlain ? Int((position / max(1, track.duration)) * Double(plainPages.count)) : plainPage), max(0, plainPages.count - 1)) }
    var colorA: Color { autoColor && artwork != nil ? artPrimary : primary }
    var colorB: Color { autoColor && artwork != nil ? artSecondary : secondary }
    var position: Double {
        if demo { return Date().timeIntervalSince(demoStart).truncatingRemainder(dividingBy: 32) }
        return min(track.duration > 0 ? track.duration : .greatestFiniteMagnitude, max(0, anchorPosition + (track.playing ? Date().timeIntervalSince(anchor) : 0)))
    }
    var activeIndex: Int? {
        let time = position + lyricOffset
        guard let i = LyricsParser.index(at:time,in:lines), lines[i].end.map({time < $0}) ?? true else { return nil }
        return i
    }
    var shouldShow: Bool { enabled && !locked && !systemSleeping && !presentationMode && !automaticQuiet }
    var animationInterval: Double { energySaving || lowPower || onBattery ? 1.0 / 15 : 1.0 / 30 }
    var effectiveMotion: String { respectReduceMotion && reduceMotion ? "Still" : motion }
    var needsFrames: Bool { shouldShow && ((lights && effectiveMotion != "Still") || (track.playing && ((lyrics && !lines.isEmpty) || (lyrics && autoReadPlain && !plainLyrics.isEmpty) || card)) || demo) }
    var cacheURL: URL {
        let url = cacheOverride ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Auralis/Lyrics", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
    func lyricURL(for key: String) -> URL {
        let digest = SHA256.hash(data: Data(key.utf8)).map { String(format: "%02x", $0) }.joined()
        return cacheURL.appendingPathComponent(digest + ".lrc")
    }
    init(defaults: UserDefaults = .standard, client: LyricsClient = LyricsClient(), cacheDirectory: URL? = nil) {
        self.defaults = defaults; self.lyricsClient = client; self.cacheOverride = cacheDirectory
        var restored = PreferenceSnapshot.load(from:defaults)
        if defaults.integer(forKey:"lyricsLayoutVersion") < 1 {
            restored.style = "Karaoke"; restored.discoSpeed = max(2,restored.discoSpeed)
            restored.write(to:defaults); defaults.set(1,forKey:"lyricsLayoutVersion")
        }
        restore(restored)
        audioRequested = defaults.bool(forKey:"audioRequested")
        scenes = defaults.data(forKey:"scenes.v2").flatMap { try? JSONDecoder().decode([SavedScene].self,from:$0) } ?? []
        lyricChoices = defaults.data(forKey:"lyricChoices.v2").flatMap { try? JSONDecoder().decode([String:LyricsRecord].self,from:$0) } ?? [:]
        selectedTab = setupComplete ? "Lighting" : "Setup"
        meter.onLevel = { value in AudioEnvelope.shared.level = value }
        meter.onRhythm = { frame in AudioEnvelope.shared.rhythm = frame }
        meter.onError = { [weak self] message in
            guard let self else { return }
            self.audioActive = false; self.currentAudioTarget = nil; self.audioStatus = message
            if self.audioRequested { self.audioRetry = Date().addingTimeInterval(15) }
        }
        isRestoring = false
    }
    func start() {
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 0.7, repeats: true) { [weak self] _ in Task { @MainActor in self?.poll() } }
        initializedServices = true; refreshSystemState(); refreshLogin(); refreshCache(); poll()
    }
    func save() {
        guard !isRestoring else { return }
        snapshot().write(to:defaults)
        scheduleAudioReconcile()
    }
    func saveColors() { save() }
    func poll() {
        refreshSystemState(); reconcileIfNeeded()
        if !demo, !track.app.isEmpty, !lyricsLoading, Date() >= nextRetry { loadLyrics() }
        guard !demo, !polling, Date() >= nextPlayerPoll else { return }; polling = true
        let running = NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier)
        let apps = [("com.spotify.client", "Spotify"), ("com.apple.Music", "Music")].filter { running.contains($0.0) }
        guard !apps.isEmpty else { polling = false; nextPlayerPoll = Date().addingTimeInterval(3); setTrack(Track()); if connection != "Open Spotify or Music to connect" { connection = "Open Spotify or Music to connect" }; return }
        let currentPlayer = track.app
        let frontmostID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        let frontmostPlayer = frontmostID == "com.spotify.client" ? "Spotify" : frontmostID == "com.apple.Music" ? "Music" : nil
        scriptQueue.async {
            var candidates: [Track] = []; var errors: [String] = []
            for (identifier, name) in apps {
                let source = """
                tell application id "\(identifier)"
                    if player state is stopped then return "stopped"
                    set t to current track
                    set artURL to ""
                    \(name == "Spotify" ? "try\nset artURL to artwork url of t\nend try" : "")
                    set trackID to ""
                    try
                        set trackID to \(name == "Spotify" ? "id of t" : "persistent ID of t")
                    end try
                    return {name of t, artist of t, album of t, duration of t, player position, (player state is playing), artURL, trackID}
                end tell
                """
                var error: NSDictionary?
                let result = NSAppleScript(source: "with timeout of 2 seconds\n" + source + "\nend timeout")?.executeAndReturnError(&error)
                if let error { errors.append("\(name): \(error[NSAppleScript.errorMessage] ?? "Automation permission needed")"); continue }
                guard let r = result, r.numberOfItems == 8 else { continue }
                let track = Track(title: r.atIndex(1)?.stringValue ?? "Unknown", artist: r.atIndex(2)?.stringValue ?? "", album: r.atIndex(3)?.stringValue ?? "", duration: (r.atIndex(4)?.doubleValue ?? 0) / (name == "Spotify" ? 1000 : 1), position: r.atIndex(5)?.doubleValue ?? 0, playing: r.atIndex(6)?.booleanValue ?? false, app: name, art: r.atIndex(7)?.stringValue ?? "", identifier: r.atIndex(8)?.stringValue ?? "")
                candidates.append(track)
            }
            let chosen = PlayerSelection.choose(candidates,current:currentPlayer,frontmost:frontmostPlayer)
            DispatchQueue.main.async {
                self.polling = false
                self.nextPlayerPoll = Date().addingTimeInterval(chosen?.playing == true ? 0.7 : 2)
                guard !self.demo else { return }
                if let chosen { if self.automationDenied { self.automationDenied = false }; self.setTrack(chosen); let status = "Connected to \(chosen.app)"; if self.connection != status { self.connection = status } }
                else { if self.automationDenied != !errors.isEmpty { self.automationDenied = !errors.isEmpty }; self.setTrack(Track()); let status = errors.first ?? "No active track"; if self.connection != status { self.connection = status } }
            }
        }
    }
    func setTrack(_ incoming: Track, fetch: Bool = true) {
        var new = incoming
        new.duration = new.duration.isFinite ? min(31_536_000,max(0,new.duration)) : 0
        new.position = new.position.isFinite ? min(31_536_000,max(0,new.position)) : 0
        let changed = new.key != track.key
        if track != new { track = new }; anchorPosition = new.position; anchor = Date()
        if changed {
            lookupGeneration = UUID(); trackChangedAt = Date()
            noticeTask?.cancel(); noticeTask = Task { [weak self] in try? await Task.sleep(nanoseconds:6_000_000_000); if !Task.isCancelled { self?.objectWillChange.send() } }
            isRestoring = true; lyricOffset = songOffsets[new.songKey] ?? 0; isRestoring = false
            searchTitle = new.title; searchArtist = new.artist; searchResults = []
            task?.cancel(); artworkTask?.cancel(); paletteTask?.cancel(); lines = []; plainLyrics = ""; lyricProvider = ""; plainPage = 0; lyricsLoading = false; artwork = nil; failureCount = 0; nextRetry = .distantFuture
            if new.app.isEmpty { lyricStatus = "Waiting for music" }
            else if fetch { loadLyrics(); loadArtwork(new) }
        }
        updateSleep(); scheduleAudioReconcile()
    }
    func command(_ action: String) {
        guard !demo, ["playpause", "next track", "previous track"].contains(action), !track.app.isEmpty else { return }
        let app = track.app
        scriptQueue.async { var error: NSDictionary?; _ = NSAppleScript(source: "tell application \"\(app)\" to \(action)")?.executeAndReturnError(&error) }
    }
    func loadLyrics(force: Bool = false) {
        guard !track.app.isEmpty, !demo else { return }
        task?.cancel()
        let key = track.key
        let generation = UUID(); lookupGeneration = generation
        let cache = lyricURL(for: key).deletingPathExtension().appendingPathExtension("json")
        if !force {
            if let chosen = lyricChoices[key] { applyLyrics(LyricsClient.convert(chosen), cached:true); nextRetry = .distantFuture; lyricsLoading = false; return }
            let manual = lyricURL(for:key).deletingPathExtension().appendingPathExtension("manual.json")
            if let data = try? Data(contentsOf:manual), let imported = try? JSONDecoder().decode(LyricsResult.self,from:data) { applyLyrics(imported,cached:true); nextRetry = .distantFuture; lyricsLoading = false; return }
            let currentLRC = lyricURL(for:key)
            let legacyLRC = lyricURL(for:"\(track.artist)|\(track.title)|\(track.album)")
            let savedLRC = FileManager.default.fileExists(atPath:currentLRC.path) ? currentLRC : legacyLRC
            if let text = try? String(contentsOf:savedLRC,encoding:.utf8) {
                let parsed = LyricsParser.parse(text)
                if !parsed.isEmpty { lines = parsed; plainLyrics = ""; lyricProvider = "Saved LRC"; lyricsLoading = false; setLyricStatus(cached: true); nextRetry = .distantFuture; return }
            }
            if let data = try? Data(contentsOf: cache), let cached = try? JSONDecoder().decode(LyricsResult.self, from: data), cached.hasContent {
                applyLyrics(cached, cached: true)
                let lifetime: Double = cached.lines.isEmpty ? 600 : 7 * 86400
                if Date().timeIntervalSince(cached.fetchedAt) < lifetime { nextRetry = cached.fetchedAt.addingTimeInterval(lifetime); return }
            }
        }
        lyricsLoading = true
        if lines.isEmpty && plainLyrics.isEmpty { lyricStatus = "Finding lyrics online…" }
        nextRetry = .distantFuture
        let query = LyricQuery(title: track.title, artist: track.artist, album: track.album, duration: track.duration)
        task = Task {
            do {
                let result = try await lyricsClient.fetch(query)
                try Task.checkCancellation()
                guard track.key == key, lookupGeneration == generation else { return }
                guard acceptLyrics(result,key:key,generation:generation) else { return }
                failureCount = 0
                nextRetry = Date().addingTimeInterval(result.lines.isEmpty && !result.instrumental ? 600 : 7 * 86400)
                if let data = try? JSONEncoder().encode(result) { try? data.write(to: cache, options: .atomic) }
            } catch {
                guard !Task.isCancelled, track.key == key, lookupGeneration == generation else { return }
                failureCount += 1
                let delay = min(600.0, 30 * pow(2, Double(min(failureCount - 1, 4))))
                nextRetry = Date().addingTimeInterval(delay)
                if case LyricsFailure.busy(let until) = error { nextRetry = max(nextRetry, until) }
                if lines.isEmpty && plainLyrics.isEmpty { lyricStatus = error.localizedDescription + " · Retrying automatically" }
            }
            if lookupGeneration == generation { lyricsLoading = false }
        }
    }
    func acceptLyrics(_ result: LyricsResult, key: String, generation: UUID) -> Bool {
        guard track.key == key, lookupGeneration == generation else { return false }
        applyLyrics(result,cached:false); return true
    }
    func applyLyrics(_ result: LyricsResult, cached: Bool) {
        lines = result.lines; plainLyrics = result.lines.isEmpty ? result.plain : ""; lyricProvider = result.source; plainPage = 0
        if result.instrumental { lyricStatus = "Instrumental · No sung lyrics" }
        else if !lines.isEmpty {
            let kind = lines.contains { !$0.words.isEmpty } ? "Word-synced" : "Line-synced"
            lyricStatus = "\(kind) lyrics · \(result.source)" + (cached ? " · Cached" : " · Online")
        } else { lyricStatus = "Lyrics found · \(result.source) · Untimed reading mode" + (cached ? " · Cached" : "") }
    }
    func vividPreset() { paletteStyle = "Vivid"; brightness = 1; thickness = 8; glow = 56; lights = true; enabled = true; if motion != "Disco" { motion = "Flow" } }
    func setLyricStatus(cached: Bool) {
        let kind = lines.contains { !$0.words.isEmpty } ? "Word-synced lyrics" : "Line-synced lyrics"
        lyricStatus = lines.isEmpty ? "No timed lyrics found" : kind + (cached ? " · Saved locally" : " · LRCLIB")
    }
    func importLyrics() {
        guard !track.app.isEmpty || demo else { lyricStatus = "Play a song before importing its lyrics"; return }
        let panel = NSOpenPanel(); panel.allowedContentTypes = [UTType(filenameExtension:"lrc") ?? .plainText,UTType(filenameExtension:"yaml") ?? .plainText,.plainText]; panel.message = "Choose enhanced LRC or Lyricsfile YAML for the current song."
        if panel.runModal() == .OK, let url = panel.url {
            do {
                guard (try url.resourceValues(forKeys:[.fileSizeKey]).fileSize ?? 0) <= 2_000_000 else { lyricStatus = "Lyric files must be smaller than 2 MB"; return }
                let text = try String(contentsOf: url, encoding: .utf8)
                let structured = LyricsfileReader.read(text)
                let parsed = structured?.lines ?? LyricsParser.parse(text)
                guard !parsed.isEmpty else { lyricStatus = "No valid timestamps found in that file"; return }
                task?.cancel(); lookupGeneration = UUID(); lyricsLoading = false; nextRetry = .distantFuture; lines = parsed; plainLyrics = ""; lyricProvider = "Imported LRC"
                if !demo {
                    let imported = LyricsResult(lines:parsed,plain:structured?.plain ?? "",source:"Imported lyrics",instrumental:false,fetchedAt:Date())
                    try JSONEncoder().encode(imported).write(to:lyricURL(for:track.key).deletingPathExtension().appendingPathExtension("manual.json"),options:.atomic)
                }
                setLyricStatus(cached: true)
            } catch { lyricStatus = "Import failed: \(error.localizedDescription)" }
        }
    }
    func loadArtwork(_ new: Track) {
        if new.app == "Spotify", let url = URL(string: new.art), url.scheme == "https" {
            artworkTask = Task {
                var request = URLRequest(url: url); request.timeoutInterval = 12
                guard let (data, _) = try? await URLSession.shared.data(for: request), !Task.isCancelled, track.key == new.key, let image = NSImage(data: data) else { return }
                artwork = image; extractPalette()
            }
        } else if new.app == "Music" {
            let key = new.key
            scriptQueue.async {
                var error: NSDictionary?
                let script = "tell application id \"com.apple.Music\"\ntry\nreturn raw data of artwork 1 of current track\nend try\nend tell"
                let result = NSAppleScript(source: "with timeout of 2 seconds\n" + script + "\nend timeout")?.executeAndReturnError(&error)
                let data = result?.data
                DispatchQueue.main.async {
                    guard self.track.key == key, let data, let image = NSImage(data: data) else { return }
                    self.artwork = image; self.extractPalette()
                }
            }
        }
    }
    func extractPalette() {
        paletteTask?.cancel()
        guard !isRestoring, let image = artwork, let (a,b) = ArtworkPalette.colors(image,vivid:paletteStyle == "Vivid") else { return }
        let fromA = NSColor(artPrimary).usingColorSpace(.deviceRGB) ?? a
        let fromB = NSColor(artSecondary).usingColorSpace(.deviceRGB) ?? b
        if reduceMotion && respectReduceMotion { artPrimary = Color(nsColor:a); artSecondary = Color(nsColor:b); return }
        let key = track.key
        paletteTask = Task {
            for step in 1...20 {
                guard !Task.isCancelled, track.key == key else { return }
                let fraction = Double(step)/20
                func mix(_ old:NSColor,_ new:NSColor) -> Color {
                    Color(red:old.redComponent*(1-fraction)+new.redComponent*fraction,
                          green:old.greenComponent*(1-fraction)+new.greenComponent*fraction,
                          blue:old.blueComponent*(1-fraction)+new.blueComponent*fraction)
                }
                artPrimary = mix(fromA,a); artSecondary = mix(fromB,b)
                try? await Task.sleep(nanoseconds:50_000_000)
            }
        }
    }
    func toggleAudio() {
        audioRequested.toggle()
        if audioRequested && motion != "Disco" { motion = "Music" }
        scheduleAudioReconcile()
    }
    func toggleDemo() {
        demo.toggle(); task?.cancel(); artworkTask?.cancel(); lookupGeneration = UUID(); lyricsLoading = false; plainLyrics = ""; lyricProvider = ""; nextRetry = .distantFuture
        if demo {
            demoStart = Date(); track = Track(title: "A little light, a little music", artist: "Auralis · Preview", album: "Your desktop, in harmony", duration: 32, position: 0, playing: true, app: "Preview")
            artwork = nil; connection = "Preview mode · No music or audio needed"
            let phrases = ["Let the room fill up with light", "Every word finds its own moment", "The colors move along with you", "Your music, all in one place"]
            lines = phrases.enumerated().map { i, text in .init(time: Double(i * 8), text: text, words: text.split(separator: " ").enumerated().map { j, word in .init(time: Double(i * 8) + Double(j) * 0.72, text: String(word)) }) }
            lyricStatus = "Preview · Original sample text with sample timing"
        } else { track = Track(); lines = []; lyricStatus = "Waiting for music"; poll() }
        updateSleep()
    }
    func updateSleep() {
        let needed = keepAwake && shouldShow && track.playing && !demo && (lyrics || card)
        if needed && assertion == 0 { IOPMAssertionCreateWithName(kIOPMAssertionTypeNoDisplaySleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn), "Auralis is displaying music" as CFString, &assertion) }
        else if !needed && assertion != 0 { IOPMAssertionRelease(assertion); assertion = 0 }
    }
    func shutdown() { initializedServices = false; timer?.invalidate(); task?.cancel(); artworkTask?.cancel(); paletteTask?.cancel(); noticeTask?.cancel(); searchTask?.cancel(); audioTask?.cancel(); Task { await meter.stop() }; if assertion != 0 { IOPMAssertionRelease(assertion); assertion = 0 } }
}
