import Foundation
import Network
import CryptoKit
import CoreBluetooth

// Personal builds share a randomly provisioned secret. Never distribute this build.
enum Wire {
    static let key = SymmetricKey(data: SHA256.hash(data:Data(localKey.utf8)))
    static let tag = SHA256.hash(data:Data(("discovery"+localKey).utf8)).prefix(16).map{String(format:"%02x",$0)}.joined()
    static let service: CBUUID = {
        var id = tag
        for offset in [20,16,12,8] { id.insert("-",at:id.index(id.startIndex,offsetBy:offset)) }
        return CBUUID(string:id)
    }()
    static let field = CBUUID(string:"E07BA652-269F-475D-9AA1-5F8BCA305B78")
    static let type = "_dotsbuds._tcp"
    static var seen = [Data:Date]()
    static func pack(_ text:String)->Data {
        var date = UInt64(Date().timeIntervalSince1970).bigEndian
        var data = withUnsafeBytes(of:&date){Data($0)}
        data.append(Data(text.utf8.prefix(40)))
        data.append(Data(count:48-data.count))
        return (try? ChaChaPoly.seal(data,using:key).combined) ?? Data()
    }
    static func unpack(_ data:Data)->String? {
        guard data.count == 76, let box = try? ChaChaPoly.SealedBox(combined:data),
              let msg = try? ChaChaPoly.open(box,using:key) else { return nil }
        let seconds = msg.prefix(8).reduce(UInt64(0)){($0<<8)|UInt64($1)}
        guard abs(Date().timeIntervalSince1970-Double(seconds)) < 30 else { return nil }
        seen = seen.filter { $0.value > Date() }
        guard seen[data] == nil else { return nil }
        seen[data] = Date()+65
        return String(decoding:msg.dropFirst(8).prefix{$0 != 0},as:UTF8.self)
    }
    static func receive(_ c:NWConnection,_ handle:@escaping(String)->Void) {
        c.receive(minimumIncompleteLength:76,maximumLength:76){ data,_,end,error in
            guard let data, let msg = unpack(data) else { c.cancel(); return }
            handle(msg)
            if end || error != nil { c.cancel() } else { receive(c,handle) }
        }
    }
    static func send(_ c:NWConnection,_ message:String) {
        c.send(content:pack(message),completion:.contentProcessed { if $0 != nil { c.cancel() } })
    }
}
