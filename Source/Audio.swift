import AppKit
import ScreenCaptureKit
import CoreMedia
import AVFoundation
import Combine
import QuartzCore

@MainActor final class AudioEnvelope: ObservableObject {
    static let shared = AudioEnvelope()
    @Published var level = 0.0
    @Published var rhythm = RhythmFrame()
}
struct AudioDSP {
    var smoothed = 0.0
    var bassStates: [Double] = []
    static func rms(_ channels: [[Float]]) -> Double {
        let samples = channels.flatMap { $0 }; guard !samples.isEmpty else { return 0 }
        return sqrt(samples.reduce(0) { $0 + Double($1) * Double($1) } / Double(samples.count))
    }
    mutating func measure(_ channels: [[Float]], sampleRate: Double, bass: Bool, sensitivity: Double, duration: Double) -> Double {
        if bassStates.count != channels.count { bassStates = Array(repeating:0,count:channels.count) }
        let alpha = 1 - exp(-2 * Double.pi * 180 / max(1,sampleRate))
        var energy = 0.0; var count = 0
        for (channel, samples) in channels.enumerated() {
            var low = bassStates[channel]
            for sample in samples {
                let value = Double(sample)
                low += alpha * (value - low)
                let filtered = bass ? low : value
                energy += filtered * filtered; count += 1
            }
            bassStates[channel] = low
        }
        let rms = count > 0 ? sqrt(energy / Double(count)) : 0
        let target = min(1, max(0,rms * (bass ? 10 : 5) * sensitivity))
        let smoothing = 1 - exp(-max(0.001,duration) / (target > smoothed ? 0.035 : 0.22))
        smoothed += (target - smoothed) * smoothing
        return smoothed
    }
}
// Stream ownership/callback delivery is confined to main; DSP state to the serial audio queue.
class AudioMeter: NSObject, SCStreamOutput, SCStreamDelegate, @unchecked Sendable {
    @MainActor var stream: SCStream?
    @MainActor private var processTap: ProcessAudioTap?
    @MainActor var onLevel: ((Double) -> Void)?
    @MainActor var onRhythm: ((RhythmFrame) -> Void)?
    @MainActor var onError: ((String) -> Void)?
    @MainActor var onSamples: (() -> Void)?
    private let queue = DispatchQueue(label:"Auralis.Audio")
    private var dsp = AudioDSP()
    private var rhythm = RhythmFollower()
    private var lastPublished = 0.0
    private var useBass = false
    private var sensitivity = 1.0
    func configure(bass: Bool, sensitivity: Double) { queue.async { self.useBass = bass; self.sensitivity = sensitivity } }
    @MainActor func start(bundleID: String?) async throws {
        guard stream == nil, processTap == nil else { return }
        if #available(macOS 14.2, *) {
            let tap = ProcessAudioTap()
            queue.sync { self.dsp = AudioDSP(); self.rhythm = RhythmFollower(); self.lastPublished = 0 }
            try await tap.start(bundleID:bundleID,queue:queue) { [weak self] channels,rate in
                self?.process(channels,sampleRate:rate,isCurrent:{ meter in meter.processTap === tap })
            }
            processTap = tap; return
        }
        let content = try await SCShareableContent.excludingDesktopWindows(true,onScreenWindowsOnly:true)
        guard let display = content.displays.first else { throw NSError(domain:"Auralis",code:1,userInfo:[NSLocalizedDescriptionKey:"No display is available for audio capture."]) }
        let filter: SCContentFilter
        if let bundleID {
            let apps = content.applications.filter { $0.bundleIdentifier == bundleID }
            guard !apps.isEmpty else { throw NSError(domain:"Auralis",code:2,userInfo:[NSLocalizedDescriptionKey:"Play music in the selected desktop player first."]) }
            filter = SCContentFilter(display:display,including:apps,exceptingWindows:[])
        } else { filter = SCContentFilter(display:display,excludingWindows:[]) }
        let config = SCStreamConfiguration()
        config.width = 2; config.height = 2; config.minimumFrameInterval = CMTime(value:1,timescale:1)
        config.queueDepth = 3; config.showsCursor = false
        config.capturesAudio = true; config.excludesCurrentProcessAudio = true
        config.sampleRate = 48000; config.channelCount = 2
        let capture = SCStream(filter:filter,configuration:config,delegate:self)
        try capture.addStreamOutput(self,type:.audio,sampleHandlerQueue:queue)
        // Register a tiny, discarded screen output so the display stream has a consumer.
        try capture.addStreamOutput(self,type:.screen,sampleHandlerQueue:queue)
        queue.async { self.dsp = AudioDSP(); self.rhythm = RhythmFollower(); self.lastPublished = 0 }
        stream = capture
        do { try await capture.startCapture() }
        catch { if stream === capture { stream = nil }; throw error }
    }
    @MainActor func stop() async {
        if #available(macOS 14.2, *), let processTap { self.processTap = nil; await processTap.stop() }
        let previous = stream; stream = nil
        try? await previous?.stopCapture(); onLevel?(0); onRhythm?(RhythmFrame())
    }
    func stream(_ stream: SCStream,didStopWithError error: Error) {
        DispatchQueue.main.async {
            guard self.stream === stream else { return }
            self.stream = nil; self.onLevel?(0); self.onRhythm?(RhythmFrame()); self.onError?("\(error.localizedDescription) (\((error as NSError).domain) \((error as NSError).code))")
        }
    }
    func stream(_ stream: SCStream,didOutputSampleBuffer buffer: CMSampleBuffer,of type: SCStreamOutputType) {
        guard type == .audio, buffer.isValid, let description = buffer.formatDescription else { return }
        let format = AVAudioFormat(cmAudioFormatDescription:description)
        guard let pcm = AVAudioPCMBuffer(pcmFormat:format,frameCapacity:AVAudioFrameCount(buffer.numSamples)) else { return }
        pcm.frameLength = pcm.frameCapacity
        guard CMSampleBufferCopyPCMDataIntoAudioBufferList(buffer,at:0,frameCount:Int32(buffer.numSamples),into:pcm.mutableAudioBufferList) == noErr,
              let data = pcm.floatChannelData else { return }
        let frames = Int(pcm.frameLength), channelCount = Int(format.channelCount)
        guard frames > 0, channelCount > 0 else { return }
        var channels = Array(repeating:[Float](),count:channelCount)
        for channel in 0..<channelCount {
            if format.isInterleaved { channels[channel] = (0..<frames).map { data[0][$0 * channelCount + channel] } }
            else { channels[channel] = Array(UnsafeBufferPointer(start:data[channel],count:frames)) }
        }
        process(channels,sampleRate:format.sampleRate,isCurrent:{ $0.stream === stream })
    }
    private func process(_ channels: [[Float]],sampleRate: Double,isCurrent: @escaping @MainActor (AudioMeter) -> Bool) {
        guard let frames = channels.first?.count, frames > 0, sampleRate > 0 else { return }
        let level = dsp.measure(channels,sampleRate:sampleRate,bass:useBass,sensitivity:sensitivity,duration:Double(frames)/sampleRate)
        let rawEnergy = min(1,AudioDSP.rms(channels)*5*sensitivity)
        var measuredFrame = rhythm.update(energy:rawEnergy,duration:Double(frames)/sampleRate)
        measuredFrame.timestamp = Date.timeIntervalSinceReferenceDate
        let rhythmFrame = measuredFrame
        let now = CACurrentMediaTime()
        guard now - lastPublished >= 1.0 / 30 else { return }; lastPublished = now
        DispatchQueue.main.async { [weak self] in
            guard let self, isCurrent(self) else { return }
            self.onLevel?(level); self.onRhythm?(rhythmFrame); self.onSamples?()
        }
    }
}
