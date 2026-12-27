import Foundation
import Network

let message = Wire.pack("MAirdopes 311 Pro")
precondition(message.count == 76)
var changed = message
changed[23] ^= 1
precondition(Wire.unpack(changed) == nil)
precondition(Wire.unpack(message) == "MAirdopes 311 Pro")
precondition(Wire.unpack(message) == nil)
precondition(Wire.unpack(Data()) == nil)
print("Packet round trip, malformed data, tamper and replay checks passed")
guard CommandLine.arguments.count == 2, ["M","F","?"].contains(CommandLine.arguments[1]) else {exit(0)}
let command = CommandLine.arguments[1]
let browser = NWBrowser(for:.bonjour(type:Wire.type,domain:nil),using:.tcp)
var client:NWConnection?
browser.browseResultsChangedHandler = { results,_ in
    guard client == nil else {return}
    for r in results {
        guard case let .service(name,_,_,_) = r.endpoint,name.hasPrefix("Dots-"+Wire.tag.prefix(10)) else {continue}
        let c = NWConnection(to:r.endpoint,using:.tcp)
        client = c
        c.stateUpdateHandler = { state in
            guard case .ready = state else {return}
            Wire.receive(c){ msg in
                print(msg)
                if command == "?" || msg.first.map(String.init) == command {exit(0)}
                DispatchQueue.main.asyncAfter(deadline:.now()+1){Wire.send(c,"?")}
            }
            Wire.send(c,command)
        }
        c.start(queue:.main)
        break
    }
}
browser.start(queue:.main)
RunLoop.main.run(until:Date()+21)
exit(1)
