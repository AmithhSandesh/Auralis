import SwiftUI
import AppKit

extension StudioView {
    var tabHeading: String {
        switch tab { case "Setup": return "Let’s connect your music."; case "Settings": return "Make it work your way."; case "Lighting": return "Set the atmosphere."; case "Lyrics": return "Every word, in its moment."; case "Playback": return "Follow your music."; default: return "One app. Your atmosphere." }
    }
    var tabSubtitle: String {
        switch tab { case "Setup": return "Check your player, lyrics and optional audio response."; case "Settings": return "Mac integration, comfort, layout and storage."; case "Lighting": return "A little color changes everything."; case "Lyrics": return "Real timestamps. A style that feels like you."; case "Playback": return "Spotify and Apple Music, together in one place."; default: return "An independent music companion for your Mac." }
    }
    var setupControls: some View {
        VStack(spacing:16) {
            panel("Connect your music") {
                diagnostic("Player",detail:studio.track.app.isEmpty ? "Open desktop Spotify or Music and play a song" : "\(studio.track.app): \(studio.track.title)",ok:!studio.track.app.isEmpty)
                diagnostic("Automation",detail:studio.automationDenied ? studio.connection : studio.track.app.isEmpty ? "Waiting for playback; approve Automation when asked" : "Connected",ok:!studio.track.app.isEmpty && !studio.automationDenied)
                diagnostic("Lyrics",detail:studio.lyricStatus,ok:!studio.lines.isEmpty || !studio.plainLyrics.isEmpty)
                diagnostic("Audio response · optional",detail:studio.audioStatus,ok:studio.audioActive)
                Text("Lyrics and artwork do not need audio capture. Enable audio only for real music-reactive lighting. Capture is suspended while paused, hidden or locked.").font(.system(size:11)).foregroundStyle(.secondary)
                HStack {
                    Button("Automation settings") { openPrivacy("Privacy_Automation") }
                    Button(studio.audioRequested ? "Disable audio" : "Enable audio") { studio.toggleAudio() }
                    Button("Audio permissions") { openPrivacy("Privacy_ScreenCapture") }
                }
                Button("Continue to lighting",systemImage:"checkmark.circle.fill") { studio.setupComplete = true; studio.selectedTab = "Lighting" }
                    .buttonStyle(.borderedProminent).tint(.purple)
            }
            panel("Everyday controls") {
                Text("Use the waveform in the menu bar for quick controls and presets. \(studio.pauseShortcut == "Disabled" ? "Enable a global shortcut in Settings to pause every overlay." : "Your pause shortcut is \(studio.pauseShortcut).")").font(.system(size:12))
                Text("Secure macOS lock-screen display is unavailable. This app uses desktop overlays and hides them when the Mac locks.").font(.system(size:11)).foregroundStyle(.secondary)
            }
        }
    }
    func diagnostic(_ title: String,detail: String,ok: Bool) -> some View {
        HStack(alignment:.top,spacing:10) {
            Image(systemName:ok ? "checkmark.circle.fill" : "circle.dotted").foregroundStyle(ok ? Color.green : Color.orange)
            VStack(alignment:.leading,spacing:3) { Text(title).font(.system(size:12,weight:.semibold)); Text(detail).font(.system(size:11)).foregroundStyle(.secondary).textSelection(.enabled) }
            Spacer()
        }
    }
    var scenesControls: some View {
        panel("Presets") {
            HStack { ForEach(["Ambient","Focus","Disco","Cinema","Night"],id:\.self) { name in Button(name) { studio.applyScene(name) }.font(.system(size:11)) } }
            HStack { Button("Save current preset…",systemImage:"bookmark") { studio.saveScene() }; Button("Export settings…") { studio.exportSettings() }; Button("Import settings…") { studio.importSettings() } }.font(.system(size:11))
            ForEach(studio.scenes) { scene in
                HStack { Button(scene.name) { studio.applyScene(scene.name) }; Spacer(); Button("Remove") { studio.deleteScene(scene.id) }.font(.system(size:10)) }
            }
        }
    }
    var searchControls: some View {
        panel("Find the right recording") {
            TextField("Song title",text:$studio.searchTitle).textFieldStyle(.roundedBorder)
            HStack { TextField("Artist",text:$studio.searchArtist).textFieldStyle(.roundedBorder); Button("Search") { studio.searchRecordings() }.disabled(studio.searching || studio.searchTitle.trimmingCharacters(in:.whitespaces).isEmpty || studio.searchArtist.trimmingCharacters(in:.whitespaces).isEmpty) }
            Text(studio.searchStatus).font(.system(size:11)).foregroundStyle(.secondary)
            if !studio.searchResults.isEmpty {
                ScrollView {
                    VStack(spacing:10) {
                        ForEach(Array(studio.searchResults.enumerated()),id:\.offset) { _,record in
                            HStack {
                                VStack(alignment:.leading,spacing:3) {
                                    Text(record.trackName ?? "Unknown title").font(.system(size:12,weight:.medium))
                                    Text("\(record.artistName ?? "Unknown artist") · \(record.albumName ?? "")").font(.system(size:10)).foregroundStyle(.secondary)
                                    Text("\(Int(record.duration ?? 0))s · \(record.hasWordSync == true ? "Word timing" : (record.syncedLyrics ?? "").isEmpty ? "Untimed" : "Line timing")").font(.system(size:10)).foregroundStyle(studio.colorB)
                                }
                                Spacer()
                                Button("Use") { studio.chooseRecording(record) }.disabled(studio.track.app.isEmpty || studio.demo)
                            }.padding(10).background(.white.opacity(0.04),in:RoundedRectangle(cornerRadius:8))
                        }
                    }
                }.frame(maxHeight:240)
            }
            Button("Forget chosen version and search automatically") { studio.forgetRecording() }.disabled(studio.track.app.isEmpty || studio.demo)
            Text("A chosen recording and timing adjustment are remembered for this song. Check the artist and recording length before selecting.").font(.system(size:10)).foregroundStyle(.secondary)
        }
    }
    var settingsControls: some View {
        VStack(spacing:16) {
            panel("Mac integration") {
                Toggle("Launch at login",isOn:Binding(get:{studio.loginEnabled},set:{studio.setLogin($0)})).toggleStyle(.switch)
                Toggle("Hide Dock icon · keep menu bar controls",isOn:$studio.hideDock).toggleStyle(.switch)
                Picker("Global pause shortcut",selection:$studio.pauseShortcut) { ForEach(["Command Shift L","Command Option L","Control Option L","Disabled"],id:\.self) { Text($0) } }
                Text(studio.shortcutStatus).font(.system(size:10)).foregroundStyle(.secondary)
                Text("Command-Shift-M cycles lighting modes globally when the pause shortcut is enabled. macOS may reserve a shortcut; choose another if registration fails.").font(.system(size:10)).foregroundStyle(.secondary)
            }
            panel("Comfort & energy") {
                Toggle("Energy saver · 15 fps instead of 30",isOn:$studio.energySaving).toggleStyle(.switch)
                Toggle("Respect macOS Reduce Motion",isOn:$studio.respectReduceMotion).toggleStyle(.switch)
                Text("Static lighting stops its animation clock. Hidden overlays suspend rendering and audio capture. Battery power or system Low Power Mode also reduces the frame rate.").font(.system(size:11)).foregroundStyle(.secondary)
                Toggle("Presentation mode · hide all visuals",isOn:$studio.presentationMode).toggleStyle(.switch)
                Toggle("Hide for the active full-screen app",isOn:$studio.hideFullScreen).toggleStyle(.switch)
                TextField("Excluded app bundle IDs, separated by commas",text:$studio.excludedApps).textFieldStyle(.roundedBorder)
                Text("Example: com.apple.Keynote. Full-screen detection uses visible window bounds and may vary by app. Presentation mode is the explicit way to hide every overlay.").font(.system(size:10)).foregroundStyle(.secondary)
            }
            panel("Layout") {
                Toggle("Clickable floating player controls",isOn:$studio.interactiveCard).toggleStyle(.switch)
                HStack { Button(studio.editLayout ? "Finish editing" : "Drag lyric position on screen") { studio.editLayout.toggle() }; Text("Only editing mode intercepts desktop clicks; use Done at the top to finish.").font(.system(size:10)).foregroundStyle(.secondary) }
                slider("Corners",value:$studio.cornerRadius,range:0...60,suffix:" px")
                slider("Edge inset",value:$studio.horizontalMargin,range:0...40,suffix:" px")
                Text("The border uses macOS notch safe-area metadata on supported displays. Insets and corners remain adjustable. Physical notch behavior still needs testing on that hardware.").font(.system(size:10)).foregroundStyle(.secondary)
            }
            panel("Storage & diagnostics") {
                Text(studio.cacheSummary).font(.system(size:11)).foregroundStyle(.secondary)
                HStack { Button("Refresh cache size") { studio.refreshCache() }; Button("Clear downloaded cache") { studio.clearDownloads() }; Button("Export diagnostics…") { studio.exportDiagnostics() } }.font(.system(size:11))
                Text("Imported lyric files are preserved. Diagnostics contain app/OS and feature states, not song titles, lyric text or audio.").font(.system(size:10)).foregroundStyle(.secondary)
                Text(studio.statusMessage).font(.system(size:11)).foregroundStyle(studio.colorB).textSelection(.enabled)
            }
            panel("Distribution status") {
                Text("Personal build · ad-hoc signed. No update server is configured. Developer ID signing, Apple notarization and a signed update channel require publisher credentials and hosting.").font(.system(size:11)).foregroundStyle(.secondary)
            }
        }
    }
    var displayControlsV2: some View {
        panel("Displays") {
            Picker("Show visuals on",selection:$studio.display) {
                Text("All displays").tag("All displays")
                ForEach(DisplayChoice.all) { screen in Text(screen.name + " · " + screen.id.prefix(6)).tag(screen.id) }
                if studio.display != "All displays" && !DisplayChoice.all.contains(where:{$0.id == studio.display}) { Text("Selected display unavailable · using main").tag(studio.display) }
            }
            Picker("Configure individual display",selection:$studio.profileSelection) { Text("Choose a display").tag(""); ForEach(DisplayChoice.all) { Text($0.name + " · " + $0.id.prefix(6)).tag($0.id) } }
            if !studio.profileSelection.isEmpty {
                Toggle("Lighting on this display",isOn:profileBinding(\.lights))
                Toggle("Lyrics on this display",isOn:profileBinding(\.lyrics))
                Toggle("Player on this display",isOn:profileBinding(\.card))
                Button("Reset this display’s lyric position") { var p = studio.profiles[studio.profileSelection] ?? ScreenProfile(); p.horizontal = nil; p.vertical = nil; studio.profiles[studio.profileSelection] = p }
            }
            Text("Display choices use stable identifiers. If a selected monitor disconnects, visuals fall back to the main display and return when it reconnects.").font(.system(size:10)).foregroundStyle(.secondary)
        }
    }
    func profileBinding(_ key: WritableKeyPath<ScreenProfile,Bool>) -> Binding<Bool> {
        Binding(get:{ (studio.profiles[studio.profileSelection] ?? ScreenProfile())[keyPath:key] },set:{ value in var p = studio.profiles[studio.profileSelection] ?? ScreenProfile(); p[keyPath:key] = value; studio.profiles[studio.profileSelection] = p })
    }
}
struct AudioLevelView: View {
    @ObservedObject var envelope = AudioEnvelope.shared
    var body: some View {
        VStack(alignment:.leading,spacing:6) {
            ProgressView(value:envelope.level).tint(.cyan)
            Text("Live energy · \(envelope.rhythm.activity > 0.5 ? "Driving rhythm" : "Gentle flow") · \(String(format:"%.1f",envelope.rhythm.rate))× orbit")
                .font(.system(size:10)).foregroundStyle(.secondary)
        }
    }
}
struct QuickControls: View {
    @ObservedObject var studio = Studio.shared
    @Environment(\.openWindow) var openWindow
    var body: some View {
        VStack(alignment:.leading,spacing:16) {
            Text("Auralis").font(.title2.bold()); Text(studio.track.app.isEmpty ? "Play a song in Music or Spotify" : studio.track.title).font(.headline).lineLimit(2)
            Text(studio.lyricStatus).font(.caption).foregroundStyle(.secondary)
            Toggle("Visuals active",isOn:$studio.enabled)
            Toggle("Presentation mode",isOn:$studio.presentationMode)
            Picker("Mode",selection:$studio.motion) { ForEach(["Still","Flow","Music","Disco"],id:\.self){Text($0)} }.pickerStyle(.segmented)
            Slider(value:$studio.brightness,in:0.1...1) { Text("Brightness") }
            HStack { ForEach(["Ambient","Focus","Disco","Night"],id:\.self) { name in Button(name) { studio.applyScene(name) } }
            }
            HStack { Button { studio.command("previous track") } label: { Image(systemName:"backward.end.fill") }; Button { studio.command("playpause") } label: { Image(systemName:studio.track.playing ? "pause.fill" : "play.fill") }; Button { studio.command("next track") } label: { Image(systemName:"forward.end.fill") } }.disabled(studio.track.app.isEmpty || studio.demo)
            Button("Open full settings") { openWindow(id:"studio"); NSApp.activate(ignoringOtherApps:true) }
        }.padding(22).frame(width:360).preferredColorScheme(.dark)
    }
}
struct InteractivePlayer: View {
    @ObservedObject var studio: Studio
    var body: some View {
        VStack(spacing:8) {
            NowPlaying(studio:studio)
            HStack(spacing:30) {
                Button { studio.command("previous track") } label: { Image(systemName:"backward.end.fill") }.accessibilityLabel("Previous track")
                Button { studio.command("playpause") } label: { Image(systemName:studio.track.playing ? "pause.fill" : "play.fill") }.accessibilityLabel("Play or pause")
                Button { studio.command("next track") } label: { Image(systemName:"forward.end.fill") }.accessibilityLabel("Next track")
            }.buttonStyle(.plain).disabled(studio.demo)
        }.padding(8).background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:22))
    }
}
