import Cocoa
import SwiftUI
import CoreAudio

typealias Outputs = [String:String]

func read<T>(_ id: AudioObjectID, _ key: AudioObjectPropertySelector, _ initial: T,
             scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> T? {
    var address = AudioObjectPropertyAddress(mSelector:key,mScope:scope,mElement:0)
    var size = UInt32(MemoryLayout<T>.size)
    var result = initial
    let status = withUnsafeMutableBytes(of:&result) {
        AudioObjectGetPropertyData(id,&address,0,nil,&size,$0.baseAddress!)
    }
    return status == noErr ? result : nil
}

func label(_ id: AudioObjectID, _ key: AudioObjectPropertySelector) -> String? {
    let empty: Unmanaged<CFString>? = nil
    guard let ref = read(id,key,empty) ?? nil else { return nil }
    return ref.takeRetainedValue() as String
}

func outputs() -> Outputs? {
    var address = AudioObjectPropertyAddress(mSelector:kAudioHardwarePropertyDevices,
        mScope:kAudioObjectPropertyScopeGlobal,mElement:0)
    let system = AudioObjectID(kAudioObjectSystemObject)
    var size: UInt32 = 0
    guard AudioObjectGetPropertyDataSize(system,&address,0,nil,&size) == noErr, size > 0 else { return nil }
    var ids = [AudioObjectID](repeating:0,count:Int(size)/4)
    guard AudioObjectGetPropertyData(system,&address,0,nil,&size,&ids) == noErr else { return nil }
    var devices = Outputs()
    for id in ids {
        guard let transport = read(id,kAudioDevicePropertyTransportType,UInt32(0)),
              [UInt32(kAudioDeviceTransportTypeBluetooth),UInt32(kAudioDeviceTransportTypeBluetoothLE)].contains(transport)
        else { continue }
        var streams = AudioObjectPropertyAddress(mSelector:kAudioDevicePropertyStreams,
            mScope:kAudioDevicePropertyScopeOutput,mElement:0)
        var bytes: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(id,&streams,0,nil,&bytes) == noErr, bytes > 0,
              let uid = label(id,kAudioDevicePropertyDeviceUID),
              let name = label(id,kAudioObjectPropertyName) else { continue }
        devices[uid] = name
    }
    return devices
}

// Allow a brief audio profile change without treating it as a reconnect.
struct Tracker {
    var seen = [String:Date]()
    mutating func update(_ devices: Outputs, at now: Date) -> [String] {
        seen = seen.filter { now.timeIntervalSince($0.value) < 1.5 }
        let added = devices.keys.filter { seen[$0] == nil }
        for id in devices.keys { seen[id] = now }
        return added.sorted()
    }
}

let mint = Color(red:0.45,green:1,blue:0.83)
struct Bud: View {
    let pearl = LinearGradient(colors:[.gray,.white,Color(white:0.94),Color(white:0.68),.white],
                               startPoint:.leading,endPoint:.trailing)
    var body: some View {
        ZStack {
            Capsule().fill(pearl).frame(width:21,height:78).offset(x:9,y:21)
            Capsule().fill(.black.opacity(0.75)).frame(width:10,height:3).offset(x:9,y:55)
            Capsule().fill(pearl).frame(width:33,height:40).rotationEffect(.degrees(-24)).offset(x:-25,y:-13)
            Ellipse().fill(RadialGradient(colors:[.white,Color(white:0.97),Color(white:0.63),.white],
                 center:UnitPoint(x:0.37,y:0.23),startRadius:4,endRadius:49))
                .frame(width:63,height:59).offset(y:-19)
            Capsule().fill(Color(white:0.09)).overlay(Capsule().stroke(.gray,lineWidth:1))
                .frame(width:22,height:10).rotationEffect(.degrees(-28)).offset(x:9,y:-27)
            Circle().fill(.black).frame(width:5).offset(x:-10,y:-4)
            Capsule().fill(.white.opacity(0.85)).frame(width:2,height:41).offset(x:5,y:26)
        }.frame(width:90,height:124)
    }
}

func batteryLevel(_ name:String) -> Int? {
    let tool = Process(), pipe = Pipe()
    tool.executableURL = URL(fileURLWithPath:"/usr/sbin/system_profiler")
    tool.arguments = ["SPBluetoothDataType","-json"]
    tool.standardOutput = pipe
    guard (try? tool.run()) != nil else { return nil }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    guard let report = try? JSONSerialization.jsonObject(with:data) as? [String:[[String:Any]]],
          let connected = report["SPBluetoothDataType"]?.first?["device_connected"] as? [[String:[String:Any]]] else { return nil }
    for entry in connected {
        if let value = entry[name]?["device_batteryLevelMain"] as? String,
           let level = Int(value.filter { $0.isNumber }), (0...100).contains(level) { return level }
    }
    return nil
}

struct Card: View {
    @State private var battery:Int?
    let name:String
    var isAirdopes: Bool { name.lowercased().contains("airdopes 311 pro") }
    let preview:Bool
    let close:()->Void
    @State private var show = false
    @State private var pulse = false
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius:34).fill(Color(red:0.055,green:0.074,blue:0.10))
            RadialGradient(colors:[mint.opacity(0.23),.clear],center:UnitPoint(x:0.5,y:0.4),
                           startRadius:0,endRadius:162)
            ForEach(0..<3) { i in
                Circle().stroke(mint.opacity(0.16-Double(i)*0.04),lineWidth:1)
                    .frame(width:CGFloat(142+i*58)).offset(y:-28)
                    .scaleEffect(pulse ? 1.08 : 0.84)
            }
            ForEach([-1,1],id:\.self) { side in
                let s = CGFloat(side)
                Group {
                    if isAirdopes { Airdopes(side:s) } else { Bud() }
                }.scaleEffect(x:s,y:1)
                    .rotationEffect(.degrees(Double(s)*(show ? (isAirdopes ? 10 : -17) : 38)))
                    .shadow(color:.black.opacity(0.44),radius:9,y:10)
                    .offset(x:s*(show ? (isAirdopes ? 68 : 54) : 16),y:show ? -30 : 24)
            }
            VStack(spacing:6) {
                HStack {
                    HStack(spacing:3) { ForEach(0..<3) { _ in Circle().fill(mint).frame(width:5) } }
                    Text(preview ? "DOTS   /   PREVIEW" : "DOTS").tracking(2).font(.system(size:10,weight:.bold))
                    Spacer()
                    Button(action:close) {
                        Image(systemName:"xmark").font(.system(size:11,weight:.bold))
                            .frame(width:26,height:26).background(.white.opacity(0.1),in:Circle())
                    }.buttonStyle(.plain).accessibilityLabel("Dismiss")
                }
                Spacer()
                Text(name).font(.system(size:23,weight:.semibold,design:.rounded))
                    .lineLimit(1).minimumScaleFactor(0.6)
                HStack(spacing:10) {
                    Label("Connected",systemImage:"checkmark.circle.fill")
                    if let battery {
                        Text("·")
                        Label(String(battery)+"%",systemImage:"battery.\(battery/25*25)percent")
                    }
                }.font(.system(size:14,weight:.medium)).foregroundStyle(mint)
            }.padding(20).padding(.bottom,6)
        }.foregroundStyle(.white).frame(width:354,height:288)
        .clipShape(RoundedRectangle(cornerRadius:34))
        .overlay(RoundedRectangle(cornerRadius:34).strokeBorder(.white.opacity(0.17)))
        .shadow(color:.black.opacity(0.32),radius:14,y:8).padding(26)
        .scaleEffect(show ? 1 : 0.78,anchor:.bottom).opacity(show ? 1 : 0)
        .task {
            guard !preview else { return }
            battery = await Task.detached(priority:.utility) { batteryLevel(name) }.value
        }
        .onAppear {
            withAnimation(reduce ? nil : .spring(response:0.30,dampingFraction:0.84)) { show = true }
            withAnimation(reduce ? nil : .easeInOut(duration:1.65).repeatForever(autoreverses:true)) { pulse = true }
        }
    }
}

