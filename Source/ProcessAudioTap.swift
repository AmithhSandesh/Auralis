import Foundation
import AppKit
import CoreAudio
import AudioToolbox

/// Audio-only backend: no display/window enumeration or screen stream.
private final class AudioHALResult<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<T,Error>?
    init(_ continuation: CheckedContinuation<T,Error>) { self.continuation = continuation }
    func finish(_ result: Result<T,Error>) -> Bool {
        lock.lock(); let pending = continuation; continuation = nil; lock.unlock()
        guard let pending else { return false }; pending.resume(with:result); return true
    }
}
final class AudioHALWorker: @unchecked Sendable {
    private let queue = DispatchQueue(label:"Auralis.AudioHAL")
    func run<T>(timeout: Double = 8,_ work: @escaping () throws -> T,abandoned: (() -> Void)? = nil) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            let result = AudioHALResult(continuation)
            let deadline = DispatchWorkItem {
                _ = result.finish(.failure(NSError(domain:"Auralis.AudioHAL",code:4,userInfo:[NSLocalizedDescriptionKey:"The audio device did not respond in time. Start music, check audio permission, then Retry audio."])))
            }
            DispatchQueue.global().asyncAfter(deadline:.now()+max(0.001,timeout),execute:deadline)
            queue.async {
                let value = Result { try work() }
                if !result.finish(value) { abandoned?() }
                deadline.cancel()
            }
        }
    }
}
final class ProcessAudioTap: @unchecked Sendable {
    private let worker = AudioHALWorker()
    private var tap: AudioObjectID = 0
    private var aggregate: AudioObjectID = 0
    private var io: AudioDeviceIOProcID?
    @available(macOS 14.2, *)
    func start(bundleID: String?,queue: DispatchQueue,samples: @escaping @Sendable ([[Float]],Double) -> Void) async throws {
        try await worker.run({ try self.startBlocking(bundleID:bundleID,queue:queue,samples:samples) },abandoned:{ self.stopBlocking() })
    }
    @available(macOS 14.2, *)
    private func startBlocking(bundleID: String?,queue: DispatchQueue,samples: @escaping @Sendable ([[Float]],Double) -> Void) throws {
        precondition(!Thread.isMainThread,"Core Audio HAL must not block the app UI")
        func checked(_ status: OSStatus,_ operation: String) throws {
            if status != noErr { throw NSError(domain:"Auralis.AudioTap",code:Int(status),userInfo:[NSLocalizedDescriptionKey:"\(operation) failed (\(status)). Check System Audio Recording Only permission."]) }
        }
        let description: CATapDescription
        if let bundleID {
            if #available(macOS 26.0, *) {
                description = CATapDescription(stereoMixdownOfProcesses:[])
                description.bundleIDs = [bundleID]
            } else {
                guard let app = NSRunningApplication.runningApplications(withBundleIdentifier:bundleID).first else { throw NSError(domain:"Auralis.AudioTap",code:1,userInfo:[NSLocalizedDescriptionKey:"Start playback in the selected desktop music app first."]) }
                var pid = app.processIdentifier
                var object = AudioObjectID(0), size = UInt32(MemoryLayout<AudioObjectID>.size)
                var address = AudioObjectPropertyAddress(mSelector:kAudioHardwarePropertyTranslatePIDToProcessObject,mScope:kAudioObjectPropertyScopeGlobal,mElement:kAudioObjectPropertyElementMain)
                try checked(AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject),&address,UInt32(MemoryLayout<pid_t>.size),&pid,&size,&object),"Music process lookup")
                guard object != 0 else { throw NSError(domain:"Auralis.AudioTap",code:2,userInfo:[NSLocalizedDescriptionKey:"No audio process for this player yet. Start music, then Retry audio."]) }
                description = CATapDescription(stereoMixdownOfProcesses:[object])
            }
        } else { description = CATapDescription(stereoGlobalTapButExcludeProcesses:[]) }
        description.name = "Auralis live music response"; description.uuid = UUID()
        description.isPrivate = true; description.muteBehavior = .unmuted
        do {
            try checked(AudioHardwareCreateProcessTap(description,&tap),"Audio-only permission/tap")
            var format = AudioStreamBasicDescription()
            var address = AudioObjectPropertyAddress(mSelector:kAudioTapPropertyFormat,mScope:kAudioObjectPropertyScopeGlobal,mElement:kAudioObjectPropertyElementMain)
            var size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
            try checked(AudioObjectGetPropertyData(tap,&address,0,nil,&size,&format),"Audio format")
            guard format.mFormatID == kAudioFormatLinearPCM, format.mBitsPerChannel == 32,
                  format.mFormatFlags & kAudioFormatFlagIsFloat != 0 else { throw NSError(domain:"Auralis.AudioTap",code:3,userInfo:[NSLocalizedDescriptionKey:"Unsupported audio tap format."]) }
            let sampleRate = format.mSampleRate
            let composition: [String:Any] = [
                kAudioAggregateDeviceNameKey:"Auralis private audio meter",
                kAudioAggregateDeviceUIDKey:"local.auralis.audio.\(UUID().uuidString)",
                kAudioAggregateDeviceIsPrivateKey:true,
                kAudioAggregateDeviceTapAutoStartKey:true,
                kAudioAggregateDeviceTapListKey:[[kAudioSubTapUIDKey:description.uuid.uuidString,kAudioSubTapDriftCompensationKey:true]]
            ]
            try checked(AudioHardwareCreateAggregateDevice(composition as CFDictionary,&aggregate),"Private audio device")
            try checked(AudioDeviceCreateIOProcIDWithBlock(&io,aggregate,queue) { _,input,_,_,_ in
                let buffers = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating:input))
                var channels: [[Float]] = []
                for buffer in buffers {
                    guard let data = buffer.mData else { continue }
                    let count = Int(buffer.mNumberChannels)
                    guard count > 0 && count <= 32 else { continue }
                    let frames = Int(buffer.mDataByteSize)/MemoryLayout<Float>.size/count
                    guard frames > 0 && frames <= 65_536 else { continue }
                    let values = data.assumingMemoryBound(to:Float.self)
                    for channel in 0..<count { channels.append((0..<frames).map { values[$0*count+channel] }) }
                }
                if !channels.isEmpty { samples(channels,sampleRate) }
            },"Audio callback")
            try checked(AudioDeviceStart(aggregate,io),"Start audio-only capture")
        } catch { stopBlocking(); throw error }
    }
    @available(macOS 14.2, *) func stop() async {
        try? await worker.run { self.stopBlocking() }
    }
    @available(macOS 14.2, *) private func stopBlocking() {
        if aggregate != 0 {
            if let io { AudioDeviceStop(aggregate,io); AudioDeviceDestroyIOProcID(aggregate,io) }
            AudioHardwareDestroyAggregateDevice(aggregate)
        }
        if tap != 0 { AudioHardwareDestroyProcessTap(tap) }
        io = nil; aggregate = 0; tap = 0
    }
}
