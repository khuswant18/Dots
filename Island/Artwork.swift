import SwiftUI
import AppKit

struct Pair: View {
    var body: some View {
        ZStack {
            ForEach([-1,1],id:\.self) { i in
                let side = CGFloat(i)
                Airdopes(side:-side)
                    .scaleEffect(x:-side,y:1)
                    .rotationEffect(.degrees(Double(i) * -11))
                    .shadow(color:.white.opacity(0.42),radius:1)
                    .offset(x:side*53)
            }
        }.frame(width:220,height:158)
    }
}
@main struct Render {
    @MainActor static func main() throws {
        _ = NSApplication.shared
        let r = ImageRenderer(content:Pair())
        r.scale = 1.5
        let data = NSBitmapImageRep(cgImage:r.cgImage!).representation(using:.png,properties:[:])!
        try data.write(to:URL(fileURLWithPath:"Pair.png"))
    }
}
