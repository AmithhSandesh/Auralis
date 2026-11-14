import Foundation

struct ScriptValue: Codable {
    var stringValue: String?
    var doubleValue: Double = 0
    var booleanValue: Bool = false
}
struct ScriptReply: Codable {
    var items: [ScriptValue] = []
    var data: Data?
    var error: String?
    var numberOfItems: Int { items.count }
    func atIndex(_ index: Int) -> ScriptValue? { items.indices.contains(index-1) ? items[index-1] : nil }
}
/// AppleScript runs on the helper's main thread, never in the SwiftUI process.
/// No shell, source interpolation from metadata, or shared scripting runtime.
enum AutomationBridge {
    static func execute(_ source: String,artwork: Bool = false) -> ScriptReply {
        guard let executable = Bundle.main.executableURL else { return ScriptReply(error:"Music helper is unavailable.") }
        let helper = executable.deletingLastPathComponent().appendingPathComponent("AuralisAutomation")
        guard FileManager.default.isExecutableFile(atPath:helper.path) else { return ScriptReply(error:"Music helper is missing. Reinstall the complete app bundle.") }
        let process = Process(); process.executableURL = helper
        process.arguments = artwork ? ["artwork"] : []
        let input = Pipe(), output = Pipe()
        process.standardInput = input; process.standardOutput = output; process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            // A bounded child lifetime prevents a stalled player from blocking polling indefinitely.
            let deadline = DispatchWorkItem { if process.isRunning { process.terminate() } }
            DispatchQueue.global().asyncAfter(deadline:.now()+8,execute:deadline)
            defer { deadline.cancel() }
            try input.fileHandleForWriting.write(contentsOf:Data(source.utf8)); try input.fileHandleForWriting.close()
            let data = output.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            guard process.terminationStatus == 0, data.count <= 24_000_000,
                  let reply = try? JSONDecoder().decode(ScriptReply.self,from:data) else {
                return ScriptReply(error:"Music helper stopped or timed out. Auralis will retry the player connection.")
            }
            return reply
        } catch { return ScriptReply(error:"Music helper: \(error.localizedDescription)") }
    }
}
