import SwiftUI
import AppKit

struct ScreenEdge: InsettableShape {
    var radius: CGFloat
    var notch: CGSize = .zero
    var insetAmount: CGFloat = 0
    func inset(by amount: CGFloat) -> Self { var result = self; result.insetAmount += amount; return result }
    func path(in bounds: CGRect) -> Path {
        let r = bounds.insetBy(dx:insetAmount,dy:insetAmount)
        guard r.width > 0, r.height > 0 else { return Path() }
        let c = max(0,min(radius,min(r.width,r.height)/2))
        guard notch.width > 0, notch.height > 0, notch.width < r.width - c*2 - 16 else { return Path(roundedRect:r,cornerRadius:c) }
        let left = r.midX - notch.width/2 - insetAmount
        let right = r.midX + notch.width/2 + insetAmount
        let depth = min(r.height*0.2,notch.height + insetAmount)
        let bend = min(8,depth/2)
        var p = Path()
        p.move(to:CGPoint(x:r.minX+c,y:r.minY))
        p.addLine(to:CGPoint(x:left,y:r.minY))
        p.addLine(to:CGPoint(x:left,y:r.minY+depth-bend))
        p.addQuadCurve(to:CGPoint(x:left+bend,y:r.minY+depth),control:CGPoint(x:left,y:r.minY+depth))
        p.addLine(to:CGPoint(x:right-bend,y:r.minY+depth))
        p.addQuadCurve(to:CGPoint(x:right,y:r.minY+depth-bend),control:CGPoint(x:right,y:r.minY+depth))
        p.addLine(to:CGPoint(x:right,y:r.minY)); p.addLine(to:CGPoint(x:r.maxX-c,y:r.minY))
        p.addQuadCurve(to:CGPoint(x:r.maxX,y:r.minY+c),control:CGPoint(x:r.maxX,y:r.minY))
        p.addLine(to:CGPoint(x:r.maxX,y:r.maxY-c)); p.addQuadCurve(to:CGPoint(x:r.maxX-c,y:r.maxY),control:CGPoint(x:r.maxX,y:r.maxY))
        p.addLine(to:CGPoint(x:r.minX+c,y:r.maxY)); p.addQuadCurve(to:CGPoint(x:r.minX,y:r.maxY-c),control:CGPoint(x:r.minX,y:r.maxY))
        p.addLine(to:CGPoint(x:r.minX,y:r.minY+c)); p.addQuadCurve(to:CGPoint(x:r.minX+c,y:r.minY),control:CGPoint(x:r.minX,y:r.minY))
        p.closeSubpath(); return p
    }
    @MainActor static func notch(on id: String) -> CGSize {
        guard !id.isEmpty, let screen = NSScreen.screens.first(where:{DisplayChoice.id(for:$0)==id}),
              screen.safeAreaInsets.top > 0, let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea else { return .zero }
        return CGSize(width:max(0,right.minX-left.maxX),height:screen.safeAreaInsets.top)
    }
}
