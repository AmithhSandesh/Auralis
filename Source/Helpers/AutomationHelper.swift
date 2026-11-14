import Foundation

struct Value: Encodable {
    var stringValue: String?
    var doubleValue: Double
    var booleanValue: Bool
}
struct Reply: Encodable {
    var items: [Value] = []
    var data: Data?
    var error: String?
}
@main struct AutomationHelper {
    static func main() {
        autoreleasepool {
            let request = FileHandle.standardInput.readDataToEndOfFile()
            var reply = Reply()
            if request.count > 64_000 || String(data:request,encoding:.utf8) == nil {
                reply.error = "Invalid music helper request."
            } else {
                let source = String(decoding:request,as:UTF8.self)
                var error: NSDictionary?
                let result = NSAppleScript(source:"with timeout of 3 seconds\n"+source+"\nend timeout")?.executeAndReturnError(&error)
                if let error {
                    let code = error[NSAppleScript.errorNumber] as? Int ?? 0
                    reply.error = "\(error[NSAppleScript.errorMessage] ?? "Player unavailable") (\(code))"
                } else if let result {
                    if CommandLine.arguments.contains("artwork") {
                        let data = result.data
                        if data.count <= 16_000_000 { reply.data = data }
                    } else if result.numberOfItems > 0 && result.numberOfItems <= 32 {
                        reply.items = (1...result.numberOfItems).compactMap { index in
                            guard let item = result.atIndex(index) else { return nil }
                            return Value(stringValue:item.stringValue,doubleValue:item.doubleValue,booleanValue:item.booleanValue)
                        }
                    }
                }
            }
            if let output = try? JSONEncoder().encode(reply) { FileHandle.standardOutput.write(output) }
        }
    }
}
