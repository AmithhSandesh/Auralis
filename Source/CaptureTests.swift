import Foundation

final class ControlledAudioMeter: AudioMeter, @unchecked Sendable {
    @MainActor var starts = 0
    @MainActor var stops = 0
    @MainActor var pending: CheckedContinuation<Void,Error>?
    @MainActor override func start(bundleID: String?) async throws {
        starts += 1
        try await withCheckedThrowingContinuation { pending = $0 }
    }
    @MainActor override func stop() async { stops += 1 }
    @MainActor func finish(_ error: Error? = nil) {
        let continuation = pending; pending = nil
        if let error { continuation?.resume(throwing:error) } else { continuation?.resume() }
    }
}
enum CaptureTests {
    @MainActor static func runBridge() {
        let check = LyricsTests.check
        let reply = AutomationBridge.execute("return {\"Original example\", 180, true}")
        check(reply.error == nil && reply.numberOfItems == 3 && reply.atIndex(1)?.stringValue == "Original example","Isolated helper returns structured text without loading scripting into the UI process")
        check(reply.atIndex(2)?.doubleValue == 180 && reply.atIndex(3)?.booleanValue == true,"Isolated helper preserves numeric position/duration and playback booleans")
        let failed = AutomationBridge.execute("this is deliberately invalid syntax ???")
        check(failed.error != nil,"Helper script errors return as data instead of terminating the app")
        print("All 3 isolated automation bridge checks passed.")
    }

    @MainActor static func settle() async {
        for _ in 0..<30 { await Task.yield() }
        try? await Task.sleep(nanoseconds:30_000_000)
    }
    @MainActor static func run() async {
        let check = LyricsTests.check
        let worker = AudioHALWorker()
        let offMain = try! await worker.run { !Thread.isMainThread }
        check(offMain,"Core Audio lifecycle work executes away from the UI thread")
        let recovered = try? await worker.run { () throws -> Bool in throw NSError(domain:"HALFixture",code:1) }
        let next = try! await worker.run { 42 }
        check(recovered == nil && next == 42,"Core Audio worker propagates a failure and remains usable for retry")
        let timeoutStart = Date()
        let timedOut = try? await worker.run(timeout:0.01,{ Thread.sleep(forTimeInterval:0.1); return 1 })
        let afterTimeout = try! await worker.run { 2 }
        check(timedOut == nil && afterTimeout == 2 && Date().timeIntervalSince(timeoutStart) < 1,"A stalled Core Audio operation times out without blocking the UI or corrupting later completion")
        let name = "local.auralis.capture-tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName:name)!
        defer { defaults.removePersistentDomain(forName:name) }
        let meter = ControlledAudioMeter()
        let model = Studio(defaults:defaults,audioMeter:meter)
        model.initializedServices = true; model.respectReduceMotion = false; model.enabled = true; model.lights = true; model.motion = "Disco"
        model.setTrack(Track(title:"Original sample",artist:"Fixture",duration:100,playing:true,app:"Music"),fetch:false)
        model.toggleAudio()
        for _ in 0..<15 { model.scheduleAudioReconcile() }
        check(model.audioBusy,"Audio start is reserved before asynchronous work begins")
        await settle()
        check(meter.starts == 1,"Repeated reconciliation cannot overlap capture starts")
        model.toggleAudio(); meter.finish(); await settle()
        check(!model.audioRequested && !model.audioActive && !model.audioBusy && meter.stops == 1,"Disabling during pending start stops the completed stream")
        model.toggleAudio(); await settle()
        meter.finish(NSError(domain:"SCStreamErrorDomain",code:-3801,userInfo:[NSLocalizedDescriptionKey:"Permission denied"]))
        await settle()
        check(!model.audioActive && !model.audioBusy && model.audioRetry == .distantFuture,"Permission failure ends busy state and blocks automatic prompt loops")
        check(model.audioStatus.contains("Permission denied") && model.audioStatus.contains("-3801"),"Capture failure retains its actionable error and code")
        model.track.playing = false; model.scheduleAudioReconcile(); await settle()
        model.track.playing = true; model.scheduleAudioReconcile(); await settle()
        check(model.audioStatus.contains("Permission denied") && model.audioStatus.contains("-3801"),"Pause/resume cannot hide an unresolved capture failure behind a stale waiting message")
        let before = meter.starts
        for _ in 0..<15 { model.scheduleAudioReconcile() }; await settle()
        check(meter.starts == before,"Polling after denial does not request capture again")
        model.retryAudio(); await settle()
        check(meter.starts == before+1,"Explicit retry starts a fresh capture attempt")
        check(model.audioFailure == nil,"Explicit retry clears the previous capture failure")
        model.audioSource = "System audio"; meter.finish(); await settle()
        check(!model.audioActive && meter.stops == 2,"A target change during start discards the stale stream")
        // Reconciliation automatically begins the new target after the old one completes.
        check(meter.pending != nil,"Target change schedules the requested replacement capture")
        meter.finish(); await settle()
        check(model.audioActive && model.currentAudioTarget == "system" && !model.audioBusy,"Replacement capture publishes only the current target")
        model.toggleAudio(); await settle()
        check(!model.audioActive && meter.stops == 3,"Disabling active capture stops the stream")
        model.initializedServices = false
        print("All 16 asynchronous capture lifecycle checks passed.")
    }
}
