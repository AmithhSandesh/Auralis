import Foundation

/// Local onset/activity follower, not a claimed BPM or song-tempo service.
struct RhythmFrame {
    var energy = 0.0
    var pulse = 0.0
    var activity = 0.0
    var rate = 0.18
    var phase = 0.0
    var timestamp = 0.0
    func phase(at time: Double) -> Double { phase + min(0.15,max(0,time-timestamp))*rate }
}
struct RhythmFollower {
    var frame = RhythmFrame()
    private var average = 0.0
    private var previous = 0.0
    private var elapsed = 0.0
    private var lastOnset = -10.0
    private var intervals: [Double] = []
    mutating func update(energy: Double,duration: Double) -> RhythmFrame {
        let dt = min(0.1,max(0.001,duration))
        let e = min(1,max(0,energy.isFinite ? energy : 0))
        elapsed += dt
        average += (e-average)*(1-exp(-dt/0.8))
        let onset = e > 0.045 && e > average*1.28 && e-previous > max(0.012,average*0.09) && elapsed-lastOnset > 0.22
        frame.pulse *= exp(-dt/0.18)
        if onset {
            let interval = elapsed-lastOnset
            if (0.23...2.5).contains(interval) { intervals.append(interval); if intervals.count>6 { intervals.removeFirst() } }
            lastOnset = elapsed; frame.pulse = min(1,0.55+e)
        }
        if elapsed-lastOnset > 3 { intervals.removeAll() }
        let frequency = intervals.isEmpty ? 0 : 1/(intervals.reduce(0,+)/Double(intervals.count))
        let activity = e < 0.015 ? 0 : min(1,max(0,(frequency-0.35)/2.8))
        frame.activity += (activity-frame.activity)*(1-exp(-dt/0.65))
        let target = 0.10 + average*0.35 + frame.activity*1.8
        frame.rate += (target-frame.rate)*(1-exp(-dt/0.6))
        frame.phase += frame.rate*dt
        frame.energy = e; previous = e
        return frame
    }
}

enum PlayerSelection {
    static func choose(_ tracks: [Track],current: String,frontmost: String?) -> Track? {
        let playing = tracks.filter(\.playing)
        return playing.first(where:{$0.app == frontmost}) ?? playing.first(where:{$0.app == current}) ?? playing.first ?? tracks.first(where:{$0.app == current}) ?? tracks.first
    }
}
