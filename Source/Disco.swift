import SwiftUI
import AppKit

/// Fast color chases plus rising/falling edge bars. The unmetered wave is
/// explicitly a visual animation; real audio contributes energy when enabled.
struct DiscoRibbon: View {
    var first: Color
    var second: Color
    var time: Double
    var speed: Double
    var thickness: Double
    var glow: Double
    var brightness: Double
    var audioLevel: Double
    var audioActive: Bool
    var rhythm = RhythmFrame()
    var chasePhase: Double? = nil
    var cornerRadius = 16.0
    var notch = CGSize.zero
    var compact: Bool
    static func wave(_ position: Double,time: Double,speed: Double,audio: Double) -> Double {
        let travel = time * min(2.2,max(0.3,speed)*0.65)
        let a = (sin(position * .pi * 10 - travel * 4) + 1) * 0.5
        let b = (sin(position * .pi * 23 + travel * 2.2) + 1) * 0.5
        return min(1,max(0.12,0.14 + a*0.52 + b*0.20 + audio*0.22))
    }
    var body: some View {
        let a = NSColor(first).usingColorSpace(.deviceRGB) ?? .systemPurple
        let b = NSColor(second).usingColorSpace(.deviceRGB) ?? .systemCyan
        let phase = (chasePhase ?? time * speed / 3).truncatingRemainder(dividingBy:1)
        let motionTime = audioActive ? (chasePhase ?? time)*3/max(0.5,speed) : time
        let energy = audioActive ? min(1,max(0,audioLevel)) : 0
        Canvas(rendersAsynchronously:true) { context,size in
            let inset = max(1,thickness * 0.52)
            let rect = CGRect(origin:.zero,size:size).insetBy(dx:inset,dy:inset)
            guard rect.width > 10,rect.height > 10 else { return }
            let perimeter = ScreenEdge(radius:compact ? 18 : cornerRadius,notch:notch).path(in:rect)
            func color(_ fraction: Double) -> Color {
                let mix = 0.5 + 0.5 * sin((fraction - phase) * .pi * 8)
                return Color(red:a.redComponent*(1-mix)+b.redComponent*mix,green:a.greenComponent*(1-mix)+b.greenComponent*mix,blue:a.blueComponent*(1-mix)+b.blueComponent*mix)
            }
            var bars: [(Path,Color)] = []
            let gap: CGFloat = compact ? 11 : 15
            let barWidth: CGFloat = compact ? 3.5 : max(4,min(8,thickness*0.7))
            let reach: CGFloat = (compact ? min(38,18 + glow*0.45) : min(125,30 + glow*1.15)) * (audioActive ? 0.35 + energy*0.65 + rhythm.pulse*0.4 : 1)
            let corner = max(20,cornerRadius+4)
            let perimeterLength = max(1,2 * (rect.width+rect.height))
            for x in stride(from:rect.minX+corner,through:rect.maxX-corner,by:gap) {
                let t = Double((x-rect.minX)/perimeterLength)
                let height = 5 + reach * Self.wave(t,time:motionTime,speed:speed,audio:energy)
                if notch.width == 0 || abs(x-rect.midX) > notch.width/2+10 {
                    bars.append((Path(roundedRect:CGRect(x:x-barWidth/2,y:rect.minY,width:barWidth,height:height),cornerRadius:barWidth/2),color(t)))
                }
                let bottom = Double((rect.width+rect.height+rect.maxX-x)/perimeterLength)
                let lowerHeight = 5 + reach * Self.wave(bottom,time:motionTime,speed:speed,audio:energy)
                bars.append((Path(roundedRect:CGRect(x:x-barWidth/2,y:rect.maxY-lowerHeight,width:barWidth,height:lowerHeight),cornerRadius:barWidth/2),color(bottom)))
            }
            for y in stride(from:rect.minY+corner,through:rect.maxY-corner,by:gap) {
                let right = Double((rect.width+y-rect.minY)/perimeterLength)
                let left = Double((2*rect.width+rect.height+rect.maxY-y)/perimeterLength)
                let rw = 5 + reach * Self.wave(right,time:motionTime,speed:speed,audio:energy)
                let lw = 5 + reach * Self.wave(left,time:motionTime,speed:speed,audio:energy)
                bars.append((Path(roundedRect:CGRect(x:rect.maxX-rw,y:y-barWidth/2,width:rw,height:barWidth),cornerRadius:barWidth/2),color(right)))
                bars.append((Path(roundedRect:CGRect(x:rect.minX,y:y-barWidth/2,width:lw,height:barWidth),cornerRadius:barWidth/2),color(left)))
            }
            let intensity = brightness * (0.82 + energy*0.18)
            context.drawLayer { halo in
                halo.addFilter(.blur(radius:compact ? 5 : max(5,glow*0.18)))
                halo.opacity = intensity * 0.8
                for (path,color) in bars { halo.fill(path,with:.color(color)) }
            }
            context.drawLayer { core in
                core.opacity = intensity
                for (path,color) in bars { core.fill(path,with:.color(color)) }
                for i in 0..<112 {
                    let fraction = Double(i)/112
                    let piece = perimeter.trimmedPath(from:fraction,to:min(1,fraction+1/112.0+0.0001))
                    core.stroke(piece,with:.color(color(fraction)),style:StrokeStyle(lineWidth:max(2,thickness*0.65),lineCap:.butt))
                }
            }
            // Layered comet trails orbit the actual rounded/notched perimeter.
            for comet in 0..<3 {
                let head = (phase + Double(comet)/3).truncatingRemainder(dividingBy:1)
                for segment in 0..<18 {
                    let start = (head - Double(segment)*0.004 + 1).truncatingRemainder(dividingBy:1)
                    let path = perimeter.trimmedPath(from:start,to:min(1,start+0.004))
                    let opacity = (1-Double(segment)/18)*intensity
                    context.stroke(path,with:.color((comet % 2 == 0 ? first : second).opacity(opacity)),style:StrokeStyle(lineWidth:thickness*(1.5 + rhythm.pulse*0.8),lineCap:.round))
                    if segment < 3 { context.stroke(path,with:.color(.white.opacity(opacity*0.8)),style:StrokeStyle(lineWidth:max(1,thickness*0.3),lineCap:.round)) }
                }
            }
            context.stroke(perimeter,with:.color(.white.opacity(intensity*0.5)),style:StrokeStyle(lineWidth:0.8))
        }
    }
}
