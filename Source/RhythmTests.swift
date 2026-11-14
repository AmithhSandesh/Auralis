import Foundation

enum RhythmTests {
    @MainActor static func run() {
        let check = LyricsTests.check
        func sequence(period:Double,amplitude:Double = 0.5) -> RhythmFrame {
            var follower = RhythmFollower()
            for step in 0..<2400 {
                let time = Double(step)*0.01
                let hit = time.truncatingRemainder(dividingBy:period)<0.05
                _ = follower.update(energy:hit ? amplitude : 0.02,duration:0.01)
            }
            return follower.frame
        }
        let slow = sequence(period:1.2), fast = sequence(period:0.32)
        check(fast.rate > slow.rate*1.5,"Frequent musical onsets rotate faster than sparse onsets at equal peak loudness")
        var follower = RhythmFollower()
        for _ in 0..<1000 { _ = follower.update(energy:0.5,duration:0.01) }
        let steady = follower.frame
        check(steady.activity < 0.1,"Sustained loud audio is not mistaken for a fast beat")
        for _ in 0..<800 { _ = follower.update(energy:0,duration:0.01) }
        check(follower.frame.rate < 0.15 && follower.frame.pulse < 0.001,"Silence settles to gentle motion without residual beat flashes")
        let phase = follower.frame.phase
        _ = follower.update(energy:1,duration:0.01)
        check(follower.frame.phase >= phase && follower.frame.phase-phase<0.03,"Audio speed changes integrate continuously without phase jumps")
        _ = follower.update(energy:.nan,duration:0.01)
        check(follower.frame.rate.isFinite && follower.frame.energy.isFinite,"Invalid audio energy cannot poison the visual clock")
        var music = Track(); music.app = "Music"; music.playing = true
        var spotify = Track(); spotify.app = "Spotify"; spotify.playing = false
        check(PlayerSelection.choose([spotify,music],current:"Spotify",frontmost:nil)?.app == "Music","Playing Apple Music wins over paused Spotify")
        music.playing = false; spotify.playing = true
        check(PlayerSelection.choose([spotify,music],current:"Music",frontmost:nil)?.app == "Spotify","Playing Spotify wins over paused Apple Music")
        music.playing = true
        check(PlayerSelection.choose([spotify,music],current:"Music",frontmost:nil)?.app == "Music","Both playing retains the current player without oscillation")
        check(PlayerSelection.choose([spotify,music],current:"Music",frontmost:"Spotify")?.app == "Spotify","Foreground playing app takes over when both players run")
        check(PlayerSelection.choose([],current:"Music",frontmost:nil) == nil,"No running player clears the selection")
        var p = PreferenceSnapshot(); p.style = "Aurora"
        check(p.validated().style == "Aurora","Aurora presentation survives settings validation")
        print("All 11 rhythm/player regression checks passed.")
    }
}
