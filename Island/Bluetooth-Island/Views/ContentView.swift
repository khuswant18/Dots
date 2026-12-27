// Dots adaptation of Bluetooth Island, AGPL-3.0.
import SwiftUI
import ActivityKit
import AppIntents
import AVKit
import CoreBluetooth
import Network
import UserNotifications

final class Remote: NSObject, ObservableObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    @Published var name = "Airdopes 311 Pro"
    @Published var path = "Looking for Mac…"
    @Published var owner = "Checking connection…"
    @Published var tip = "Open Dots on your Mac."
    @Published var online = false
    @Published var here = false
    @Published var backgroundAlerts = UserDefaults.standard.bool(forKey:"backgroundAlerts") {
        didSet {
            UserDefaults.standard.set(backgroundAlerts,forKey:"backgroundAlerts")
            if backgroundAlerts { authorizeAlerts() }
            else { UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers:["dots-switch"]) }
            reconcileBluetooth()
        }
    }
    var browser:NWBrowser?
    var socket:NWConnection?
    var central:CBCentralManager!
    var mac:CBPeripheral?
    var field:CBCharacteristic?
    var wifi = Date.distantPast
    var ble = Date.distantPast
    var status = ""
    var shortcut = false
    @Published var linked = false
    var handled = ""
    var notified = ""
    var launched = Date.distantPast
    var callbackID = ""
    @Published var issue = ""
    @Published var switching = false

    func receive(_ msg:String) {
        guard msg.hasPrefix(">") else { status = msg; return }
        guard !shortcut, msg.count == 14, msg != handled,
              msg.hasPrefix(">M") else { return }
        if active && UIApplication.shared.applicationState == .active {
            guard !switching else {return}
            handled = msg
            UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers:["dots-switch"])
            send("A"+msg)
            if AVAudioSession.sharedInstance().currentRoute.outputs.contains(where: {$0.portName == "Airdopes 311 Pro"}) {
                launchMac()
            } else {request(true)}
        } else if backgroundAlerts && notified != msg {
            notified = msg
            let center = UNUserNotificationCenter.current()
            center.getNotificationSettings { [weak self] settings in
                DispatchQueue.main.async { [weak self] in
                    guard let self, self.backgroundAlerts, self.handled != msg else {return}
                    guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else {
                        self.send("D"+msg); return
                    }
                    let alert = UNMutableNotificationContent()
                    alert.title = "Connect to Mac"
                    alert.body = "Tap within 25 seconds. This may briefly restart iPhone Bluetooth."
                    center.add(UNNotificationRequest(identifier:"dots-switch",content:alert,trigger:nil)) { error in
                        DispatchQueue.main.async { self.send((error == nil ? "N" : "D")+msg) }
                    }
                }
            }
        }
    }
    func launchMac() {
        guard !switching else {return}
        pending = ""
        let title = "Airdopes to Mac"
        var url = URLComponents(string:"shortcuts://x-callback-url/run-shortcut")!
        callbackID = UUID().uuidString
        var items = [URLQueryItem(name:"name",value:title)]
        for outcome in ["success","cancel","error"] {
            items.append(URLQueryItem(name:"x-"+outcome,value:"dots311://"+outcome+"/"+callbackID))
        }
        url.queryItems = items
        issue = ""
        switching = true
        last = Date()
        launched = last
        UIApplication.shared.open(url.url!,options:[:]) { [weak self] ok in
            if !ok { self?.switching = false; self?.issue = "Couldn’t open Shortcuts. Check that "+title+" is installed." }
        }
    }
    func finish(_ url:URL) {
        guard url.scheme == "dots311", !callbackID.isEmpty, url.lastPathComponent == callbackID else {return}
        switching = false
        callbackID = ""
        last = Date()
        if url.host != "success" { issue = url.host == "cancel" ? "Switch cancelled." : "Switch failed. Check your shortcuts and try again." }
    }
    func select(_ mac:Bool) {
        guard online, !switching, pending.isEmpty, linked != mac else {return}
        issue = ""
        if mac && here && name == "Airdopes 311 Pro" {
            launchMac()
        } else {
            request(mac)
        }
    }
    var last = Date.distantPast
    @Published var pending = ""
    var timer:Timer?
    var active = false
    var since = Date.distantPast
    var fallbackAfter = Date.distantFuture
    var persistent:Bool { !shortcut && backgroundAlerts }
    var needsBluetooth:Bool { persistent || (active && !lan && Date() >= fallbackAfter) }
    func authorizeAlerts() {
        UNUserNotificationCenter.current().requestAuthorization(options:[.alert]) { _,_ in }
    }
    func reconcileBluetooth(){
        if needsBluetooth {
            if central == nil {central = CBCentralManager(delegate:self,queue:.main)}
            return
        }
        guard let manager = central else {return}
        manager.delegate = nil
        if manager.state == .poweredOn {
            if manager.isScanning {manager.stopScan()}
            if let mac {
                mac.delegate = nil
                manager.cancelPeripheralConnection(mac)
            }
        }
        field = nil; mac = nil; central = nil; ble = .distantPast
    }
    func start(){
        guard !active else { return }
        active = true
        fallbackAfter = Date() + (shortcut ? 2 : 4)
        if !shortcut && switching && Date().timeIntervalSince(launched)>2 {switching = false}
        if !shortcut {
            if let mac,let field,mac.state == .connected {
                mac.writeValue(Wire.pack("P"),for:field,type:.withResponse)
            }
            UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers:["dots-switch"])
            if persistent {authorizeAlerts()}
        }
        reconcileBluetooth()
        let b = NWBrowser(for:.bonjour(type:Wire.type,domain:nil),using:.tcp)
        browser = b
        b.browseResultsChangedHandler = { [weak self] _,_ in self?.connect() }
        b.start(queue:.main)
        timer = Timer.scheduledTimer(withTimeInterval:1,repeats:true){ [weak self] _ in self?.tick() }
        tick()
    }
    func stop(){
        active = false
        timer?.invalidate()
        browser?.cancel(); browser = nil
        socket?.cancel(); socket = nil
        online = false
        wifi = .distantPast
        reconcileBluetooth()
    }
    func connect(){
        guard socket == nil, let endpoint = browser?.browseResults.first(where:{
            if case let .service(name,_,_,_) = $0.endpoint { return name.hasPrefix("Dots-"+Wire.tag.prefix(10)) }
            return false
        })?.endpoint else {return}
        let c = NWConnection(to:endpoint,using:.tcp)
        socket = c
        c.stateUpdateHandler = { [weak self,weak c] state in
            guard let self,let c,self.socket === c else {return}
            switch state {
            case .ready:
                Wire.receive(c){ [weak self,weak c] msg in
                    guard let self,self.socket === c else {return}
                    self.wifi = Date()
                    self.reconcileBluetooth()
                    self.receive(msg)
                }
                Wire.send(c,"?")
            case .failed,.cancelled,.waiting: self.socket = nil; c.cancel(); self.wifi = .distantPast
            default: break
            }
        }
        c.start(queue:.main)
    }
    func centralManagerDidUpdateState(_ central:CBCentralManager){
        guard central === self.central, needsBluetooth else {return}
        if central.state != .poweredOn { mac = nil; field = nil; ble = .distantPast }
        else if !shortcut && mac == nil {central.scanForPeripherals(withServices:[Wire.service])}
    }
    func centralManager(_ central:CBCentralManager,didDiscover peripheral:CBPeripheral,advertisementData:[String:Any],rssi RSSI:NSNumber){
        guard central === self.central, needsBluetooth,mac == nil else { return }
        central.stopScan()
        mac = peripheral; since = Date()
        peripheral.delegate = self
        central.connect(peripheral)
    }
    func centralManager(_ central:CBCentralManager,didConnect peripheral:CBPeripheral){
        guard self.central === central, needsBluetooth, mac === peripheral else {return}
        peripheral.discoverServices([Wire.service])
    }
    func centralManager(_ central:CBCentralManager,didDisconnectPeripheral peripheral:CBPeripheral,error:Error?){
        if central === self.central,mac === peripheral {
            mac = nil; field = nil; ble = .distantPast
            if needsBluetooth && central.state == .poweredOn {central.scanForPeripherals(withServices:[Wire.service])}
        }
    }
    func centralManager(_ central:CBCentralManager,didFailToConnect peripheral:CBPeripheral,error:Error?){
        guard central === self.central, mac === peripheral else {return}
        mac = nil; field = nil
    }
    func peripheral(_ peripheral:CBPeripheral,didDiscoverServices error:Error?){
        guard mac === peripheral, needsBluetooth else {return}
        if let s = peripheral.services?.first(where:{$0.uuid == Wire.service}) { peripheral.discoverCharacteristics([Wire.field],for:s) }
    }
    func peripheral(_ peripheral:CBPeripheral,didDiscoverCharacteristicsFor service:CBService,error:Error?){
        guard mac === peripheral, needsBluetooth else {return}
        field = service.characteristics?.first{$0.uuid == Wire.field}
        if !shortcut, let field {peripheral.setNotifyValue(true,for:field)}
    }
    func peripheral(_ peripheral:CBPeripheral,didUpdateValueFor characteristic:CBCharacteristic,error:Error?){
        guard mac === peripheral, needsBluetooth else {return}
        guard let data = characteristic.value,let msg = Wire.unpack(data) else {return}
        if msg.hasPrefix(">") {receive(msg);return}
        ble = Date()
        if Date().timeIntervalSince(wifi)>3 { status = msg }
    }
    var lan:Bool { Date().timeIntervalSince(wifi)<3 && socket != nil }
    func send(_ msg:String){
        if lan,let socket { Wire.send(socket,msg) }
        else if let field,let mac { mac.writeValue(Wire.pack(msg),for:field,type:.withResponse) }
    }
    func request(_ toMac:Bool){
        guard online else {return}
        pending = toMac ? "M" : "F"
        last = Date()
        send(pending)
    }
    func tick(){
        guard active else {return}
        connect()
        if let socket,case .ready = socket.state {Wire.send(socket,shortcut ? "?" : (here ? "H" : "P"))}
        reconcileBluetooth()
        if let central, central.state == .poweredOn {
            if let mac {
                if let field {
                    if !lan {
                        mac.readValue(for:field)
                        if !shortcut {mac.writeValue(Wire.pack(here ? "H" : "P"),for:field,type:.withResponse)}
                    } else {since = Date()}
                    if !shortcut && !field.isNotifying {mac.setNotifyValue(true,for:field)}
                }
                if Date().timeIntervalSince(max(since,ble))>10 {central.cancelPeripheralConnection(mac)}
            } else if !central.isScanning {central.scanForPeripherals(withServices:[Wire.service])}
        }
        online = lan || Date().timeIntervalSince(ble)<3
        path = lan ? "Mac · Local network" : online ? "Mac · Bluetooth LE" : "Looking for Mac…"
        if online && status.count>1 { name = String(status.dropFirst()) }
        let session = AVAudioSession.sharedInstance()
        here = session.currentRoute.outputs.contains{$0.portName == name}
        linked = online && status.first == "M"
        let released = online && status.first == "F"
        if (pending == "M" && linked) || (pending == "F" && released) {
            pending = ""
            issue = ""
        }
        if !pending.isEmpty && Date().timeIntervalSince(last)>17 {
            pending = ""
            issue = "The Mac didn’t confirm. Check Bluetooth and try again."
        }
        if switching && Date().timeIntervalSince(launched)>20 {switching = false}
        if switching || pending == "M" || (online && status.first == "R" && pending.isEmpty) {
            owner = "Connecting to Mac…"
        } else if pending == "F" {owner = "Disconnecting from Mac…"}
        else if !online {owner = "Looking for Mac…"}
        else if linked {owner = "Connected to Mac"}
        else {owner = here ? "Connected to iPhone" : "Disconnected from Mac"}
        if !online {tip = "Keep Dots running on your Mac."}
        else if linked {tip = "Disconnect only releases the earbuds from your Mac."}
        else if here && name == "Airdopes 311 Pro" {
            tip = "Connect uses Shortcuts to briefly restart iPhone Bluetooth. Other accessories will disconnect too."
        } else {tip = "To listen on iPhone, select your earbuds in Settings › Bluetooth."}
        if !issue.isEmpty {tip = issue}
    }
}
struct SwitchIntent: AppIntent {
    static var title: LocalizedStringResource = "Switch Dots Earbuds"
    static var description = IntentDescription("Request or release the selected earbuds on your Mac. You may need to select them in iPhone Bluetooth settings.")
    @Parameter(title:"Connect to Mac", default:false) var toMac:Bool
    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        let link = Remote()
        link.shortcut = true
        link.start()
        defer {link.stop()}
        var sent = false
        for _ in 0..<30 {
            try await Task.sleep(nanoseconds:500_000_000)
            if link.online {
                if !sent {link.request(toMac); sent = true}
                if link.status.first == (toMac ? "M" : "F") {
                    if toMac {return .result(dialog:"Connected to Mac.")}
                    return .result(dialog:"Mac released the earbuds.")
                }
            }
        }
        throw SwitchError.unavailable
    }
    enum SwitchError: LocalizedError {
        case unavailable
        var errorDescription:String? {"Switch not confirmed. Open Dots on your Mac and check the earbuds."}
    }
}
struct DisconnectMacIntent: AppIntent {
    static var title: LocalizedStringResource = "Disconnect from Mac"
    static var description = IntentDescription("Disconnect the selected earbuds from the Mac without changing iPhone audio.")
    @MainActor func perform() async throws -> some IntentResult {
        let intent = SwitchIntent()
        intent.toMac = false
        _ = try await intent.perform()
        return .result()
    }
}
struct ContentView: View {
    @StateObject private var remote = Remote()
    @Environment(\.scenePhase) private var phase
    var body: some View {
        ZStack {
            Color(red:0.035,green:0.055,blue:0.07).ignoresSafeArea()
            ScrollView {
                VStack(spacing:18) {
                    HStack {
                        Text("● ● ●   DOTS").tracking(2).bold().foregroundStyle(.mint)
                        Spacer()
                        Label(remote.path,systemImage:remote.online ? "link" : "link.badge.plus")
                    }.font(.caption)
                    Group {
                        if remote.name == "Airdopes 311 Pro" {
                            Image("ActiveBlack").renderingMode(.original).resizable().scaledToFit()
                        } else { Image(systemName:"headphones").font(.system(size:100)).foregroundStyle(.mint) }
                    }.frame(width:230,height:200)
                        .background(RadialGradient(colors:[.mint.opacity(0.25),.clear],center:.center,startRadius:0,endRadius:132))
                    VStack(spacing:8) {
                        Text(remote.name).font(.system(.title,design:.rounded).bold())
                        Text(remote.owner).foregroundStyle(.mint)
                    }
                    VStack(spacing:12) {
                        ForEach([false,true],id:\.self){ mac in
                            let enabled = remote.online && remote.linked != mac && !remote.switching && remote.pending.isEmpty
                            Button { remote.select(mac) } label: {
                                HStack(spacing:12) {
                                    Image(systemName:mac ? "laptopcomputer" : "minus.circle")
                                        .frame(width:24)
                                    Text(mac ? "Connect to Mac" : "Disconnect from Mac")
                                    Spacer()
                                    if remote.pending == (mac ? "M" : "F") || (mac && remote.switching) {ProgressView()}
                                }.font(.headline).padding(.horizontal,20).padding(.vertical,18)
                                    .background(enabled ? Color.mint : Color.white.opacity(0.07),in:RoundedRectangle(cornerRadius:18))
                                    .foregroundStyle(enabled ? Color.black : Color.secondary)
                            }.disabled(!enabled)
                        }
                    }
                    Text(remote.tip).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        .frame(maxWidth:.infinity,minHeight:44)
                    DisclosureGroup("Settings") {
                        Toggle(isOn:$remote.backgroundAlerts){
                            Text("Background switch alerts").font(.subheadline.bold())
                            Text(remote.backgroundAlerts ? "Keeps Bluetooth LE connected for Mac requests." : "Wi-Fi first. Bluetooth fallback only while in use.").font(.caption).foregroundStyle(.secondary)
                        }.tint(.mint).padding().background(.white.opacity(0.07),in:RoundedRectangle(cornerRadius:18))
                    }.tint(.mint)
                    Link("Based on Bluetooth Island · AGPLv3",destination:URL(string:"https://github.com/Lazco-Corporation/Bluetooth-Island")!).font(.caption).foregroundStyle(.secondary)
                }.padding(24)
            }
        }.preferredColorScheme(.dark)
        .onAppear {if phase == .active {remote.start()}}
        .onOpenURL {remote.finish($0)}
        .onChange(of:phase){ _,p in
            if p == .active {remote.start()} else if p == .background {remote.stop()}
        }
    }
}