class Controller: NSObject, NSApplicationDelegate {
    let hub = Hub()
    var item:NSStatusItem!
    var tracker = Tracker()
    var verifyOnce = CommandLine.arguments.contains("--verify")
    var panel:NSPanel?
    var dismissal:Timer?
    private var clickMonitors = [Any]()
    var current = Outputs()
    let status = NSMenuItem(title:"Waiting for Bluetooth audio",action:nil,keyEquivalent:"")
    func applicationDidFinishLaunching(_ notification: Notification) {
        item = NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName:"earbuds",accessibilityDescription:"Dots")
        item.button?.toolTip = "Dots"
        let menu = NSMenu()
        menu.addItem(status)
        hub.start(menu)
        #if DOTS_HARDWARE_TEST
        MenuTest.attach(menu,hub)
        #endif
        menu.addItem(.separator())
        menu.addItem(withTitle:"Quit Dots",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        item.menu = menu
        scan()
        var address = AudioObjectPropertyAddress(mSelector:kAudioHardwarePropertyDevices,
            mScope:kAudioObjectPropertyScopeGlobal,mElement:0)
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject),&address,.main) { [weak self] _,_ in
            self?.scan()
            DispatchQueue.main.asyncAfter(deadline:.now()+0.15) { self?.scan() }
        }
        Timer.scheduledTimer(withTimeInterval:1,repeats:true) { [weak self] _ in self?.scan() }
        if CommandLine.arguments.contains("--preview") || (verifyOnce && current.isEmpty) { preview() }
    }
    func scan() {
        guard let devices = outputs() else { return }
        let new = tracker.update(devices,at:Date())
        let added = new.filter { current[$0] == nil }
        current = devices
        status.title = devices.isEmpty ? "Waiting for Bluetooth audio" : "Connected · " + devices.values.sorted().joined(separator:", ")
        item.button?.toolTip = status.title
        for id in added { present(devices[id]!,preview:false) }
    }
    @objc func preview() { present(current.values.sorted().first ?? "Airdopes 311 Pro",preview:true) }
    func present(_ name:String,preview:Bool) {
        guard let screen = NSScreen.screens.first(where:{$0.frame.contains(NSEvent.mouseLocation)}) ?? NSScreen.main else { return }
        hide()
        let frame = screen.visibleFrame
        let window = NSPanel(contentRect:NSRect(x:frame.midX-203,y:frame.minY+4,width:406,height:340),
            styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.level = .popUpMenu
        window.hidesOnDeactivate = false
        window.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary,.transient]
        window.contentView = NSHostingView(rootView:Card(name:name,preview:preview) { [weak self] in self?.hide() })
        panel = window
        window.orderFrontRegardless()
        // AppKit delivers clicks in Dots and clicks in other apps separately.
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown,.rightMouseDown,.otherMouseDown]
        if let local = NSEvent.addLocalMonitorForEvents(matching:clicks,handler:{ [weak self] event in
            self?.hide()
            return event
        }) { clickMonitors.append(local) }
        if let global = NSEvent.addGlobalMonitorForEvents(matching:clicks,handler:{ [weak self] _ in
            self?.hide()
        }) { clickMonitors.append(global) }
        if verifyOnce {
            verifyOnce = false
            DispatchQueue.main.asyncAfter(deadline:.now()+0.8) {
                guard window.isVisible, let view = window.contentView,
                      let bitmap = view.bitmapImageRepForCachingDisplay(in:view.bounds) else { return }
                view.cacheDisplay(in:view.bounds,to:bitmap)
                try? bitmap.representation(using:.png,properties:[:])?.write(to:URL(fileURLWithPath:NSTemporaryDirectory()).appendingPathComponent("Dots-live-311-check.png"))
            }
        }
        let timer = Timer(timeInterval:1.9,repeats:false) { [weak self] _ in self?.hide(animated:true) }
        dismissal = timer
        RunLoop.main.add(timer,forMode:.common)
    }
    func hide(animated: Bool = false) {
        dismissal?.invalidate()
        dismissal = nil
        clickMonitors.forEach { NSEvent.removeMonitor($0) }
        clickMonitors.removeAll()
        guard let window = panel else { return }
        panel = nil
        guard animated else { window.orderOut(nil); return }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.1
            window.animator().alphaValue = 0
        } completionHandler: { window.orderOut(nil) }
    }
}

if CommandLine.arguments.contains("--test") {
    var tracker = Tracker()
    let t = Date()
    let device = ["a":"Earbuds"]
    precondition(tracker.update(device,at:t) == ["a"])
    precondition(tracker.update([:],at:t+0.1).isEmpty)
    precondition(tracker.update(device,at:t+0.5).isEmpty)
    precondition(tracker.update([:],at:t+1).isEmpty)
    precondition(tracker.update(device,at:t+4) == ["a"])
    print("Tracker passed. Bluetooth outputs:",outputs()?.values.sorted() as Any)
    exit(0)
}
if let flag = CommandLine.arguments.last, ["--check","--connect","--release"].contains(flag) {
    print("Target:",BudLink.device?.name ?? "unavailable", "connected:",BudLink.connected)
    if flag != "--check" { print(BudLink.switchToMac(flag == "--connect")); RunLoop.current.run(until:Date()+4) }
    print("Connected:",BudLink.connected,"Audio:",outputs()?.values.sorted() as Any); exit(0)
}
let app = NSApplication.shared
let delegate = Controller()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
