import SwiftUI
import AppKit

struct Frame: View {
    var t: Double
    let mint = Color(red:0.45,green:1,blue:0.83)
    var body: some View {
        let p = 1-exp(-6*t)*cos(9*t)
        let wave = sin(t*Double.pi/2)
        let fade = min(1,t*6,(4-t)*4)
        ZStack {
            Color(red:0.045,green:0.064,blue:0.086)
            RadialGradient(colors:[mint.opacity(0.29),.clear],center:UnitPoint(x:0.5,y:0.4),startRadius:0,endRadius:175)
            ForEach(0..<3) { i in
                Circle().stroke(mint.opacity(0.2-Double(i)*0.05),lineWidth:0.8)
                    .frame(width:CGFloat(158+i*58))
                    .scaleEffect(0.87+p*0.13+wave*0.035).offset(y:-30)
            }
            ForEach([-1,1],id:\.self) { side in
                let s = Double(side)
                Airdopes(side:s)
                    .scaleEffect(x:s*1.14,y:1.14)
                    .rotationEffect(.degrees(s*(10+28*(1-p)+wave*2)))
                    .shadow(color:.black.opacity(0.42),radius:8,y:9)
                    .offset(x:s*(36+41*p),y:-30+32*(1-p)-4*wave)
                    .opacity(fade)
            }
            VStack(spacing:7) {
                Text("● ● ●   DOTS").tracking(2).font(.system(size:10,weight:.bold)).foregroundStyle(mint)
                Spacer()
                Text("Airdopes 311 Pro").font(.system(size:24,weight:.semibold,design:.rounded)).foregroundStyle(.white)
                Label("Connected",systemImage:"checkmark.circle.fill").font(.system(size:15,weight:.medium)).foregroundStyle(mint)
            }.padding(.vertical,24).opacity(min(fade,max(0,(t-0.12)*4)))
        }.frame(width:360,height:336)
    }
}
@main struct Render {
    @MainActor static func main() throws {
        _ = NSApplication.shared
        for i in 0..<80 {
            let renderer = ImageRenderer(content:Frame(t:Double(i)/20))
            renderer.scale = 1.5
            let data = NSBitmapImageRep(cgImage:renderer.cgImage!).representation(using:.png,properties:[:])!
            try data.write(to:URL(fileURLWithPath:String(format:"frames/%03d.png",i)))
        }
    }
}
