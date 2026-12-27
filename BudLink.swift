import IOBluetooth
import CoreAudio
import Foundation

enum BudLink {
    static var paired: [IOBluetoothDevice] {
        (IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] ?? []).filter {
            $0.deviceClassMajor == 4 || $0.name == "Airdopes 311 Pro"
        }
    }
    static var device: IOBluetoothDevice? {
        if let address = UserDefaults.standard.string(forKey:"selectedAddress") {
            return paired.first { $0.addressString == address }
        }
        return paired.first { $0.name == "Airdopes 311 Pro" }
    }
    static var connected: Bool { device?.isConnected() == true }
    static func switchToMac(_ connect: Bool, callback:Hub? = nil) -> String {
        guard let d = device else { return "Choose paired earbuds on Mac" }
        if d.isConnected() == connect { return connect ? "Already linked" : "Mac released" }
        let code:IOReturn
        if connect,let callback { code = d.openConnection(callback) }
        else { code = connect ? d.openConnection() : d.closeConnection() }
        return code == 0 ? (connect ? "Connecting…" : "Releasing…") : "Bluetooth error \(code)"
    }
}

import CoreBluetooth
import Network
import Cocoa

final class Hub: NSObject, CBPeripheralManagerDelegate {
    var radio:CBPeripheralManager!
    var server:NWListener?
    var peers = [NWConnection]()
    var phone = NSMenuItem(title:"iPhone · Waiting",action:nil,keyEquivalent:"")
    var state = NSMenuItem(title:"",action:nil,keyEquivalent:"")
    var until = Date.distantPast
    var lastPhone = Date.distantPast
    var picker = NSMenu()
    private let releaseOnSleep = NSMenuItem(title:"Disconnect Airdopes Before Sleep",
        action:#selector(toggleSleepRelease),keyEquivalent:"")
    private static let sleepKey = "releaseAirdopesOnSleep"
    private var goingToSleep = false

    @objc private func toggleSleepRelease() {
        releaseOnSleep.state = releaseOnSleep.state == .on ? .off : .on
        UserDefaults.standard.set(releaseOnSleep.state == .on, forKey:Self.sleepKey)
    }

    func observeSleep(_ center: NotificationCenter) {
        UserDefaults.standard.register(defaults:[Self.sleepKey:true])
        releaseOnSleep.state = UserDefaults.standard.bool(forKey:Self.sleepKey) ? .on : .off
        center.addObserver(self,selector:#selector(beforeSleep),name:NSWorkspace.willSleepNotification,object:nil)
        center.addObserver(self,selector:#selector(afterWake),name:NSWorkspace.didWakeNotification,object:nil)
    }

    @objc private func beforeSleep(_ notification:Notification) {
        guard releaseOnSleep.state == .on, let buds = BudLink.device,
              buds.name == "Airdopes 311 Pro" else { return }
        goingToSleep = true
        cancelTicket()
        attempt += 1 // Cancel scheduled connection retries.
        until = .distantPast
        guard buds.isConnected() else {return}
        // Finish the request inside the sleep notification. Timers can be suspended.
        let code = buds.closeConnection()
        state.title = code == 0 ? "Airdopes · Sleep disconnect requested" : "Sleep disconnect failed (\(code))"
    }

    @objc private func afterWake(_ notification:Notification) {
        guard goingToSleep else {return}
        goingToSleep = false
        refresh()
    }
    var attempt = 0
    var channel:CBMutableCharacteristic?
    var requestID = ""
    var expires = Date.distantPast
    var ticket:String? { Date() < expires ? requestID : nil }
    var subscribers = Set<UUID>()
    var lastForeground = Date.distantPast
    var lastReceipt = ""
    func notifyPhone() {
        guard let ticket,let channel,radio.state == .poweredOn else {return}
        _ = radio.updateValue(Wire.pack(ticket),for:channel,onSubscribedCentrals:nil)
    }
    func switchFromMenu() {
        guard selectedName == "Airdopes 311 Pro" else {take();return}
        if BudLink.connected {state.title = "Already connected to Mac";return}
        guard ticket == nil else {return}
        requestID = ">M" + String(UUID().uuidString.prefix(12))
        let id = requestID
        expires = Date()+25
        lastReceipt = ""
        state.title = "Open Dots on iPhone within 25s"
        if !subscribers.isEmpty || Date().timeIntervalSince(lastForeground)<3 {
            state.title = "Requesting Mac connection…"
        }
        if subscribers.isEmpty && Date().timeIntervalSince(lastForeground) >= 3 {
            _ = BudLink.switchToMac(true,callback:self)
            func checkDirect() {
                guard requestID == id else {return}
                if BudLink.connected {
                    cancelTicket()
                    state.title = selectedName+" · Connected"
                } else {DispatchQueue.main.asyncAfter(deadline:.now()+0.5){ checkDirect() }}
            }
            checkDirect()
        }
        notifyPhone()
        DispatchQueue.main.asyncAfter(deadline:.now()+3){ [self] in
            if requestID == id && lastReceipt.isEmpty {notifyPhone()}
        }
        DispatchQueue.main.asyncAfter(deadline:.now()+25){ [self] in
            guard requestID == id else {return}
            requestID = ""
            state.title = "Expired · Open Dots on iPhone and retry"
        }
    }
    @objc func menuMac(){switchFromMenu()}
    func cancelTicket(){expires = .distantPast;requestID = ""}
    var selectedName:String { BudLink.device?.name ?? "Select earbuds" }
    var report:String {
        let code = until > Date() ? "R" : BudLink.connected ? (outputs()?.values.contains(selectedName) == true ? "M" : "R") : "F"
        return code + selectedName
    }
    func start(_ menu:NSMenu) {
        observeSleep(NSWorkspace.shared.notificationCenter)
        menu.addItem(phone)
        menu.addItem(state)
        for (title,action) in [("Disconnect from Mac",#selector(releaseBuds)),("Connect to Mac",#selector(menuMac))] {
            menu.addItem(withTitle:title,action:action,keyEquivalent:"").target = self
        }
        releaseOnSleep.target = self
        menu.addItem(releaseOnSleep)
        let select = menu.addItem(withTitle:"Paired audio devices",action:nil,keyEquivalent:"")
        select.submenu = picker
        refresh()
        radio = CBPeripheralManager(delegate:self,queue:.main)
        #if DOTS_HARDWARE_TEST
        if !CommandLine.arguments.contains("--ble-only") {listen()}
        #else
        listen()
        #endif
        Timer.scheduledTimer(withTimeInterval:1,repeats:true){ [self] _ in
            if Date().timeIntervalSince(lastPhone)>6 {phone.title = subscribers.isEmpty ? "iPhone · Waiting" : "iPhone · Bluetooth LE"}
        }
    }
    func refresh(){
        picker.removeAllItems()
        for d in BudLink.paired {
            let item = picker.addItem(withTitle:d.name ?? "Audio",action:#selector(choose(_:)),keyEquivalent:"")
            item.target = self
            item.representedObject = d.addressString
            item.state = d.addressString == BudLink.device?.addressString ? .on : .off
        }
        state.title = selectedName
    }
    @objc func choose(_ sender:NSMenuItem){
        cancelTicket()
        attempt += 1
        until = .distantPast
        UserDefaults.standard.set(sender.representedObject,forKey:"selectedAddress")
        refresh()
    }
    @objc(connectionComplete:status:) func connectionComplete(_ device:IOBluetoothDevice,status:IOReturn) {
        // Verification also waits for the audio profile to become available.
    }
    @objc func take(){ run(true) }
    @objc func releaseBuds(){ run(false) }
    func run(_ mac:Bool) {
        guard !goingToSleep else {return}
        cancelTicket()
        attempt += 1
        let token = attempt
        until = mac && !BudLink.connected ? Date()+20 : .distantPast
        state.title = BudLink.switchToMac(mac,callback:self)
        func verify(_ n:Int) {
            guard token == attempt else { return }
            let ready = outputs()?.values.contains(selectedName) == true
            if mac ? (BudLink.connected && ready) : !BudLink.connected {
                until = .distantPast
                state.title = selectedName + (mac ? " · Connected" : " · Released")
                return
            }
            if n == 0 { until = .distantPast; state.title = "Check Bluetooth · "+selectedName; return }
            if mac && n == 7 && !BudLink.connected { _ = BudLink.switchToMac(true,callback:self) }
            DispatchQueue.main.asyncAfter(deadline:.now()+1){ verify(n-1) }
        }
        verify(mac ? 14 : 5)
    }
    func command(_ msg:String,_ path:String) {
        if let ticket, msg == "N"+ticket || msg == "A"+ticket || msg == "D"+ticket {
            lastReceipt = msg
            if msg.first == "N" {state.title = "Tap the Dots alert on iPhone"}
            if msg.first == "A" {state.title = "Running shortcut on iPhone…"}
            if msg.first == "D" {state.title = "Open Dots on iPhone within 25s"}
            return
        }
        if msg == "P" || msg == "H" {
            lastForeground = Date()
            if path == "Bluetooth LE" && ticket != nil {notifyPhone()}
        }
        guard ["?","P","H","M","F"].contains(msg) else { return }
        lastPhone = Date()
        phone.title = (msg == "H" ? "Audio on iPhone · " : "iPhone · ")+path
        if msg == "M" { take() }
        if msg == "F" { releaseBuds() }
    }
    func listen(){
        guard let listener = try? NWListener(using:.tcp) else {return}
        server = listener
        listener.service = .init(name:"Dots-"+Wire.tag.prefix(10),type:Wire.type)
        listener.newConnectionHandler = { [self] c in
            if peers.count >= 5 { peers.removeFirst().cancel() }
            peers.append(c)
            c.stateUpdateHandler = { [weak c] state in
                switch state {
                case .cancelled,.failed: self.peers.removeAll{$0 === c}
                default: break
                }
            }
            c.start(queue:.main)
            Wire.receive(c){ [weak c] msg in
                guard let c else {return}
                self.command(msg,"Local network")
                Wire.send(c,(msg == "P" || msg == "H") ? (self.ticket ?? self.report) : self.report)
            }
        }
        listener.start(queue:.main)
    }
    func peripheralManagerDidUpdateState(_ peripheral:CBPeripheralManager){
        subscribers.removeAll(); channel = nil
        guard peripheral.state == .poweredOn else {return}
        peripheral.removeAllServices()
        let s = CBMutableService(type:Wire.service,primary:true)
        let field = CBMutableCharacteristic(type:Wire.field,properties:[.read,.write,.notify],value:nil,permissions:[.readable,.writeable])
        channel = field
        s.characteristics = [field]
        peripheral.add(s)
    }
    func peripheralManager(_ p:CBPeripheralManager,didAdd service:CBService,error:Error?){
        if error == nil { p.startAdvertising([CBAdvertisementDataServiceUUIDsKey:[Wire.service]]) }
    }
    func peripheralManager(_ p:CBPeripheralManager,central:CBCentral,didSubscribeTo characteristic:CBCharacteristic){
        subscribers.insert(central.identifier)
        notifyPhone()
    }
    func peripheralManager(_ p:CBPeripheralManager,central:CBCentral,didUnsubscribeFrom characteristic:CBCharacteristic){
        subscribers.remove(central.identifier)
    }
    func peripheralManagerIsReady(toUpdateSubscribers peripheral:CBPeripheralManager){notifyPhone()}
    func peripheralManager(_ p:CBPeripheralManager,didReceiveRead r:CBATTRequest){
        let packet = Wire.pack(report)
        guard r.offset <= packet.count else {p.respond(to:r,withResult:.invalidOffset);return}
        r.value = packet.dropFirst(r.offset)
        p.respond(to:r,withResult:.success)
    }
    func peripheralManager(_ p:CBPeripheralManager,didReceiveWrite requests:[CBATTRequest]){
        guard let r = requests.first else {return}
        guard requests.count==1,let data=r.value,let msg=Wire.unpack(data) else {p.respond(to:r,withResult:.unlikelyError);return}
        p.respond(to:r,withResult:.success)
        command(msg,"Bluetooth LE")
    }
}
