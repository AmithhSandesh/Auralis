import Foundation
import SwiftUI
import AppKit

struct ScreenProfile: Codable, Equatable {
    var lights = true; var lyrics = true; var card = true
    var horizontal: Double?; var vertical: Double?
}
struct PreferenceSnapshot: Codable, Equatable {
    var enabled = true; var lights = true; var lyrics = true; var card = true; var autoColor = true
    var motion = "Flow"; var style = "Karaoke"; var thickness = 8.0; var glow = 56.0
    var brightness = 1.0; var fontSize = 38.0; var vertical = 0.53; var horizontal = 0.5
    var discoSpeed = 1.0; var display = "All displays"; var keepAwake = false
    var primary = [0.57,0.42,1.0]; var secondary = [0.16,0.8,0.83]
    var lyricColor = [1.0,1.0,1.0]; var highlight = [0.73,0.9,1.0]
    var autoReadPlain = false; var energySaving = true; var respectReduceMotion = true
    var paletteStyle = "Vivid"; var hideDock = false; var hideFullScreen = false
    var excludedApps = ""; var audioSource = "Music player"; var audioResponse = "Loudness"
    var sensitivity = 1.0; var interactiveCard = false; var horizontalMargin = 4.0; var cornerRadius = 16.0
    var pauseShortcut = "Command Shift L"; var profiles: [String: ScreenProfile] = [:]
    var songOffsets: [String: Double] = [:]; var setupComplete = false
    func validated() -> Self {
        var p = self
        func clamp(_ n: Double, _ low: Double, _ high: Double, _ fallback: Double) -> Double { n.isFinite ? min(high,max(low,n)) : fallback }
        p.thickness = clamp(p.thickness,1,24,8); p.glow = clamp(p.glow,0,100,56)
        p.brightness = clamp(p.brightness,0.1,1,1); p.fontSize = clamp(p.fontSize,22,64,38)
        p.vertical = clamp(p.vertical,0.1,0.8,0.53); p.horizontal = clamp(p.horizontal,0.15,0.85,0.5)
        p.discoSpeed = clamp(p.discoSpeed,0.5,5,2); p.sensitivity = clamp(p.sensitivity,0.2,3,1)
        p.horizontalMargin = clamp(p.horizontalMargin,0,40,4); p.cornerRadius = clamp(p.cornerRadius,0,60,16)
        if !["Still","Flow","Music","Disco"].contains(p.motion) { p.motion = "Flow" }
        if !["Aurora","Karaoke","Neon","Cinema","Glass"].contains(p.style) { p.style = "Karaoke" }
        if !["Accurate","Vivid"].contains(p.paletteStyle) { p.paletteStyle = "Vivid" }
        if !["Music player","System audio"].contains(p.audioSource) { p.audioSource = "Music player" }
        if !["Loudness","Bass"].contains(p.audioResponse) { p.audioResponse = "Loudness" }
        for key in ["primary","secondary","lyricColor","highlight"] {
            let c: [Double]
            switch key { case "primary": c = p.primary; case "secondary": c = p.secondary; case "lyricColor": c = p.lyricColor; default: c = p.highlight }
            let valid = c.count == 3 && c.allSatisfy { $0.isFinite && (0...1).contains($0) }
            if !valid { switch key { case "primary": p.primary = [0.57,0.42,1]; case "secondary": p.secondary = [0.16,0.8,0.83]; case "lyricColor": p.lyricColor = [1,1,1]; default: p.highlight = [0.73,0.9,1] } }
        }
        p.songOffsets = p.songOffsets.mapValues { clamp($0,-10,10,0) }
        p.profiles = p.profiles.mapValues { profile in
            var result = profile
            result.horizontal = profile.horizontal.map { clamp($0,0.15,0.85,0.5) }
            result.vertical = profile.vertical.map { clamp($0,0.1,0.8,0.53) }
            return result
        }
        if !["Command Shift L","Command Option L","Control Option L","Disabled"].contains(p.pauseShortcut) { p.pauseShortcut = "Command Shift L" }
        return p
    }
    static func load(from store: UserDefaults) -> Self {
        if let data = store.data(forKey: "preferences.v2"), let decoded = try? JSONDecoder().decode(Self.self,from:data) { return decoded.validated() }
        // Read the complete legacy snapshot before assigning any observed properties.
        var p = Self()
        for (key,path) in [("enabled",\Self.enabled),("lights",\Self.lights),("lyrics",\Self.lyrics),("card",\Self.card),("autoColor",\Self.autoColor),("keepAwake",\Self.keepAwake)] { if let v = store.object(forKey:key) as? Bool { p[keyPath:path] = v } }
        for (key,path) in [("motion",\Self.motion),("style",\Self.style),("display",\Self.display)] { if let v = store.string(forKey:key) { p[keyPath:path] = v } }
        for (key,path) in [("thickness",\Self.thickness),("glow",\Self.glow),("brightness",\Self.brightness),("fontSize",\Self.fontSize),("vertical",\Self.vertical),("discoSpeed",\Self.discoSpeed)] { if let v = store.object(forKey:key) as? Double { p[keyPath:path] = v } }
        for (key,path) in [("primary",\Self.primary),("secondary",\Self.secondary),("lyricColor",\Self.lyricColor),("highlight",\Self.highlight)] { if let v = store.array(forKey:key) as? [Double] { p[keyPath:path] = v } }
        // Fixed-duration paging was not singing synchronization. New reading mode defaults to manual.
        return p.validated()
    }
    func write(to store: UserDefaults) { if let data = try? JSONEncoder().encode(validated()) { store.set(data,forKey:"preferences.v2") } }
}
struct SavedScene: Codable, Identifiable { var id = UUID(); var name: String; var preferences: PreferenceSnapshot }
struct DisplayChoice: Identifiable, Equatable {
    var id: String; var name: String
    @MainActor static func id(for screen: NSScreen) -> String {
        let number = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
        if let uuid = CGDisplayCreateUUIDFromDisplayID(number)?.takeRetainedValue() { return CFUUIDCreateString(nil,uuid) as String }
        return "display-\(number)"
    }
    @MainActor static var all: [Self] { NSScreen.screens.map { .init(id:id(for:$0),name:$0.localizedName) } }
}
