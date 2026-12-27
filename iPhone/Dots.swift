import SwiftUI
import AVFAudio

@main struct DotsApp: App {
    var body: some Scene { WindowGroup { PhoneCard() } }
}

struct PhoneCard: View {
    @Environment(\.scenePhase) var phase
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var show = false
    @State private var active = false
    @State private var sequence = 0
    let mint = Color(red:0.45, green:1, blue:0.83)

    func refresh() {
        active = AVAudioSession.sharedInstance().currentRoute.outputs.contains {
            [.bluetoothA2DP,.bluetoothHFP,.bluetoothLE].contains($0.portType)
                && $0.portName.lowercased().contains("311 pro")
        }
    }

    var body: some View {
        ZStack {
            Color(red:0.03, green:0.045, blue:0.065).ignoresSafeArea()
            VStack(spacing:24) {
                VStack(spacing:12) {
                    Text("● ● ●   DOTS").font(.caption.bold()).tracking(2).foregroundStyle(mint)
                    ZStack {
                        ForEach(0..<3) { i in
                            Circle().stroke(mint.opacity(0.18-Double(i)*0.05))
                                .frame(width:CGFloat(140+48*i)).scaleEffect(show ? 1 : 0.6)
                        }
                        ForEach([-1,1],id: \.self) { side in
                            let s = CGFloat(side)
                            Airdopes(side:s).scaleEffect(x:s,y:1)
                                .rotationEffect(.degrees(Double(s)*(show ? 10 : 38)))
                                .shadow(radius:9,y:10)
                                .offset(x:s*(show ? 68 : 16),y:show ? 0 : 32)
                                .opacity(show ? 1 : 0)
                        }
                    }.frame(height:210)
                    Text("Airdopes 311 Pro").font(.title2.bold())
                    Label(active ? "Connected" : "Not current audio output",systemImage:active ? "checkmark.circle.fill" : "speaker.wave.2")
                        .font(.subheadline).foregroundStyle(active ? mint : Color.secondary)
                }.padding(.vertical,26).frame(maxWidth:354)
                .background(RadialGradient(colors:[mint.opacity(0.24),Color(white:0.08)],center:.center,startRadius:0,endRadius:200))
                .clipShape(RoundedRectangle(cornerRadius:34))
                .overlay(RoundedRectangle(cornerRadius:34).stroke(.white.opacity(0.16)))
                Button("Replay animation",systemImage:"arrow.clockwise") { sequence += 1 }.tint(mint)
            }.padding(16)
        }.preferredColorScheme(.dark)
        .onChange(of:phase) { _,value in if value == .active { sequence += 1 } }
        .onReceive(NotificationCenter.default.publisher(for:AVAudioSession.routeChangeNotification).receive(on:RunLoop.main)) { _ in refresh() }
        .task(id:sequence) {
            refresh()
            show = reduce
            try? await Task.sleep(for:.milliseconds(100))
            guard !Task.isCancelled else { return }
            withAnimation(reduce ? nil : .spring(response:0.68,dampingFraction:0.72)) { show = true }
            try? await Task.sleep(for:.seconds(1))
            refresh()
        }
    }
}
