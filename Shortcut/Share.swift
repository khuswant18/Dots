import AppKit
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
final class Share: NSObject, NSSharingServiceDelegate {
    func sharingService(_ sharingService: NSSharingService, didShareItems items: [Any]) { print("Shared"); exit(0) }
    func sharingService(_ sharingService: NSSharingService, didFailToShareItems items: [Any], error: Error) { print(error); exit(1) }
}
let delegate = Share()
let service = NSSharingService(named:.sendViaAirDrop)!
let files = CommandLine.arguments.dropFirst().map { URL(fileURLWithPath:$0) }
service.delegate = delegate
guard service.canPerform(withItems:files) else { fatalError("AirDrop unavailable") }
DispatchQueue.main.async { app.activate(ignoringOtherApps:true); service.perform(withItems:files) }
app.run()
