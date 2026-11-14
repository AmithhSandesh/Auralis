import AppKit
import ScreenCaptureKit
import CoreMedia
import AVFoundation

final class AudioMeter: NSObject, SCStreamOutput, SCStreamDelegate {
    private var stream: SCStream?
    var onLevel: ((Double) -> Void)?
    var onError: ((String) -> Void)?
    @MainActor func start() async throws {
        guard stream == nil else { return }
        let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
        guard let display = content.displays.first else { throw NSError(domain: "Auralis", code: 1, userInfo: [NSLocalizedDescriptionKey: "No display is available for audio capture."]) }
        let config = SCStreamConfiguration()
        config.width = 2; config.height = 2
        config.minimumFrameInterval = CMTime(value: 1, timescale: 1)
        config.capturesAudio = true; config.excludesCurrentProcessAudio = true
        config.sampleRate = 48000; config.channelCount = 2
        let capture = SCStream(filter: SCContentFilter(display: display, excludingWindows: []), configuration: config, delegate: self)
        try capture.addStreamOutput(self, type: .audio, sampleHandlerQueue: DispatchQueue(label: "Auralis.Audio"))
        try await capture.startCapture()
        stream = capture
    }
    @MainActor func stop() async { let capture = stream; stream = nil; try? await capture?.stopCapture(); onLevel?(0) }
    func stream(_ stream: SCStream, didStopWithError error: Error) {
        DispatchQueue.main.async { self.stream = nil; self.onError?(error.localizedDescription) }
    }
    func stream(_ stream: SCStream, didOutputSampleBuffer buffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .audio, buffer.isValid,
              let description = buffer.formatDescription else { return }
        let format = AVAudioFormat(cmAudioFormatDescription: description)
        guard let pcm = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(buffer.numSamples)) else { return }
        pcm.frameLength = pcm.frameCapacity
        let status = CMSampleBufferCopyPCMDataIntoAudioBufferList(buffer, at: 0, frameCount: Int32(buffer.numSamples), into: pcm.mutableAudioBufferList)
        guard status == noErr, let channels = pcm.floatChannelData else { return }
        let count = Int(pcm.frameLength); guard count > 0 else { return }
        var sum: Double = 0
        for i in 0..<count { let value = Double(channels[0][i]); sum += value * value }
        let level = min(1, sqrt(sum / Double(count)) * 5)
        DispatchQueue.main.async { self.onLevel?(level) }
    }
}
