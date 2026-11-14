import Foundation
import AppKit
import SwiftUI

enum PresentationTests {
    @MainActor static func run() {
        let check = LyricsTests.check
        let canonical = "Go, go — don't stop now! 世界 नमस्ते"
        let incomplete = LyricLine(time:0,text:canonical,words:[.init(time:0,text:"Go"),.init(time:1,text:"go"),.init(time:2,text:"stop")])
        let rendered = KaraokeText.render(incomplete,time:1.2,base:.white,accent:.cyan)
        check(rendered.string==canonical,"Karaoke retains the entire source line even with incomplete word data")
        let repeated = LyricLine(time:0,text:"One one one",words:[.init(time:0,text:"One"),.init(time:1,text:"one"),.init(time:2,text:"one")])
        check(KaraokeText.render(repeated,time:2.1,base:.white,accent:.cyan).string==repeated.text,"Repeated words and punctuation are not removed or reconstructed")
        let preview = LyricLayout.bounds(in:CGSize(width:700,height:265),preview:true,card:true,location:CGPoint(x:0.5,y:0.53))
        check(preview.width>600 && preview.maxY <= 180,"Preview uses the available width and reserves space for the player")
        let screen = CGSize(width:1440,height:900)
        let upper = LyricLayout.bounds(in:screen,preview:false,card:true,location:CGPoint(x:0.15,y:0.1))
        let lower = LyricLayout.bounds(in:screen,preview:false,card:true,location:CGPoint(x:0.85,y:0.8))
        check(upper.minX>=0 && upper.minY>=64 && lower.maxX<=screen.width && lower.maxY<=screen.height-170,"Dragged lyric layouts remain on screen and clear of the player")
        let long = "Every complete line stays visible while the colors move around the edges and the next line waits beneath it."
        let font = LyricLayout.fittedFont(long,desired:58,width:570,height:90)
        check(LyricLayout.measuredHeight(long,font:font,width:570)<=90 && font>=12,"Long lyric lines wrap and fit instead of using a one-line crop")
        let unicode = "世界の音楽を一緒に楽しもう 你好世界 नमस्ते दुनिया"
        let fitted = LyricLayout.fittedFont(unicode,desired:48,width:600,height:100)
        check(LyricLayout.measuredHeight(unicode,font:fitted,width:600)<=100,"Non-Latin full lyric lines fit the measured layout")
        let values = (0..<60).map { DiscoRibbon.wave(0.27,time:Double($0)*0.05,speed:2,audio:0) }
        check((values.max()! - values.min()!)>0.3 && values.allSatisfy{(0.12...1).contains($0)},"Disco edge bars visibly rise and fall without blank flashes")
        let slow = DiscoRibbon.wave(0.2,time:1.3,speed:0.5,audio:0)
        let fast = DiscoRibbon.wave(0.2,time:1.3,speed:4,audio:0)
        check(abs(slow-fast)>0.05,"Disco flow speed changes the wave motion")
        var legacy = PreferenceSnapshot(); legacy.style = "Ship"
        check(legacy.validated().style=="Karaoke","Legacy word-stack style migrates to full-line karaoke")
        var modern = PreferenceSnapshot(); modern.style = "Glass"; modern.discoSpeed = 4
        check(modern.validated().style=="Glass" && modern.validated().discoSpeed==4,"New lyric styles and faster Disco speeds remain valid saved settings")
        print("All 10 display/motion regression checks passed.")
    }
}
