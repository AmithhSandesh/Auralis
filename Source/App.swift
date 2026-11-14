import SwiftUI
import AppKit
import Combine

@MainActor final class OverlayController {
    var windows: [NSWindow] = []
    var cards: [NSPanel] = []
    var screenIDs: [String] = []
    var tokens: [NSObjectProtocol] = []
    var subscription: AnyCancellable?
    var lastDisplay = ""
    init() {
        rebuild()
        tokens.append(NotificationCenter.default.addObserver(forName:NSApplication.didChangeScreenParametersNotification,object:nil,queue:.main) { [weak self] _ in Task { @MainActor in self?.rebuild() } })
        subscription = Studio.shared.objectWillChange.debounce(for:.milliseconds(25),scheduler:RunLoop.main).sink { [weak self] _ in self?.sync() }
        for (name,locked) in [("com.apple.screenIsLocked",true),("com.apple.screenIsUnlocked",false)] {
            tokens.append(DistributedNotificationCenter.default().addObserver(forName:NSNotification.Name(name),object:nil,queue:.main) { [weak self] _ in
                Task { @MainActor in Studio.shared.locked = locked; Studio.shared.scheduleAudioReconcile(); Studio.shared.updateSleep(); self?.sync() }
            })
        }
        for name in ["com.apple.Music.playerInfo","com.spotify.client.PlaybackStateChanged"] {
            tokens.append(DistributedNotificationCenter.default().addObserver(forName:NSNotification.Name(name),object:nil,queue:.main) { _ in Task { @MainActor in Studio.shared.nextPlayerPoll = .distantPast; Studio.shared.poll() } })
        }
        let nc = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.willSleepNotification,NSWorkspace.screensDidSleepNotification] {
            tokens.append(nc.addObserver(forName:name,object:nil,queue:.main) { [weak self] _ in Task { @MainActor in Studio.shared.systemSleeping = true; Studio.shared.scheduleAudioReconcile(); Studio.shared.updateSleep(); self?.sync() } })
        }
        for name in [NSWorkspace.didWakeNotification,NSWorkspace.screensDidWakeNotification] {
            tokens.append(nc.addObserver(forName:name,object:nil,queue:.main) { [weak self] _ in Task { @MainActor in Studio.shared.systemSleeping = false; Studio.shared.audioRetry = .distantPast; Studio.shared.scheduleAudioReconcile(); Studio.shared.poll(); self?.rebuild() } })
        }
    }
    func rebuild() {
        windows.forEach{$0.close()}; cards.forEach{$0.close()}; windows = []; cards = []; screenIDs = []
        let studio = Studio.shared
        if studio.display != "All displays", let legacy = NSScreen.screens.first(where:{$0.localizedName == studio.display}) { studio.display = DisplayChoice.id(for:legacy) }
        lastDisplay = studio.display
        var selected = NSScreen.screens.filter { studio.display == "All displays" || DisplayChoice.id(for:$0) == studio.display }
        if selected.isEmpty, let main = NSScreen.main ?? NSScreen.screens.first { selected = [main] }
        for screen in selected {
            let id = DisplayChoice.id(for:screen); screenIDs.append(id)
            let window = NSWindow(contentRect:screen.frame,styleMask:[.borderless],backing:.buffered,defer:false,screen:screen)
            window.isReleasedWhenClosed = false; window.isOpaque = false; window.backgroundColor = .clear
            window.hasShadow = false; window.ignoresMouseEvents = true; window.level = .floating
            window.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary,.stationary,.ignoresCycle]
            window.contentView = NSHostingView(rootView:AmbientView(studio:studio,displayID:id).preferredColorScheme(.dark))
            window.setFrame(screen.frame,display:true); windows.append(window)
            let panel = NSPanel(contentRect:NSRect(x:screen.frame.midX-190,y:screen.frame.minY+35,width:380,height:136),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
            panel.isReleasedWhenClosed = false; panel.isOpaque = false; panel.backgroundColor = .clear; panel.hasShadow = false
            panel.level = .floating; panel.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary,.stationary,.ignoresCycle]
            panel.contentView = NSHostingView(rootView:InteractivePlayer(studio:studio).preferredColorScheme(.dark)); cards.append(panel)
        }
        sync()
    }
    func sync() {
        let studio = Studio.shared
        if !studio.shouldShow && studio.editLayout { studio.editLayout = false }
        if studio.display != lastDisplay { rebuild(); return }
        for (i,window) in windows.enumerated() {
            let id = screenIDs[i]
            let layers = studio.layerEnabled("lights",on:id) || studio.layerEnabled("lyrics",on:id) || studio.layerEnabled("card",on:id)
            let show = studio.shouldShow && layers
            window.ignoresMouseEvents = !studio.editLayout
            if show && !window.isVisible { window.orderFrontRegardless() }
            if !show && window.isVisible { window.orderOut(nil) }
            let showCard = show && studio.interactiveCard && studio.layerEnabled("card",on:id) && !studio.track.app.isEmpty
            if showCard && !cards[i].isVisible { cards[i].orderFrontRegardless() }
            if !showCard && cards[i].isVisible { cards[i].orderOut(nil) }
        }
    }
}
final class AppDelegate: NSObject, NSApplicationDelegate {
    var overlays: OverlayController?
    var hotKeys: HotKeys?
    func applicationDidFinishLaunching(_ notification: Notification) {
        Studio.shared.applyDockPolicy()
        overlays = OverlayController(); Studio.shared.start()
        hotKeys = HotKeys(); Studio.shared.shortcutsChanged = { [weak self] in self?.hotKeys?.configure() }
        if CommandLine.arguments.contains("--preview") { Studio.shared.toggleDemo() }
    }
    func applicationDidBecomeActive(_ notification: Notification) {
        // An active, visible app confirms the display is awake even if a wake notification was missed.
        Studio.shared.systemSleeping = false; Studio.shared.refreshSystemState(); Studio.shared.scheduleAudioReconcile()
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication) -> Bool { false }
    func applicationWillTerminate(_ notification:Notification) { hotKeys?.stop(); Studio.shared.shutdown() }
}
@main struct AuralisApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @ObservedObject var studio = Studio.shared
    init() {
        if CommandLine.arguments.contains("--self-test") { Self.runTests(); LyricsTests.runMatching(); RegressionTests.run(); PresentationTests.run(); RhythmTests.run(); CaptureTests.runBridge(); exit(0) }
        if CommandLine.arguments.contains("--capture-tests") {
            Task { @MainActor in await CaptureTests.run(); exit(0) }; dispatchMain()
        }
        if CommandLine.arguments.contains("--lookup-tests") {
            Task.detached { await LyricsTests.runNetworkFixtures(); exit(0) }; dispatchMain()
        }
        if CommandLine.arguments.contains("--live-lyrics-test") {
            Task.detached { await LyricsTests.runLive(); exit(0) }; dispatchMain()
        }
    }
    var pauseModifiers: EventModifiers {
        switch studio.pauseShortcut { case "Command Option L": return [.command,.option]; case "Control Option L": return [.control,.option]; default: return [.command,.shift] }
    }
    var body: some Scene {
        Window("Auralis", id: "studio") { StudioView() }.defaultSize(width: 960, height: 800)
            .commands {
                CommandMenu("Controls") {
                    if studio.pauseShortcut != "Disabled" {
                        Button("Pause / resume visuals") { studio.enabled.toggle() }.keyboardShortcut("l",modifiers:pauseModifiers)
                        Button("Cycle lighting mode") { let modes = ["Still","Flow","Music","Disco"]; studio.motion = modes[((modes.firstIndex(of:studio.motion) ?? 0)+1)%modes.count] }.keyboardShortcut("m",modifiers:[.command,.shift])
                    }
                    Button("Presentation mode") { studio.presentationMode.toggle() }
                }
            }
        Window("Auralis Quick Controls",id:"quick") { QuickControls() }.windowResizability(.contentSize)
        MenuBarExtra("Auralis", systemImage: "waveform.path") {
            MenuContent(studio: studio)
        }
    }
    static func runTests() {
        func check(_ condition: Bool, _ name: String) { if !condition { fputs("FAIL: \(name)\n", stderr); exit(1) }; print("PASS: \(name)") }
        let basic = LyricsParser.parse("[ar:Example]\n[00:01.50]First line\n[00:05.000]Second line\n[00:09.00]")
        check(basic.count == 3 && basic[0].time == 1.5 && basic[0].text == "First line", "LRC timestamps and metadata")
        check(LyricsParser.index(at: 0, in: basic) == nil && LyricsParser.index(at: 1.5, in: basic) == 0 && LyricsParser.index(at: 5, in: basic) == 1, "Playback boundaries")
        check(LyricsParser.index(at: 9, in: basic) == 2 && basic[2].text.isEmpty, "Instrumental gap clears current lyric")
        let enhanced = LyricsParser.parse("[offset:-100]\n[00:02.00]<00:02.00>Hello <00:02.50>world <00:03.00>")
        check(enhanced.count == 1 && enhanced[0].words.count == 2 && abs(enhanced[0].words[0].time - 1.9) < 0.001 && enhanced[0].text == "Hello world", "Enhanced LRC word timing and offset")
        let repeated = LyricsParser.parse("[00:02.00][00:08.00]Chorus\n[00:02.00]Replacement")
        check(repeated.count == 2 && repeated[0].text == "Replacement" && repeated[1].time == 8, "Repeated tags and duplicate timestamps")
        check(LyricsParser.parse("[00:70]bad\nnot lrc\n[00:xx]invalid\n[999999999999999999999999999999:00]bad").isEmpty, "Malformed and oversized timestamps")
        check(LyricsParser.index(at: 999, in: []) == nil, "Empty lyric lookup")
        print("All 7 lyric and synchronization checks passed.")
    }
}
struct MenuContent: View {
    @ObservedObject var studio: Studio
    @Environment(\.openWindow) var openWindow
    var body: some View {
        Text(studio.track.app.isEmpty ? "Auralis · Light + lyrics" : studio.track.title)
        Button("Open Auralis") { openWindow(id: "studio"); NSApp.activate(ignoringOtherApps: true) }.keyboardShortcut(",")
        Button("Quick controls") { openWindow(id:"quick"); NSApp.activate(ignoringOtherApps:true) }
        Menu("Presets") {
            ForEach(["Ambient","Focus","Disco","Cinema","Night"],id: \.self) { name in Button(name) { studio.applyScene(name) } }
            ForEach(studio.scenes) { scene in Button(scene.name) { studio.applyScene(scene.name) } }
        }
        Toggle("Presentation mode",isOn:$studio.presentationMode)
        Divider()
        Toggle("Visuals active", isOn: $studio.enabled)
        Toggle("Edge lighting", isOn: $studio.lights)
        Menu("Lighting mode") {
            Picker("Mode", selection: $studio.motion) {
                ForEach(["Still", "Flow", "Music", "Disco"], id: \.self) { Text($0) }
            }
        }
        Toggle("Lyrics", isOn: $studio.lyrics)
        Toggle("Now-playing card", isOn: $studio.card)
        Button(studio.demo ? "End preview" : "Try preview") { studio.toggleDemo() }
        Divider()
        Button("Quit Auralis") { NSApp.terminate(nil) }.keyboardShortcut("q")
    }
}
