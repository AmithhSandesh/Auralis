import SwiftUI
import AppKit

enum ArtworkPalette {
    static func colors(_ image: NSImage,vivid: Bool) -> (NSColor,NSColor)? {
        guard let bitmap = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:32,pixelsHigh:32,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0) else { return nil }
        NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:bitmap)
        image.draw(in:NSRect(x:0,y:0,width:32,height:32)); NSGraphicsContext.restoreGraphicsState()
        var bins: [Int:(r:Double,g:Double,b:Double,count:Double)] = [:]
        for y in 0..<32 { for x in 0..<32 {
            guard let c = bitmap.colorAt(x:x,y:y)?.usingColorSpace(.deviceRGB), c.alphaComponent > 0.5, c.brightnessComponent > 0.08 else { continue }
            let key = Int(c.hueComponent * 12) * 16 + Int(c.saturationComponent * 3.99) * 4 + Int(c.brightnessComponent * 3.99)
            let old = bins[key] ?? (0,0,0,0)
            bins[key] = (old.r+Double(c.redComponent),old.g+Double(c.greenComponent),old.b+Double(c.blueComponent),old.count+1)
        } }
        let candidates = bins.values.map { item -> (NSColor,Double) in
            let c = NSColor(calibratedRed:item.r/item.count,green:item.g/item.count,blue:item.b/item.count,alpha:1)
            return (c,item.count * (0.3 + Double(c.saturationComponent) * 0.7) * (0.35 + Double(c.brightnessComponent) * 0.65))
        }.sorted{$0.1 > $1.1}
        guard let first = candidates.first?.0 else { return nil }
        let second = candidates.first { item in
            let d = abs(item.0.hueComponent-first.hueComponent)
            return min(d,1-d) > 0.12 && item.0.saturationComponent > 0.12
        }?.0 ?? NSColor(calibratedHue:first.hueComponent,saturation:first.saturationComponent,brightness:max(0.3,first.brightnessComponent * 0.7),alpha:1)
        func boost(_ c:NSColor) -> NSColor {
            guard vivid else { return c }
            if c.saturationComponent < 0.1 { return NSColor(calibratedWhite:max(0.6,c.brightnessComponent),alpha:1) }
            return NSColor(calibratedHue:c.hueComponent,saturation:max(0.75,c.saturationComponent),brightness:1,alpha:1)
        }
        return (boost(first),boost(second))
    }
}
