import AppKit
import SwiftUI
import Foundation

enum RegressionTests {
    @MainActor static func run() {
        let check = LyricsTests.check
        let suite = "local.auralis.regression.\(UUID().uuidString)"
        let store = UserDefaults(suiteName:suite)!
        defer { store.removePersistentDomain(forName:suite) }
        let expected: [String:[Double]] = ["primary":[0.1,0.2,0.3],"secondary":[0.3,0.4,0.5],"lyricColor":[0.6,0.7,0.8],"highlight":[0.9,0.8,0.7]]
        for (key,value) in expected { store.set(value,forKey:key) }
        let model = Studio(defaults:store)
        for (key,value) in [("primary",model.primary),("secondary",model.secondary),("lyricColor",model.lyricColor),("highlight",model.highlight)] {
            let c = NSColor(value).usingColorSpace(.deviceRGB)!
            let rgb = [Double(c.redComponent),Double(c.greenComponent),Double(c.blueComponent)]
            check(zip(rgb,expected[key]!).allSatisfy{abs($0-$1)<0.001},"Restore \(key) without overwriting other saved colors")
        }
        model.discoSpeed = 1.75; model.style = "Neon"; model.horizontal = 0.63
        model.profiles["test-display"] = .init(lights:false,lyrics:true,card:false,horizontal:0.4,vertical:0.6)
        let restored = Studio(defaults:store)
        var roundTrip = restored.snapshot(); let original = model.snapshot()
        let colorsMatch = zip(roundTrip.primary+roundTrip.secondary+roundTrip.lyricColor+roundTrip.highlight,original.primary+original.secondary+original.lyricColor+original.highlight).allSatisfy { abs($0-$1)<0.0001 }
        roundTrip.primary = original.primary; roundTrip.secondary = original.secondary; roundTrip.lyricColor = original.lyricColor; roundTrip.highlight = original.highlight
        check(colorsMatch && roundTrip == original,"All preferences survive a full model relaunch round trip")
        let query = LyricQuery(title:"Original Example",artist:"Earth, Wind & Fire",album:"",duration:180)
        let wrong = LyricsRecord(trackName:"Original Example",artistName:"Earth",albumName:"",duration:180,syncedLyrics:nil,plainLyrics:"Original sample",instrumental:false)
        check(SongMatch.score(wrong,for:query)==nil && SongMatch.mainArtist("Simon & Garfunkel")=="Simon & Garfunkel","Preserve band identities and reject truncated-artist matches")
        let a = Track(title:"Original",artist:"Example",album:"Album",duration:180,app:"Music",identifier:"A")
        let b = Track(title:"Original",artist:"Example",album:"Album",duration:240,app:"Spotify",identifier:"B")
        check(a.key != b.key,"Player and recording differences invalidate song identity")
        model.setTrack(a,fetch:false); let oldGeneration = model.lookupGeneration
        model.lyricOffset = 0.8
        let sample = LyricsResult(lines:[.init(time:0,text:"Original sample",words:[])],plain:"",source:"Fixture",instrumental:false,fetchedAt:Date())
        model.setTrack(b,fetch:false)
        check(model.lyricOffset==0,"A different recording/player does not inherit another recording’s offset")
        check(!model.acceptLyrics(sample,key:a.key,generation:oldGeneration) && model.lines.isEmpty,"Actual model refuses a late response after switching players/recordings")
        let other = Track(title:"Other",artist:"Example",album:"Album",duration:180,app:"Music",identifier:"C")
        model.setTrack(other,fetch:false); check(model.lyricOffset==0,"A timing offset does not leak into a different song")
        model.setTrack(a,fetch:false); check(abs(model.lyricOffset-0.8)<0.001,"Per-song timing is restored on return")
        let now = Date(timeIntervalSince1970:1_000_000)
        check(abs(LyricsClient.retryDate("120",now:now).timeIntervalSince(now)-121)<0.001,"Numeric Retry-After honored")
        let formatter = DateFormatter(); formatter.locale = Locale(identifier:"en_US_POSIX"); formatter.timeZone = TimeZone(secondsFromGMT:0); formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss z"
        let future = now.addingTimeInterval(600)
        check(LyricsClient.retryDate(formatter.string(from:future),now:now)>=future,"HTTP-date Retry-After honored for both providers")
        let silence = Array(repeating:Float(0),count:480)
        let signal = Array(repeating:Float(0.4),count:480)
        var stereoLeft = AudioDSP(), stereoRight = AudioDSP()
        let leftLevel = stereoLeft.measure([signal,silence],sampleRate:48000,bass:false,sensitivity:1,duration:0.01)
        let rightLevel = stereoRight.measure([silence,signal],sampleRate:48000,bass:false,sensitivity:1,duration:0.01)
        check(abs(leftLevel-rightLevel)<0.0001 && rightLevel>0,"Stereo right-only signal produces equal measured energy in the actual processor")
        var envelope = AudioDSP()
        let attack = envelope.measure([signal,signal],sampleRate:48000,bass:false,sensitivity:1,duration:0.01)
        let decay = envelope.measure([silence,silence],sampleRate:48000,bass:false,sensitivity:1,duration:0.01)
        check(attack>0 && decay>0 && decay<attack,"Audio attack/release is smoothed instead of flickering")
        let low = (0..<4800).map { Float(sin(Double($0)*2 * .pi * 60/48000)*0.5) }
        let high = (0..<4800).map { Float(sin(Double($0)*2 * .pi * 4000/48000)*0.5) }
        var bassLow = AudioDSP(), bassHigh = AudioDSP()
        check(bassLow.measure([low],sampleRate:48000,bass:true,sensitivity:0.4,duration:0.1)>bassHigh.measure([high],sampleRate:48000,bass:true,sensitivity:0.4,duration:0.1)*2,"Bass mode emphasizes low-frequency energy")
        let yaml = """
        version: '1.0'
        metadata:
          title: Original sample
          artist: Example
        lines:
          - text: 'Hello 世界'
            start_ms: 1000
            end_ms: 3000
            words:
              - text: 'Hello '
                start_ms: 1000
                end_ms: 1500
              - text: '世界'
                start_ms: 1600
                end_ms: 3000
        """
        let decoded = LyricsfileReader.read(yaml)
        check(decoded?.lines.first?.words.count==2 && decoded?.lines.first?.words.map(\.text).joined()=="Hello 世界","Online Lyricsfile words preserve Unicode, spaces and real timing")
        check(decoded?.lines.first?.end==3 && decoded?.lines.first?.words.last?.end==3,"Lyric line and word end times are retained")
        check(LyricsfileReader.read("version: [bad\nmetadata: []")==nil,"Malformed YAML fails safely")
        let wordRecord = LyricsRecord(trackName:"Original sample",artistName:"Example",albumName:nil,duration:3,syncedLyrics:nil,plainLyrics:"Hello 世界",instrumental:false,id:1,lyricsfile:yaml,hasWordSync:true)
        model.applyLyrics(LyricsClient.convert(wordRecord),cached:false)
        check(model.lines.first?.words.count==2 && model.plainLyrics.isEmpty,"Real word results reach the model without displaying untimed reading controls")
        model.setTrack(a,fetch:false); model.card = false; model.lyrics = false; model.motion = "Still"
        check(!model.needsFrames,"Static lighting with no changing content stops its frame clock")
        model.motion = "Disco"; model.reduceMotion = true; model.respectReduceMotion = true
        check(model.effectiveMotion=="Still" && !model.needsFrames,"Reduce Motion supplies a static alternative")
        model.presentationMode = true
        check(!model.shouldShow && !model.audioCanRun,"Presentation mode suspends overlays and audio")
        model.presentationMode = false; model.locked = true; model.audioRequested = true
        check(!model.audioCanRun,"Locked state cannot keep audio capture active")
        model.locked = false; model.reduceMotion = false; model.applyScene("Disco"); model.vividPreset()
        check(model.motion=="Disco" && model.brightness==1,"Presets apply and vivid adjustment preserves Disco")
        model.motion = "Music"; model.track.playing = true; model.vividPreset()
        check(model.motion == "Music" && model.audioCanRun,"Vivid appearance adjustment preserves Music mode and eligible audio response")
        model.motion = "Still"; model.vividPreset()
        check(model.motion == "Still" && !model.audioCanRun,"Vivid appearance adjustment preserves intentionally static lighting")
        var bad = model.snapshot(); bad.brightness = 100; bad.glow = -9; bad.primary = [0,1]; bad.pauseShortcut = "invalid"
        let safe = bad.validated()
        check(safe.brightness==1 && safe.glow==0 && safe.primary.count==3 && safe.pauseShortcut=="Command Shift L","Imported settings validate bounds and supported values")
        model.energySaving = false; model.lowPower = false; model.onBattery = true
        check(abs(model.animationInterval - 1.0/15)<0.0001,"Battery power reduces the render rate even with manual energy saver off")
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent("auralis-import-regression-\(UUID().uuidString)",isDirectory:true)
        let legacyModel = Studio(defaults:store,cacheDirectory:temp)
        legacyModel.setTrack(a,fetch:false)
        let legacy = legacyModel.lyricURL(for:"\(a.artist)|\(a.title)|\(a.album)")
        try! "[00:01]Original legacy import".write(to:legacy,atomically:true,encoding:.utf8)
        legacyModel.loadLyrics()
        check(legacyModel.lines.first?.text=="Original legacy import","Legacy lyric imports remain readable after identity migration")
        legacyModel.shutdown(); try? FileManager.default.removeItem(at:temp)
        let path = ScreenEdge(radius:16,notch:CGSize(width:180,height:32)).path(in:CGRect(x:0,y:0,width:1440,height:900))
        check(!path.contains(CGPoint(x:720,y:10)) && path.contains(CGPoint(x:720,y:50)),"Notch contour excludes camera area while retaining display content")
        model.shutdown(); restored.shutdown()
        print("All 31 reliability/product regression checks passed.")
    }
}
