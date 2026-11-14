import SwiftUI
import AppKit

/// Layout is measured against the complete source line, never a shortened word stack.
enum LyricLayout {
    static func bounds(in size: CGSize, preview: Bool, card: Bool, location: CGPoint) -> CGRect {
        let width = min(preview ? 820 : 1080, max(100,size.width * (preview ? 0.9 : 0.84)))
        let top: CGFloat = preview ? 24 : 64
        let bottom: CGFloat = card ? (preview ? 86 : 170) : (preview ? 16 : 32)
        let available = max(60,size.height-top-bottom)
        let height = min(preview ? available : 410,available)
        let x = min(max(width/2 + 12,size.width * location.x),max(width/2 + 12,size.width-width/2-12))
        let y = min(max(top+height/2,size.height * location.y),max(top+height/2,size.height-bottom-height/2))
        return CGRect(x:x-width/2,y:y-height/2,width:width,height:height)
    }
    static func measuredHeight(_ text: String,font: CGFloat,width: CGFloat) -> CGFloat {
        let paragraph = NSMutableParagraphStyle(); paragraph.alignment = .center; paragraph.lineSpacing = font * 0.08
        let face = NSFont.systemFont(ofSize:font,weight:.bold)
        let descriptor = face.fontDescriptor.withDesign(.rounded) ?? face.fontDescriptor
        let actual = NSFont(descriptor:descriptor,size:font) ?? face
        return ceil((text as NSString).boundingRect(with:NSSize(width:max(20,width),height:100_000),options:[.usesLineFragmentOrigin,.usesFontLeading],attributes:[.font:actual,.paragraphStyle:paragraph]).height * 1.12)
    }
    static func fittedFont(_ text: String,desired: CGFloat,width: CGFloat,height: CGFloat) -> CGFloat {
        var low: CGFloat = 7, high = max(7,desired)
        for _ in 0..<12 {
            let mid = (low+high)/2
            if measuredHeight(text,font:mid,width:width) <= height { low = mid } else { high = mid }
        }
        return low
    }
}
enum KaraokeText {
    static func render(_ line: LyricLine,time: Double,base: NSColor,accent: NSColor) -> NSAttributedString {
        // The canonical line is authoritative, even if provider word data is incomplete.
        let result = NSMutableAttributedString(string:line.text,attributes:[.foregroundColor:base])
        let source = line.text as NSString
        var cursor = 0
        for word in line.words {
            let needle = word.text.trimmingCharacters(in:.whitespacesAndNewlines)
            guard !needle.isEmpty,cursor <= source.length else { continue }
            let range = source.range(of:needle,options:[.caseInsensitive],range:NSRange(location:cursor,length:source.length-cursor))
            guard range.location != NSNotFound else { continue }
            cursor = NSMaxRange(range)
            if time >= word.time {
                result.addAttribute(.foregroundColor,value:accent,range:range)
                if word.end.map({time < $0}) ?? (line.words.first(where:{$0.time > word.time}).map{time < $0.time} ?? true) {
                    result.addAttribute(.backgroundColor,value:accent.withAlphaComponent(0.22),range:range)
                }
            }
        }
        return result
    }
}
struct LyricsStage: View {
    @ObservedObject var studio: Studio
    @ObservedObject private var audio = AudioEnvelope.shared
    var index: Int
    var width: CGFloat
    var height: CGFloat
    var lines: [LyricLine]
    var compact = false
    var animationPhase = 0.0
    var body: some View {
        if lines.indices.contains(index) {
            let current = lines[index]
            let padding: CGFloat = compact ? 12 : 26
            let contentWidth = max(80,width-padding*2)
            let contextHeight = height * (compact ? 0.16 : 0.18)
            let currentHeight = max(34,height - padding*2 - contextHeight*2 - (compact ? 16 : 24))
            let font = LyricLayout.fittedFont(current.text,desired:compact ? min(32,studio.fontSize) : studio.fontSize * 1.4,width:contentWidth,height:currentHeight)
            let previous = index > 0 ? lines[index-1].text : ""
            let next = index+1 < lines.count ? lines[index+1].text : ""
            VStack(spacing:compact ? 6 : 10) {
                context(previous,width:contentWidth,height:contextHeight,opacity:studio.style == "Cinema" ? 0.4 : 0.6)
                Text(AttributedString(KaraokeText.render(current,time:studio.position+studio.lyricOffset,base:NSColor(studio.lyricColor),accent:NSColor(studio.highlight))))
                    .font(.system(size:font,weight:.bold,design:.rounded))
                    .multilineTextAlignment(.center).lineSpacing(font * 0.08)
                    .fixedSize(horizontal:false,vertical:true)
                    .frame(width:contentWidth,height:currentHeight,alignment:.center)
                    .shadow(color:["Neon","Aurora"].contains(studio.style) ? studio.colorA.opacity(0.9) : .black.opacity(0.8),radius:["Neon","Aurora"].contains(studio.style) ? 10 + (studio.audioActive ? audio.rhythm.pulse*5 : 0) : 5,y:2)
                context(next,width:contentWidth,height:contextHeight,opacity:0.82)
            }
            .animation(studio.effectiveMotion == "Still" ? nil : .easeInOut(duration:0.3),value:index)
            .padding(padding).frame(width:width,height:height)
            .background { backdrop }
            .overlay(alignment:.bottom) {
                let end = current.end ?? (index+1 < lines.count ? lines[index+1].time : max(current.time+1,studio.track.duration))
                let fraction = max(0,min(1,(studio.position+studio.lyricOffset-current.time)/max(0.1,end-current.time)))
                GeometryReader { geometry in
                    Capsule().fill(.white.opacity(0.1))
                    Capsule().fill(LinearGradient(colors:[studio.colorA,studio.colorB],startPoint:.leading,endPoint:.trailing)).frame(width:geometry.size.width*fraction)
                }.frame(height:2).padding(.horizontal,padding).padding(.bottom,compact ? 6 : 12)
            }
            .overlay {
                if studio.style != "Cinema" { RoundedRectangle(cornerRadius:compact ? 18 : 28).stroke(LinearGradient(colors:[studio.colorA.opacity(0.7),.white.opacity(0.12),studio.colorB.opacity(0.65)],startPoint:.topLeading,endPoint:.bottomTrailing),lineWidth:1) }
            }
        }
    }
    func context(_ text: String,width: CGFloat,height: CGFloat,opacity: Double) -> some View {
        let size = LyricLayout.fittedFont(text,desired:compact ? 12 : min(24,studio.fontSize * 0.56),width:width,height:height)
        return Text(text).font(.system(size:size,weight:.medium,design:.rounded))
            .foregroundStyle(studio.lyricColor.opacity(opacity)).multilineTextAlignment(.center)
            .fixedSize(horizontal:false,vertical:true).frame(width:width,height:height)
            .shadow(color:.black.opacity(0.8),radius:4,y:1)
    }
    @ViewBuilder var backdrop: some View {
        if studio.style == "Aurora" {
            AuroraBackdrop(first:studio.colorA,second:studio.colorB,phase:animationPhase,energy:studio.audioActive ? audio.rhythm.energy : 0.25,compact:compact)
        } else if studio.style == "Glass" {
            RoundedRectangle(cornerRadius:compact ? 18 : 28).fill(.ultraThinMaterial)
                .overlay(RoundedRectangle(cornerRadius:compact ? 18 : 28).fill(.black.opacity(0.28)))
        } else if studio.style == "Neon" {
            RoundedRectangle(cornerRadius:compact ? 18 : 28)
                .fill(LinearGradient(colors:[studio.colorA.opacity(0.26),.black.opacity(0.8),studio.colorB.opacity(0.24)],startPoint:.topLeading,endPoint:.bottomTrailing))
                .shadow(color:studio.colorA.opacity(0.2),radius:20)
        } else if studio.style == "Karaoke" {
            RoundedRectangle(cornerRadius:compact ? 18 : 28).fill(.black.opacity(0.65))
        }
    }
}
struct PlainLyricsStage: View {
    @ObservedObject var studio: Studio
    var width: CGFloat
    var height: CGFloat
    var compact = false
    var body: some View {
        let pages = studio.plainPages
        let page = min(studio.readingPage,max(0,pages.count-1))
        let text = pages.indices.contains(page) ? pages[page] : ""
        let contentWidth = max(80,width - (compact ? 28 : 52))
        let contentHeight = max(30,height - (compact ? 48 : 78))
        let font = LyricLayout.fittedFont(text,desired:compact ? 24 : studio.fontSize * 1.05,width:contentWidth,height:contentHeight)
        VStack(spacing:compact ? 8 : 14) {
            Text(text).font(.system(size:font,weight:.semibold,design:.rounded)).foregroundStyle(studio.lyricColor)
                .multilineTextAlignment(.center).lineSpacing(font * 0.08).fixedSize(horizontal:false,vertical:true)
                .frame(width:contentWidth,height:contentHeight).shadow(color:.black.opacity(0.9),radius:5,y:2)
            Text("Untimed lyrics · \(studio.autoReadPlain ? "Reading pages" : "Manual reader") · \(page+1)/\(max(1,pages.count))")
                .font(.system(size:compact ? 8 : 11,weight:.medium)).foregroundStyle(studio.highlight)
        }.frame(width:width,height:height)
            .background(.black.opacity(0.65),in:RoundedRectangle(cornerRadius:compact ? 18 : 28))
            .overlay(RoundedRectangle(cornerRadius:compact ? 18 : 28).stroke(studio.colorB.opacity(0.45),lineWidth:1))
    }
}

/// Color moves behind a stable dark reading surface; the text itself never warps.
struct AuroraBackdrop: View {
    var first: Color
    var second: Color
    var phase: Double
    var energy: Double
    var compact: Bool
    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            ZStack {
                Color.black.opacity(0.82)
                Ellipse().fill(first.opacity(0.48 + energy*0.15))
                    .frame(width:size.width*0.85,height:size.height*1.5)
                    .blur(radius:compact ? 24 : 48)
                    .position(x:size.width*(0.22+sin(phase*2)*0.16),y:size.height*0.25)
                Ellipse().fill(second.opacity(0.45 + energy*0.15))
                    .frame(width:size.width*0.8,height:size.height*1.3)
                    .blur(radius:compact ? 24 : 48)
                    .position(x:size.width*(0.78+cos(phase*1.7)*0.16),y:size.height*0.85)
                LinearGradient(colors:[.black.opacity(0.1),.black.opacity(0.55),.black.opacity(0.1)],startPoint:.top,endPoint:.bottom)
            }.clipShape(RoundedRectangle(cornerRadius:compact ? 18 : 28))
        }
    }
}
