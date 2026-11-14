import SwiftUI
import AppKit
import Combine

@MainActor final class OverlayController {
    var windows: [NSWindow] = []
    var subscription: AnyCancellable?
    init() {
        rebuild()
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in Task { @MainActor in self?.rebuild() } }
        subscription = Studio.shared.$display.dropFirst().sink { [weak self] _ in DispatchQueue.main.async { self?.rebuild() } }
        DistributedNotificationCenter.default().addObserver(forName: NSNotification.Name("com.apple.screenIsLocked"), object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in Studio.shared.locked = true; Studio.shared.updateSleep(); self?.windows.forEach { $0.orderOut(nil) } }
        }
        DistributedNotificationCenter.default().addObserver(forName: NSNotification.Name("com.apple.screenIsUnlocked"), object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in Studio.shared.locked = false; Studio.shared.updateSleep(); self?.windows.forEach { $0.orderFrontRegardless() } }
        }
    }
    func rebuild() {
        windows.forEach { $0.close() }; windows.removeAll()
        for screen in NSScreen.screens where Studio.shared.display == "All displays" || Studio.shared.display == screen.localizedName {
            let window = NSWindow(contentRect: screen.frame, styleMask: [.borderless], backing: .buffered, defer: false, screen: screen)
            window.isReleasedWhenClosed = false; window.isOpaque = false; window.backgroundColor = .clear
            window.hasShadow = false; window.ignoresMouseEvents = true
            window.level = .floating
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            window.contentView = NSHostingView(rootView: AmbientView(studio: Studio.shared).preferredColorScheme(.dark))
            window.setFrame(screen.frame, display: true)
            if !Studio.shared.locked { window.orderFrontRegardless() }
            windows.append(window)
        }
    }
}
final class AppDelegate: NSObject, NSApplicationDelegate {
    var overlays: OverlayController?
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        overlays = OverlayController(); Studio.shared.start()
        if CommandLine.arguments.contains("--preview") { Studio.shared.toggleDemo() }
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationWillTerminate(_ notification: Notification) { Studio.shared.shutdown() }
}
@main struct AuralisApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @ObservedObject var studio = Studio.shared
    init() {
        if CommandLine.arguments.contains("--self-test") { Self.runTests(); LyricsTests.runMatching(); exit(0) }
        if CommandLine.arguments.contains("--lookup-tests") {
            Task.detached { await LyricsTests.runNetworkFixtures(); exit(0) }; dispatchMain()
        }
        if CommandLine.arguments.contains("--live-lyrics-test") {
            Task.detached { await LyricsTests.runLive(); exit(0) }; dispatchMain()
        }
    }
    var body: some Scene {
        Window("Auralis", id: "studio") { StudioView() }.defaultSize(width: 960, height: 800)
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
        check(LyricsParser.parse("[00:70]bad\nnot lrc\n[00:xx]invalid").isEmpty, "Malformed input")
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
