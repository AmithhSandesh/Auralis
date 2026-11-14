import AppKit
import Carbon

@MainActor final class HotKeys {
    var handler: EventHandlerRef?
    var references: [EventHotKeyRef] = []
    init() {
        var event = EventTypeSpec(eventClass:OSType(kEventClassKeyboard),eventKind:UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetEventDispatcherTarget(),{ _,event,_ in
            guard let event else { return OSStatus(eventNotHandledErr) }
            var key = EventHotKeyID()
            let status = GetEventParameter(event,EventParamName(kEventParamDirectObject),EventParamType(typeEventHotKeyID),nil,MemoryLayout<EventHotKeyID>.size,nil,&key)
            guard status == noErr, key.signature == 0x41555241 else { return OSStatus(eventNotHandledErr) }
            let id = key.id
            DispatchQueue.main.async {
                if id == 1 { Studio.shared.enabled.toggle() }
                if id == 2 {
                    let modes = ["Still","Flow","Music","Disco"]
                    let current = modes.firstIndex(of:Studio.shared.motion) ?? 0
                    Studio.shared.motion = modes[(current + 1) % modes.count]
                }
            }
            return noErr
        },1,&event,nil,&handler)
        configure()
    }
    func configure() {
        references.forEach { UnregisterEventHotKey($0) }; references = []
        let shortcut = Studio.shared.pauseShortcut
        guard shortcut != "Disabled" else { Studio.shared.shortcutStatus = "Global shortcuts disabled."; return }
        let modifiers: UInt32
        switch shortcut { case "Command Option L": modifiers = UInt32(cmdKey | optionKey); case "Control Option L": modifiers = UInt32(controlKey | optionKey); default: modifiers = UInt32(cmdKey | shiftKey) }
        var pause: EventHotKeyRef?
        let status = RegisterEventHotKey(37,modifiers,EventHotKeyID(signature:0x41555241,id:1),GetEventDispatcherTarget(),0,&pause)
        if let pause { references.append(pause) }
        var cycle: EventHotKeyRef?
        let cycleStatus = RegisterEventHotKey(46,UInt32(cmdKey | shiftKey),EventHotKeyID(signature:0x41555241,id:2),GetEventDispatcherTarget(),0,&cycle)
        if let cycle { references.append(cycle) }
        Studio.shared.shortcutStatus = status == noErr && cycleStatus == noErr ? "Global pause and mode-cycle shortcuts ready." : "A shortcut is unavailable. Choose another pause shortcut or disable conflicting app shortcuts."
    }
    func stop() { references.forEach { UnregisterEventHotKey($0) }; references = []; if let handler { RemoveEventHandler(handler) }; handler = nil }
}
