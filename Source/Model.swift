import AppKit
import SwiftUI
import Combine
import CryptoKit
import IOKit.pwr_mgt
import UniformTypeIdentifiers

struct Track: Equatable {
    var title = "Nothing playing"; var artist = "Open Spotify or Music to begin"; var album = ""
    var duration = 0.0; var position = 0.0; var playing = false; var app = ""; var art = ""
    var key: String { "\(artist)|\(title)|\(album)" }
}

@MainActor final class Studio: ObservableObject {
    static let shared = Studio()
    @Published var selectedTab = "Lighting"
    @Published var enabled = UserDefaults.standard.object(forKey: "enabled") as? Bool ?? true { didSet { save() } }
    @Published var lights = UserDefaults.standard.object(forKey: "lights") as? Bool ?? true { didSet { save() } }
    @Published var lyrics = UserDefaults.standard.object(forKey: "lyrics") as? Bool ?? true { didSet { save() } }
    @Published var card = UserDefaults.standard.object(forKey: "card") as? Bool ?? true { didSet { save() } }
    @Published var autoColor = UserDefaults.standard.object(forKey: "autoColor") as? Bool ?? true { didSet { save(); extractPalette() } }
    @Published var motion = UserDefaults.standard.object(forKey: "motion") as? String ?? "Flow" { didSet { save() } }
    @Published var discoSpeed = UserDefaults.standard.object(forKey: "discoSpeed") as? Double ?? 1.0 { didSet { save() } }
    @Published var style = UserDefaults.standard.object(forKey: "style") as? String ?? "Ship" { didSet { save() } }
    @Published var thickness = UserDefaults.standard.object(forKey: "thickness") as? Double ?? 8 { didSet { save() } }
    @Published var glow = UserDefaults.standard.object(forKey: "glow") as? Double ?? 56 { didSet { save() } }
    @Published var brightness = UserDefaults.standard.object(forKey: "brightness") as? Double ?? 1.0 { didSet { save() } }
    @Published var fontSize = UserDefaults.standard.object(forKey: "fontSize") as? Double ?? 38 { didSet { save() } }
    @Published var vertical = UserDefaults.standard.object(forKey: "vertical") as? Double ?? 0.53 { didSet { save() } }
    @Published var lyricOffset = UserDefaults.standard.object(forKey: "offset") as? Double ?? 0 { didSet { save() } }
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
    @Published var level = 0.0
    @Published var demo = false
    @Published var locked = false
    private var timer: Timer?
    private var polling = false
    private var task: Task<Void, Never>?
    private var artworkTask: Task<Void, Never>?
    private var anchor = Date()
    private var anchorPosition = 0.0
    private var demoStart = Date()
    private var assertion: IOPMAssertionID = 0
    private let meter = AudioMeter()
    private let scriptQueue = DispatchQueue(label: "Auralis.MusicControl")
    private let lyricsClient = LyricsClient()
    private var nextRetry = Date.distantFuture
    private var failureCount = 0
    private var lookupGeneration = UUID()
    var plainPages: [String] {
        let rows = plainLyrics.components(separatedBy: .newlines).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        return stride(from: 0, to: rows.count, by: 4).map { rows[$0..<min(rows.count, $0 + 4)].joined(separator: "\n") }
    }
    var readingPage: Int { min(max(0, autoReadPlain ? Int(position / 12) : plainPage), max(0, plainPages.count - 1)) }
    var colorA: Color { autoColor && artwork != nil ? artPrimary : primary }
    var colorB: Color { autoColor && artwork != nil ? artSecondary : secondary }
    var position: Double {
        if demo { return Date().timeIntervalSince(demoStart).truncatingRemainder(dividingBy: 32) }
        return min(track.duration > 0 ? track.duration : .greatestFiniteMagnitude, max(0, anchorPosition + (track.playing ? Date().timeIntervalSince(anchor) : 0)))
    }
    var activeIndex: Int? { LyricsParser.index(at: position + lyricOffset, in: lines) }
    var shouldShow: Bool { enabled && !locked }
    var cacheURL: URL {
        let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Auralis/Lyrics", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
    func lyricURL(for key: String) -> URL {
        let digest = SHA256.hash(data: Data(key.utf8)).map { String(format: "%02x", $0) }.joined()
        return cacheURL.appendingPathComponent(digest + ".lrc")
    }
    init() {
        // One-time upgrade: replace the muted 1.0 defaults with the requested vivid preset.
        if UserDefaults.standard.integer(forKey: "appearanceVersion") < 2 {
            thickness = 8; glow = 56; brightness = 1; motion = "Flow"
            UserDefaults.standard.set(2, forKey: "appearanceVersion"); save()
        }
        for key in ["primary", "secondary", "lyricColor", "highlight"] {
            if let values = UserDefaults.standard.array(forKey: key) as? [Double], values.count == 3 {
                let color = Color(red: values[0], green: values[1], blue: values[2])
                switch key { case "primary": primary = color; case "secondary": secondary = color; case "lyricColor": lyricColor = color; default: highlight = color }
            }
        }
        meter.onLevel = { [weak self] value in self?.level = value }
        meter.onError = { [weak self] message in self?.audioActive = false; self?.audioStatus = message }
    }
    func start() {
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 0.7, repeats: true) { [weak self] _ in Task { @MainActor in self?.poll() } }
        poll()
    }
    func save() {
        let values: [String: Any] = ["enabled": enabled, "lights": lights, "lyrics": lyrics, "card": card, "autoColor": autoColor, "motion": motion, "discoSpeed": discoSpeed, "style": style, "thickness": thickness, "glow": glow, "brightness": brightness, "fontSize": fontSize, "vertical": vertical, "offset": lyricOffset, "display": display, "keepAwake": keepAwake, "autoReadPlain": autoReadPlain]
        for (key, value) in values { UserDefaults.standard.set(value, forKey: key) }
    }
    private func saveColors() {
        for (key, value) in [("primary", primary), ("secondary", secondary), ("lyricColor", lyricColor), ("highlight", highlight)] {
            if let c = NSColor(value).usingColorSpace(.deviceRGB) { UserDefaults.standard.set([Double(c.redComponent), Double(c.greenComponent), Double(c.blueComponent)], forKey: key) }
        }
    }
    func poll() {
        if !demo, !track.app.isEmpty, !lyricsLoading, Date() >= nextRetry { loadLyrics() }
        guard !demo, !polling else { return }; polling = true
        let running = NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier)
        let apps = [("com.spotify.client", "Spotify"), ("com.apple.Music", "Music")].filter { running.contains($0.0) }
        guard !apps.isEmpty else { polling = false; setTrack(Track()); connection = "Open Spotify or Music to connect"; return }
        scriptQueue.async {
            var chosen: Track?; var errors: [String] = []
            for (identifier, name) in apps {
                let source = """
                tell application id "\(identifier)"
                    if player state is stopped then return "stopped"
                    set t to current track
                    set artURL to ""
                    \(name == "Spotify" ? "try\nset artURL to artwork url of t\nend try" : "")
                    return {name of t, artist of t, album of t, duration of t, player position, (player state is playing), artURL}
                end tell
                """
                var error: NSDictionary?
                let result = NSAppleScript(source: source)?.executeAndReturnError(&error)
                if let error { errors.append("\(name): \(error[NSAppleScript.errorMessage] ?? "Automation permission needed")"); continue }
                guard let r = result, r.numberOfItems == 7 else { continue }
                let track = Track(title: r.atIndex(1)?.stringValue ?? "Unknown", artist: r.atIndex(2)?.stringValue ?? "", album: r.atIndex(3)?.stringValue ?? "", duration: (r.atIndex(4)?.doubleValue ?? 0) / (name == "Spotify" ? 1000 : 1), position: r.atIndex(5)?.doubleValue ?? 0, playing: r.atIndex(6)?.booleanValue ?? false, app: name, art: r.atIndex(7)?.stringValue ?? "")
                if chosen == nil || track.playing { chosen = track }
                if track.playing { break }
            }
            DispatchQueue.main.async {
                self.polling = false
                guard !self.demo else { return }
                if let chosen { self.setTrack(chosen); self.connection = "Connected to \(chosen.app)" }
                else { self.setTrack(Track()); self.connection = errors.first ?? "No active track" }
            }
        }
    }
    private func setTrack(_ new: Track) {
        let changed = new.key != track.key
        track = new; anchorPosition = new.position; anchor = Date()
        if changed {
            task?.cancel(); artworkTask?.cancel(); lines = []; plainLyrics = ""; lyricProvider = ""; plainPage = 0; lyricsLoading = false; artwork = nil; failureCount = 0; nextRetry = .distantFuture
            if new.app.isEmpty { lyricStatus = "Waiting for music" }
            else { loadLyrics(); loadArtwork(new) }
        }
        updateSleep()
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
            if let text = try? String(contentsOf: lyricURL(for: key), encoding: .utf8) {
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
                applyLyrics(result, cached: false)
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
    private func applyLyrics(_ result: LyricsResult, cached: Bool) {
        lines = result.lines; plainLyrics = result.plain; lyricProvider = result.source; plainPage = 0
        if result.instrumental { lyricStatus = "Instrumental · No sung lyrics" }
        else if !lines.isEmpty {
            let kind = lines.contains { !$0.words.isEmpty } ? "Word-synced" : "Line-synced"
            lyricStatus = "\(kind) lyrics · \(result.source)" + (cached ? " · Cached" : " · Online")
        } else { lyricStatus = "Lyrics found · \(result.source) · Untimed reading mode" + (cached ? " · Cached" : "") }
    }
    func vividPreset() { brightness = 1; thickness = 8; glow = 56; lights = true; enabled = true; if motion != "Disco" { motion = "Flow" } }
    private func setLyricStatus(cached: Bool) {
        let kind = lines.contains { !$0.words.isEmpty } ? "Word-synced lyrics" : "Line-synced lyrics"
        lyricStatus = lines.isEmpty ? "No timed lyrics found" : kind + (cached ? " · Saved locally" : " · LRCLIB")
    }
    func importLyrics() {
        guard !track.app.isEmpty || demo else { lyricStatus = "Play a song before importing its lyrics"; return }
        let panel = NSOpenPanel(); panel.allowedContentTypes = [UTType(filenameExtension: "lrc") ?? .plainText, .plainText]; panel.message = "Choose line-timed or enhanced word-timed LRC for the current song."
        if panel.runModal() == .OK, let url = panel.url {
            do {
                let text = try String(contentsOf: url, encoding: .utf8)
                let parsed = LyricsParser.parse(text)
                guard !parsed.isEmpty else { lyricStatus = "No valid timestamps found in that file"; return }
                task?.cancel(); lookupGeneration = UUID(); lyricsLoading = false; nextRetry = .distantFuture; lines = parsed; plainLyrics = ""; lyricProvider = "Imported LRC"
                if !demo { try text.write(to: lyricURL(for: track.key), atomically: true, encoding: .utf8) }
                setLyricStatus(cached: true)
            } catch { lyricStatus = "Import failed: \(error.localizedDescription)" }
        }
    }
    private func loadArtwork(_ new: Track) {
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
                let result = NSAppleScript(source: script)?.executeAndReturnError(&error)
                let data = result?.data
                DispatchQueue.main.async {
                    guard self.track.key == key, let data, let image = NSImage(data: data) else { return }
                    self.artwork = image; self.extractPalette()
                }
            }
        }
    }
    private func extractPalette() {
        guard let image = artwork else { return }
        let small = NSImage(size: NSSize(width: 16, height: 16)); small.lockFocus(); image.draw(in: NSRect(x: 0, y: 0, width: 16, height: 16)); small.unlockFocus()
        guard let tiff = small.tiffRepresentation, let bitmap = NSBitmapImageRep(data: tiff) else { return }
        var candidates: [(NSColor, Double)] = []
        for y in 0..<bitmap.pixelsHigh { for x in 0..<bitmap.pixelsWide {
            if let color = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB), color.brightnessComponent > 0.12 {
                candidates.append((color, Double(color.saturationComponent * color.brightnessComponent)))
            }
        } }
        candidates.sort { $0.1 > $1.1 }
        guard let first = candidates.first?.0 else { return }
        let second = candidates.first { abs($0.0.hueComponent - first.hueComponent) > 0.16 && abs($0.0.hueComponent - first.hueComponent) < 0.84 }?.0 ?? NSColor(calibratedHue: (first.hueComponent + 0.18).truncatingRemainder(dividingBy: 1), saturation: 0.65, brightness: 1, alpha: 1)
        func neon(_ color: NSColor) -> Color {
            Color(nsColor: NSColor(calibratedHue: color.hueComponent, saturation: max(0.78, min(1, color.saturationComponent * 1.3)), brightness: 1, alpha: 1))
        }
        artPrimary = neon(first); artSecondary = neon(second)
    }
    func toggleAudio() {
        guard !audioBusy else { return }; audioBusy = true
        Task {
            defer { audioBusy = false }
            if audioActive { await meter.stop(); audioActive = false; audioStatus = "Audio capture is off" }
            else {
                do { try await meter.start(); audioActive = true; if motion != "Disco" { motion = "Music" }; audioStatus = "Listening to system audio · Never the microphone" }
                catch { audioStatus = "Audio permission needed: \(error.localizedDescription)" }
            }
        }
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
        let needed = keepAwake && enabled && track.playing && !demo && !locked
        if needed && assertion == 0 { IOPMAssertionCreateWithName(kIOPMAssertionTypeNoDisplaySleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn), "Auralis is displaying music" as CFString, &assertion) }
        else if !needed && assertion != 0 { IOPMAssertionRelease(assertion); assertion = 0 }
    }
    func shutdown() { timer?.invalidate(); task?.cancel(); artworkTask?.cancel(); if assertion != 0 { IOPMAssertionRelease(assertion); assertion = 0 } }
}
