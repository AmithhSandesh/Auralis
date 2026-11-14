import AppKit
import SwiftUI
import Foundation
import ServiceManagement
import IOKit.ps

@MainActor extension Studio {
    func snapshot() -> PreferenceSnapshot {
        var p = PreferenceSnapshot()
        p.enabled = enabled; p.lights = lights; p.lyrics = lyrics; p.card = card; p.autoColor = autoColor
        p.motion = motion; p.style = style; p.thickness = thickness; p.glow = glow; p.brightness = brightness
        p.fontSize = fontSize; p.vertical = vertical; p.horizontal = horizontal; p.discoSpeed = discoSpeed
        p.display = display; p.keepAwake = keepAwake; p.autoReadPlain = autoReadPlain
        p.energySaving = energySaving; p.respectReduceMotion = respectReduceMotion; p.paletteStyle = paletteStyle
        p.hideDock = hideDock; p.hideFullScreen = hideFullScreen; p.excludedApps = excludedApps
        p.audioSource = audioSource; p.audioResponse = audioResponse; p.sensitivity = sensitivity
        p.interactiveCard = interactiveCard; p.horizontalMargin = horizontalMargin; p.cornerRadius = cornerRadius
        p.pauseShortcut = pauseShortcut; p.profiles = profiles; p.songOffsets = songOffsets; p.setupComplete = setupComplete
        func rgb(_ color: Color) -> [Double] {
            guard let c = NSColor(color).usingColorSpace(.deviceRGB) else { return [1,1,1] }
            return [Double(c.redComponent),Double(c.greenComponent),Double(c.blueComponent)]
        }
        p.primary = rgb(primary); p.secondary = rgb(secondary); p.lyricColor = rgb(lyricColor); p.highlight = rgb(highlight)
        return p
    }
    func restore(_ source: PreferenceSnapshot) {
        let previous = isRestoring; isRestoring = true; defer { isRestoring = previous }
        let p = source.validated()
        enabled = p.enabled; lights = p.lights; lyrics = p.lyrics; card = p.card; autoColor = p.autoColor
        motion = p.motion; style = p.style; thickness = p.thickness; glow = p.glow; brightness = p.brightness
        fontSize = p.fontSize; vertical = p.vertical; horizontal = p.horizontal; discoSpeed = p.discoSpeed
        display = p.display; keepAwake = p.keepAwake; autoReadPlain = p.autoReadPlain
        energySaving = p.energySaving; respectReduceMotion = p.respectReduceMotion; paletteStyle = p.paletteStyle
        hideDock = p.hideDock; hideFullScreen = p.hideFullScreen; excludedApps = p.excludedApps
        audioSource = p.audioSource; audioResponse = p.audioResponse; sensitivity = p.sensitivity
        interactiveCard = p.interactiveCard; horizontalMargin = p.horizontalMargin; cornerRadius = p.cornerRadius
        pauseShortcut = p.pauseShortcut; profiles = p.profiles; songOffsets = p.songOffsets; setupComplete = p.setupComplete
        func color(_ values:[Double]) -> Color { Color(red:values[0],green:values[1],blue:values[2]) }
        primary = color(p.primary); secondary = color(p.secondary); lyricColor = color(p.lyricColor); highlight = color(p.highlight)
        lyricOffset = songOffsets[track.songKey] ?? 0
    }
    func applyDockPolicy() { NSApp?.setActivationPolicy(hideDock ? .accessory : .regular) }
    func refreshLogin() { loginEnabled = SMAppService.mainApp.status == .enabled }
    func setLogin(_ value: Bool) {
        guard Bundle.main.bundleURL.path.contains("/Applications/") else { statusMessage = "Copy Auralis to Applications before enabling launch at login."; return }
        do { if value { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }; refreshLogin(); statusMessage = "Login setting updated. macOS may request approval in Login Items." }
        catch { refreshLogin(); statusMessage = "Login setting: \(error.localizedDescription)" }
    }
    func refreshSystemState() {
        let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if reduceMotion != reduced { reduceMotion = reduced }
        let power = ProcessInfo.processInfo.isLowPowerModeEnabled
        if lowPower != power { lowPower = power }
        if Date().timeIntervalSince(powerCheckedAt) > 10 {
            powerCheckedAt = Date()
            if let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(), let source = IOPSGetProvidingPowerSourceType(snapshot)?.takeUnretainedValue() {
                let battery = (source as String) == "Battery Power"
                if onBattery != battery { onBattery = battery }
            }
        }
        let front = NSWorkspace.shared.frontmostApplication
        let excluded = excludedApps.split(whereSeparator: { $0 == "," || $0 == "\n" }).map { $0.trimmingCharacters(in:.whitespaces) }
        var quiet = front?.bundleIdentifier.map { excluded.contains($0) } ?? false
        if hideFullScreen, let pid = front?.processIdentifier, pid != ProcessInfo.processInfo.processIdentifier,
           let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly,.excludeDesktopElements],kCGNullWindowID) as? [[String:Any]] {
            quiet = quiet || windows.contains { info in
                guard (info[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value == pid,
                      (info[kCGWindowLayer as String] as? Int) == 0,
                      let bounds = info[kCGWindowBounds as String] as? [String:Any],
                      let rect = CGRect(dictionaryRepresentation:bounds as CFDictionary) else { return false }
                return NSScreen.screens.contains { abs(rect.width - $0.frame.width) < 8 && abs(rect.height - $0.frame.height) < 8 }
            }
        }
        if automaticQuiet != quiet { automaticQuiet = quiet }
    }
    var desiredAudioTarget: String? {
        audioSource == "System audio" ? nil : track.app == "Music" ? "com.apple.Music" : track.app == "Spotify" ? "com.spotify.client" : nil
    }
    var audioSuspensionReason: String? {
        if !enabled { return "Visuals are paused" }
        if locked { return "Screen is locked" }
        if systemSleeping { return "Display is sleeping" }
        if presentationMode { return "Presentation mode is hiding visuals" }
        if automaticQuiet { return "Full-screen/app exclusion is hiding visuals · Check Settings" }
        if !lights { return "Edge lighting is switched off" }
        if respectReduceMotion && reduceMotion { return "Reduce Motion is keeping lights still · Enable animation" }
        if !["Music","Disco"].contains(effectiveMotion) { return "Select Music or Disco animation" }
        if demo { return "Exit preview to follow your music player" }
        if !track.playing { return "Waiting for your music player to start playback" }
        if audioSource != "System audio" && !["Music","Spotify"].contains(track.app) { return "Open the desktop Music or Spotify app" }
        return nil
    }
    var audioCanRun: Bool { audioRequested && audioSuspensionReason == nil }
    func reconcileIfNeeded() {
        meter.configure(bass:audioResponse == "Bass",sensitivity:sensitivity)
        if !audioBusy { scheduleAudioReconcile() }
    }
    func retryAudio() {
        audioFailure = nil
        audioRetry = .distantPast
        if audioActive { currentAudioTarget = "restart" }
        if !audioRequested { audioRequested = true }
        scheduleAudioReconcile()
    }
    func scheduleAudioReconcile() {
        guard !isRestoring, initializedServices, !audioBusy else { return }
        let target = desiredAudioTarget ?? "system"
        let transition = (audioActive && (!audioCanRun || currentAudioTarget != target)) || (!audioActive && audioCanRun && Date() >= audioRetry)
        if !transition {
            if !audioCanRun {
                audioStatus = audioRequested ? "Audio waiting · \(audioSuspensionReason ?? "Waiting for capture")" : "Audio capture is off"
            } else if !audioActive, let audioFailure {
                audioStatus = audioFailure
            } else if audioActive {
                if lastAudioSample < audioStartedAt && Date().timeIntervalSince(audioStartedAt) > 4 {
                    audioStatus = "Capture connected but no audio buffers arrived · Try Retry audio or All system audio"
                } else if level < 0.005 {
                    audioStatus = "Capture connected · Waiting for sound from \(audioSource == "System audio" ? "system audio" : track.app)"
                } else { audioStatus = "Live music response · \(audioSource == "System audio" ? "system audio" : track.app)" }
            }
            return
        }
        // Reserve synchronously: repeated polls/settings changes cannot launch overlapping starts.
        audioBusy = true
        audioStatus = audioActive ? "Updating audio capture…" : "Starting audio · Check for a macOS permission prompt"
        audioTask = Task { [weak self] in
            guard let self else { return }
            defer {
                self.audioBusy = false
                // Reconcile state that changed while a permission dialog/start/stop was awaiting.
                DispatchQueue.main.async { [weak self] in self?.scheduleAudioReconcile() }
            }
            if self.audioActive && (!self.audioCanRun || self.currentAudioTarget != (self.desiredAudioTarget ?? "system")) {
                await self.meter.stop(); self.audioActive = false; self.currentAudioTarget = nil
            }
            guard self.audioCanRun else { return }
            if !self.audioActive && Date() >= self.audioRetry {
                let requestedTarget = self.desiredAudioTarget ?? "system"
                do {
                    try await self.meter.start(bundleID:self.desiredAudioTarget)
                    if !self.audioCanRun || requestedTarget != (self.desiredAudioTarget ?? "system") {
                        await self.meter.stop(); return
                    }
                    self.audioActive = true; self.audioFailure = nil; self.currentAudioTarget = requestedTarget
                    self.audioStartedAt = Date(); self.lastAudioSample = .distantPast
                    self.audioStatus = "Audio connected · Waiting for the first samples"
                } catch {
                    self.audioActive = false; self.currentAudioTarget = nil
                    // Permission/start failures require an explicit retry, not a 15-second prompt loop.
                    self.audioRetry = .distantFuture
                    let failure = error as NSError
                    self.audioFailure = "Audio unavailable: \(failure.localizedDescription) (\(failure.domain) \(failure.code)). Check capture permission, then Retry audio."
                    self.audioStatus = self.audioFailure!
                }
            }
        }
    }
    func layerEnabled(_ layer: String,on screen: String) -> Bool {
        let p = profiles[screen] ?? ScreenProfile()
        switch layer { case "lights": return lights && p.lights; case "lyrics": return lyrics && p.lyrics; default: return card && p.card }
    }
    func location(on screen: String) -> (Double,Double) {
        let p = profiles[screen]; return (p?.horizontal ?? horizontal,p?.vertical ?? vertical)
    }
    func moveLyrics(to point: CGPoint,in size: CGSize,on screen: String) {
        let x = min(0.85,max(0.15,point.x / max(1,size.width)))
        let y = min(0.8,max(0.1,point.y / max(1,size.height)))
        if screen.isEmpty { horizontal = x; vertical = y }
        else { var p = profiles[screen] ?? ScreenProfile(); p.horizontal = x; p.vertical = y; profiles[screen] = p }
    }
    func applyScene(_ name: String) {
        var p = snapshot()
        switch name {
        case "Ambient": p.motion = "Flow"; p.brightness = 0.6; p.glow = 36; p.thickness = 5; p.lyrics = true; p.card = true
        case "Focus": p.motion = "Still"; p.brightness = 0.25; p.glow = 16; p.thickness = 3; p.lyrics = false; p.card = false
        case "Disco": p.paletteStyle = "Vivid"; p.autoColor = true; p.style = "Aurora"; p.motion = "Disco"; p.brightness = 0.9; p.glow = 56; p.thickness = 8; p.discoSpeed = 2.0; p.lyrics = true; p.card = true
        case "Cinema": p.motion = "Flow"; p.brightness = 0.45; p.glow = 32; p.thickness = 4; p.lyrics = false; p.card = true
        case "Night": p.motion = "Still"; p.brightness = 0.15; p.glow = 10; p.thickness = 2; p.lyrics = false; p.card = false
        default:
            guard let saved = scenes.first(where:{$0.name == name})?.preferences else { return }
            p.motion = saved.motion; p.brightness = saved.brightness; p.glow = saved.glow; p.thickness = saved.thickness
            p.discoSpeed = saved.discoSpeed; p.lyrics = saved.lyrics; p.card = saved.card; p.autoColor = saved.autoColor
            p.primary = saved.primary; p.secondary = saved.secondary; p.paletteStyle = saved.paletteStyle
            p.style = saved.style; p.fontSize = saved.fontSize; p.horizontal = saved.horizontal; p.vertical = saved.vertical
        }
        p.enabled = true; p.lights = true; restore(p); save(); extractPalette()
    }
    func saveScene() {
        let alert = NSAlert(); alert.messageText = "Save a preset"; alert.informativeText = "Save the current colors, lighting and lyric layout."
        let field = NSTextField(string:"My preset"); field.frame = NSRect(x:0,y:0,width:260,height:24); alert.accessoryView = field
        alert.addButton(withTitle:"Save"); alert.addButton(withTitle:"Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let name = field.stringValue.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !name.isEmpty, !["Ambient","Focus","Disco","Cinema","Night"].contains(name) else { statusMessage = "Choose a distinct preset name."; return }
        scenes.removeAll { $0.name == name }; scenes.append(.init(name:name,preferences:snapshot()))
        if let data = try? JSONEncoder().encode(scenes) { defaults.set(data,forKey:"scenes.v2") }
    }
    func deleteScene(_ id: UUID) { scenes.removeAll{$0.id == id}; defaults.set(try? JSONEncoder().encode(scenes),forKey:"scenes.v2") }
    func exportSettings() {
        let panel = NSSavePanel(); panel.allowedContentTypes = [.json]; panel.nameFieldStringValue = "Auralis-settings.json"
        if panel.runModal() == .OK, let url = panel.url {
            do { let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted,.sortedKeys]; try encoder.encode(snapshot()).write(to:url,options:.atomic); statusMessage = "Settings exported." }
            catch { statusMessage = error.localizedDescription }
        }
    }
    func importSettings() {
        let panel = NSOpenPanel(); panel.allowedContentTypes = [.json]
        if panel.runModal() == .OK, let url = panel.url {
            do { let data = try Data(contentsOf:url); guard data.count < 1_000_000 else { throw CocoaError(.fileReadTooLarge) }
                restore(try JSONDecoder().decode(PreferenceSnapshot.self,from:data)); save(); extractPalette(); applyDockPolicy(); shortcutsChanged?(); statusMessage = "Settings imported. Login and capture permissions are unchanged."
            } catch { statusMessage = "Import failed: \(error.localizedDescription)" }
        }
    }
    func refreshCache() {
        let files = (try? FileManager.default.contentsOfDirectory(at:cacheURL,includingPropertiesForKeys:[.fileSizeKey])) ?? []
        let size = files.reduce(0) { $0 + ((try? $1.resourceValues(forKeys:[.fileSizeKey]).fileSize) ?? 0) }
        cacheSummary = "\(files.filter{$0.pathExtension == "json" && !$0.lastPathComponent.hasSuffix(".manual.json")}.count) downloaded records · \(ByteCountFormatter.string(fromByteCount:Int64(size),countStyle:.file)) total · \(files.filter{$0.pathExtension == "lrc" || $0.lastPathComponent.hasSuffix(".manual.json")}.count) imported/legacy lyric files"
    }
    func clearDownloads() {
        let files = (try? FileManager.default.contentsOfDirectory(at:cacheURL,includingPropertiesForKeys:nil)) ?? []
        for file in files where file.pathExtension == "json" && !file.lastPathComponent.hasSuffix(".manual.json") { try? FileManager.default.removeItem(at:file) }
        refreshCache(); statusMessage = "Downloaded cache cleared. Imported LRC files and chosen recordings were preserved."
    }
    func searchRecordings() {
        searchTask?.cancel(); searching = true; searchStatus = "Searching…"; searchResults = []
        let query = LyricQuery(title:searchTitle,artist:searchArtist,album:track.album,duration:track.duration)
        searchTask = Task {
            do { let records = try await lyricsClient.search(query); try Task.checkCancellation(); searchResults = records; searchStatus = records.isEmpty ? "No recordings found. Try another spelling." : "\(records.count) recordings. Check artist and duration before choosing." }
            catch { if !Task.isCancelled { searchStatus = error.localizedDescription } }
            if !Task.isCancelled { searching = false }
        }
    }
    func chooseRecording(_ record: LyricsRecord) {
        guard !track.app.isEmpty else { return }
        let result = LyricsClient.convert(record)
        guard result.hasContent else { searchStatus = "This recording contains no usable lyric data."; return }
        task?.cancel(); lookupGeneration = UUID(); lyricsLoading = false; nextRetry = .distantFuture
        lyricChoices[track.key] = record; defaults.set(try? JSONEncoder().encode(lyricChoices),forKey:"lyricChoices.v2")
        applyLyrics(result,cached:false); searchStatus = "Chosen recording saved for this track."
    }
    func forgetRecording() {
        lyricChoices.removeValue(forKey:track.key); defaults.set(try? JSONEncoder().encode(lyricChoices),forKey:"lyricChoices.v2")
        loadLyrics(force:true)
    }
}

@MainActor extension Studio {
    func exportDiagnostics() {
        let report: [String:Any] = ["version":Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String ?? "2.0",
            "macOS":ProcessInfo.processInfo.operatingSystemVersionString,"displayCount":NSScreen.screens.count,
            "playerDetected":!track.app.isEmpty,"automationDenied":automationDenied,"timedLyrics":!lines.isEmpty,
            "untimedLyrics":!plainLyrics.isEmpty,"audioRequested":audioRequested,"audioActive":audioActive,
            "motion":motion,"onBattery":onBattery,"lowPower":lowPower,"reduceMotion":reduceMotion,"presentationMode":presentationMode]
        let panel = NSSavePanel(); panel.allowedContentTypes = [.json]; panel.nameFieldStringValue = "Auralis-diagnostics.json"
        if panel.runModal() == .OK, let url = panel.url {
            do { try JSONSerialization.data(withJSONObject:report,options:[.prettyPrinted,.sortedKeys]).write(to:url,options:.atomic); statusMessage = "Diagnostics exported." }
            catch { statusMessage = error.localizedDescription }
        }
    }
}
