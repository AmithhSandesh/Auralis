import SwiftUI
import AppKit

/// A moving ribbon follows the rounded bezel itself, so the colors travel
/// around corners rather than rotating a large gradient across the desktop.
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
    var cornerRadius = 16.0
    var notch = CGSize.zero
    var compact: Bool

    var body: some View {
        let a = NSColor(first).usingColorSpace(.deviceRGB) ?? .systemPurple
        let b = NSColor(second).usingColorSpace(.deviceRGB) ?? .systemCyan
        let phase = (time * speed / 10).truncatingRemainder(dividingBy: 1)
        let pulse = audioActive ? 0.76 + min(1, max(0, audioLevel)) * 0.24 : 0.92 + sin(time * 2) * 0.08
        Canvas(rendersAsynchronously: true) { context, size in
            let inset = max(1, thickness * 0.52)
            let rect = CGRect(origin: .zero, size: size).insetBy(dx: inset, dy: inset)
            guard rect.width > 0, rect.height > 0 else { return }
            let perimeter = ScreenEdge(radius:compact ? 18 : cornerRadius,notch:notch).path(in:rect)
            let count = 96
            var pieces: [(Path, Color)] = []
            for i in 0..<count {
                let fraction = Double(i) / Double(count)
                let mix = 0.5 + 0.5 * sin((fraction - phase) * .pi * 6)
                let color = Color(red: a.redComponent * (1 - mix) + b.redComponent * mix,
                                  green: a.greenComponent * (1 - mix) + b.greenComponent * mix,
                                  blue: a.blueComponent * (1 - mix) + b.blueComponent * mix)
                let path = perimeter.trimmedPath(from: fraction, to: min(1, fraction + 1 / Double(count) + 0.00008))
                pieces.append((path, color))
            }
            let intensity = brightness * pulse
            // Blur whole ribbon layers once rather than computing a full-screen conic gradient.
            context.drawLayer { halo in
                halo.addFilter(.blur(radius: max(1, glow * 0.5)))
                halo.opacity = intensity * 0.85
                for (path, color) in pieces { halo.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: thickness + glow * 0.95, lineCap: .butt)) }
            }
            context.drawLayer { bloom in
                bloom.addFilter(.blur(radius: max(1, glow * 0.14)))
                bloom.opacity = intensity
                for (path, color) in pieces { bloom.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: thickness * 2, lineCap: .butt)) }
            }
            for (path, color) in pieces {
                context.stroke(path, with: .color(color.opacity(intensity)), style: StrokeStyle(lineWidth: thickness, lineCap: .butt))
            }
            context.stroke(perimeter, with: .color(.white.opacity(intensity * 0.5)), style: StrokeStyle(lineWidth: max(0.7, thickness * 0.14)))
        }
    }
}
