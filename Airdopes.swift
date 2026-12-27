import SwiftUI

struct Airdopes: View {
    let side: CGFloat
    var body: some View {
        Canvas { ctx, _ in
            func point(_ x:CGFloat,_ y:CGFloat) -> CGPoint { CGPoint(x:x,y:y) }
            func tone(_ v:Double) -> Color { Color(red:v,green:v*1.025,blue:v*1.07) }
            func shade(_ p:Path,_ values:[Double],_ a:CGPoint,_ b:CGPoint) {
                ctx.fill(p,with:.linearGradient(Gradient(colors:values.map(tone)),startPoint:a,endPoint:b))
            }
            func oval(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat) -> Path {
                Path(ellipseIn:CGRect(x:x,y:y,width:w,height:h))
            }
            let head = oval(20,4,61,60)
            ctx.fill(head,with:.radialGradient(Gradient(colors:[tone(0.49),tone(0.16),tone(0.035),tone(0.22)]),center:point(63,20),startRadius:0,endRadius:43))
            var tip = Path()
            tip.move(to:point(51,58))
            tip.addCurve(to:point(92,36),control1:point(57,44),control2:point(81,32))
            tip.addCurve(to:point(51,58),control1:point(113,68),control2:point(66,93))
            shade(tip,[0.05,0.21,0.09,0.025],point(91,36),point(83,76))
            ctx.stroke(tip,with:.color(.white.opacity(0.18)),lineWidth:0.6)
            var rim = oval(-23,-5,46,10)
            rim = rim.applying(CGAffineTransform(rotationAngle:-0.49).translatedBy(x:41,y:75))
            ctx.fill(rim,with:.color(tone(0.03)))
            var shell = Path()
            shell.move(to:point(14,116))
            shell.addLine(to:point(14,36))
            shell.addCurve(to:point(70,11),control1:point(14,8),control2:point(57,-8))
            shell.addCurve(to:point(48,53),control1:point(84,33),control2:point(52,40))
            shell.addCurve(to:point(43,77),control1:point(44,59),control2:point(43,64))
            shell.addLine(to:point(43,116))
            shell.addCurve(to:point(14,116),control1:point(43,131),control2:point(14,131))
            shade(shell,[0.38,0.06,0.025,0.18,0.045,0.35,0.06],point(13,0),point(73,5))
            ctx.stroke(shell,with:.color(.white.opacity(0.32)),lineWidth:0.7)
            var face = Path()
            face.move(to:point(15,113))
            face.addLine(to:point(15,33))
            face.addCurve(to:point(67,10),control1:point(20,8),control2:point(59,-3))
            face.addCurve(to:point(37,56),control1:point(77,32),control2:point(38,26))
            face.addLine(to:point(37,114))
            face.addCurve(to:point(15,113),control1:point(37,127),control2:point(15,127))
            shade(face,[0.45,0.18,0.24,0.07,0.105],point(33,2),point(50,106))
            ctx.stroke(face,with:.color(.white.opacity(0.14)),lineWidth:0.6)
            var glint = Path()
            glint.move(to:point(17,34))
            glint.addCurve(to:point(64,8),control1:point(24,16),control2:point(56,-1))
            glint.addQuadCurve(to:point(17,34),control:point(45,7))
            shade(glint,[0.16,0.68,0.24],point(19,29),point(54,6))
            ctx.fill(Path(roundedRect:CGRect(x:25,y:37,width:2,height:6),cornerRadius:1),with:.color(.white.opacity(0.8)))
            ctx.translateBy(x:26,y:106)
            ctx.scaleBy(x:side,y:1)
            var sail = Path()
            sail.addLines([point(-3,-8),point(4,2),point(-3,2),point(-3,-8)])
            sail.addLines([point(-6,3),point(6,3),point(3,7),point(-3,7),point(-6,3)])
            shade(sail,[0.95,0.63,0.9],point(-4,-5),point(5,6))
        }.frame(width:100,height:130)
    }
}
