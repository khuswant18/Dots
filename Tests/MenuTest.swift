// Compile with -D DOTS_HARDWARE_TEST to drive the same NSMenu actions as a menu click.
import Cocoa
enum MenuTest {
    static func attach(_ menu:NSMenu, _ hub:Hub) {
        let dir = URL(fileURLWithPath:NSTemporaryDirectory()).appendingPathComponent("DotsMenuTest")
        try? FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
        let action = dir.appendingPathComponent("request")
        let status = dir.appendingPathComponent("status")
        var last = ""
        Timer.scheduledTimer(withTimeInterval:0.5,repeats:true) { _ in
            if let title = try? String(contentsOf:action,encoding:.utf8), ["Connect to Mac","Disconnect from Mac"].contains(title),
               let item = menu.item(withTitle:title),let selector = item.action {
                try? "".write(to:action,atomically:true,encoding:.utf8)
                NSApp.sendAction(selector,to:item.target,from:item)
            }
            let value = [hub.phone.title,hub.state.title,"BLE subscribers: "+String(hub.subscribers.count),hub.report].joined(separator:" | ")
            if value != last {
                last = value
                try? value.write(to:status,atomically:true,encoding:.utf8)
            }
        }
    }
}
