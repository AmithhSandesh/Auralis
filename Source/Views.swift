import SwiftUI
import AppKit

struct AmbientView: View {
    @ObservedObject var studio: Studio
    var preview = false
    var displayID = ""
    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation(minimumInterval: studio.animationInterval, paused: !studio.needsFrames)) { timeline in
                let time = timeline.date.timeIntervalSinceReferenceDate
                let live = studio.audioActive && studio.effectiveMotion == "Music" ? studio.level : 0
                let flow = studio.effectiveMotion == "Flow" || (studio.effectiveMotion == "Music" && !studio.audioActive) ? (sin(time * 1.6) + 1) * 0.08 : 0
                let power = studio.brightness * (studio.effectiveMotion == "Music" && studio.audioActive ? 0.68 + live * 0.32 : 0.84 + flow)
                let border = preview ? max(2, studio.thickness * 0.65) : studio.thickness
                let blur = preview ? studio.glow * 0.48 : studio.glow
                let angle = studio.effectiveMotion == "Still" ? 0 : sin(time * 0.12) * 0.3
                let gradient = LinearGradient(colors: [studio.colorA, studio.colorB, studio.colorA], startPoint: UnitPoint(x: 0.1 + angle, y: 0), endPoint: UnitPoint(x: 0.9 - angle, y: 1))
                ZStack {
                    Group {
                    if studio.layerEnabled("lights",on:displayID) && studio.effectiveMotion == "Disco" {
                        DiscoRibbon(first: studio.colorA, second: studio.colorB, time: time, speed: studio.discoSpeed, thickness: border, glow: blur, brightness: studio.brightness, audioLevel: studio.level, audioActive: studio.audioActive, cornerRadius:studio.cornerRadius, notch:preview ? .zero : ScreenEdge.notch(on:displayID), compact: preview)
                    } else if studio.layerEnabled("lights",on:displayID) {
                        // Bright core + near bloom + broad halo, composed on the GPU.
                        // Keep a visible light floor even during quiet passages.
                        ScreenEdge(radius:preview ? 20 : studio.cornerRadius,notch:preview ? .zero : ScreenEdge.notch(on:displayID))
                            .strokeBorder(gradient, lineWidth: border + blur * 1.15)
                            .blur(radius: max(1, blur * 0.58)).opacity(power * 0.8)
                        ScreenEdge(radius:preview ? 20 : studio.cornerRadius,notch:preview ? .zero : ScreenEdge.notch(on:displayID))
                            .strokeBorder(gradient, lineWidth: border * 2.4)
                            .blur(radius: max(1, blur * 0.17)).opacity(power)
                            .blendMode(.plusLighter)
                        ScreenEdge(radius:preview ? 20 : studio.cornerRadius,notch:preview ? .zero : ScreenEdge.notch(on:displayID))
                            .strokeBorder(gradient, lineWidth: border).opacity(power)
                        ScreenEdge(radius:preview ? 20 : studio.cornerRadius,notch:preview ? .zero : ScreenEdge.notch(on:displayID))
                            .strokeBorder(.white.opacity(0.7), lineWidth: max(0.7, border * 0.16))
                            .blur(radius: 0.4).opacity(power * 0.8)
                            .blendMode(.plusLighter)
                    }
                    }.padding(preview ? studio.horizontalMargin * 0.4 : studio.horizontalMargin).drawingGroup()
                    if studio.layerEnabled("lyrics",on:displayID) && !studio.track.app.isEmpty, let index = studio.activeIndex, studio.lines.indices.contains(index), !studio.lines[index].text.isEmpty {
                        LyricsStage(studio: studio, index: index, width: preview ? min(geo.size.width, geo.size.height * 1.05) : geo.size.width, lines: studio.lines)
                            .gesture(DragGesture(coordinateSpace:.named("overlay")).onChanged { value in if studio.editLayout && !preview { studio.moveLyrics(to:value.location,in:geo.size,on:displayID) } },including:studio.editLayout ? .all : .none)
                            .position(x: geo.size.width * (preview ? 0.5 : studio.location(on:displayID).0), y: geo.size.height * (preview ? min(studio.vertical, 0.45) : studio.location(on:displayID).1))
                    }
                    if studio.layerEnabled("lyrics",on:displayID) && !studio.track.app.isEmpty && studio.lines.isEmpty {
                        if !studio.plainLyrics.isEmpty {
                            PlainLyricsStage(studio: studio, width: preview ? min(geo.size.width, geo.size.height * 1.9) : geo.size.width, compact: preview)
                                .gesture(DragGesture(coordinateSpace:.named("overlay")).onChanged { value in if studio.editLayout && !preview { studio.moveLyrics(to:value.location,in:geo.size,on:displayID) } },including:studio.editLayout ? .all : .none)
                                .position(x: geo.size.width * (preview ? 0.5 : studio.location(on:displayID).0), y: geo.size.height * (preview ? 0.43 : studio.location(on:displayID).1))
                        } else if preview || Date().timeIntervalSince(studio.trackChangedAt) < 6 {
                            LyricNotice(studio: studio, compact: preview)
                                .frame(width: geo.size.width * 0.68)
                                .position(x: geo.size.width / 2, y: geo.size.height * 0.5)
                        }
                    } else if studio.layerEnabled("lyrics",on:displayID) && !studio.lines.isEmpty && studio.activeIndex == nil && studio.position + studio.lyricOffset < (studio.lines.first?.time ?? 0) {
                        Text("Lyrics begin in \(Int(max(1, (studio.lines.first?.time ?? 0) - studio.position - studio.lyricOffset)))s")
                            .font(.system(size: preview ? 11 : 16, weight: .medium))
                            .foregroundStyle(.white.opacity(0.8))
                            .position(x: geo.size.width / 2, y: geo.size.height * 0.5)
                    }
                    if studio.layerEnabled("card",on:displayID) && (preview || !studio.interactiveCard) && !studio.track.app.isEmpty {
                        NowPlaying(studio: studio, compact: preview)
                            .frame(maxWidth: min(380, geo.size.width * 0.7))
                            .position(x: geo.size.width / 2, y: geo.size.height - (preview ? 48 : 95))
                    }
                }
                .coordinateSpace(name:"overlay")
                .overlay(alignment:.top) {
                    if studio.editLayout && !preview {
                        HStack { Text("Drag lyrics to position them").font(.system(size:13,weight:.semibold)); Button("Done") { studio.editLayout = false } }
                            .padding(12).background(.regularMaterial,in:Capsule()).padding(.top,45)
                    }
                }
                .opacity(studio.shouldShow ? 1 : 0)
            }
        }.allowsHitTesting(studio.editLayout && !preview).accessibilityHidden(!preview)
    }
}
struct LyricNotice: View {
    @ObservedObject var studio: Studio
    var compact = false
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: studio.lyricsLoading ? "arrow.triangle.2.circlepath" : "text.quote")
                .font(.system(size: compact ? 18 : 26)).foregroundStyle(studio.colorB)
            Text(studio.lyricsLoading ? "Finding lyrics online…" : studio.lyricStatus)
                .font(.system(size: compact ? 10 : 14, weight: .medium)).multilineTextAlignment(.center)
            if !studio.lyricsLoading { Text("No import needed. New lookups happen automatically.").font(.system(size: compact ? 9 : 11)).foregroundStyle(.secondary).multilineTextAlignment(.center) }
        }.padding(compact ? 12 : 24).background(.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 16))
    }
}
struct PlainLyricsStage: View {
    @ObservedObject var studio: Studio
    var width: CGFloat
    var compact = false
    var body: some View {
        let pages = studio.plainPages
        let page = min(studio.readingPage, max(0, pages.count - 1))
        VStack(spacing: compact ? 9 : 18) {
            Text(pages.indices.contains(page) ? pages[page] : "")
                .font(.system(size: min(studio.fontSize * 0.82, width / 24), weight: .semibold, design: .rounded))
                .foregroundStyle(studio.lyricColor).multilineTextAlignment(.center)
                .lineSpacing(compact ? 3 : 8).lineLimit(compact ? 6 : 10)
                .shadow(color: .black.opacity(0.95), radius: 8, y: 2)
            HStack(spacing: 6) {
                Image(systemName: "text.book.closed")
                Text("\(studio.autoReadPlain ? "Auto-reading" : "Reading mode") · Timing unavailable · \(page + 1)/\(max(1, pages.count))")
            }.font(.system(size: compact ? 8 : 11, weight: .medium)).foregroundStyle(.white.opacity(0.8))
        }.padding(compact ? 12 : 24).frame(width: width * 0.8)
            .background(.black.opacity(0.32), in: RoundedRectangle(cornerRadius: 18))
    }
}
struct LyricsStage: View {
    @ObservedObject var studio: Studio
    var index: Int
    var width: CGFloat
    var lines: [LyricLine]
    var isLens: Bool { studio.style == "Fisheye" || studio.style == "Fisheye Visual" }
    var isVisual: Bool { studio.style == "Visual" || studio.style == "Fisheye Visual" }
    var textSize: CGFloat { min(studio.fontSize, width / 21) }
    func symbol(for text: String) -> String {
        let lower = text.lowercased()
        for (word, icon) in [("light", "sparkles"), ("heart", "heart.fill"), ("love", "heart.fill"), ("night", "moon.stars.fill"), ("sun", "sun.max.fill"), ("rain", "cloud.rain.fill"), ("fire", "flame.fill"), ("star", "star.fill"), ("home", "house.fill"), ("time", "clock.fill"), ("music", "music.note"), ("dream", "cloud.fill"), ("world", "globe"), ("fly", "bird.fill")] { if lower.contains(word) { return icon } }
        return "waveform"
    }
    var body: some View {
        Group {
        if !lines[index].words.isEmpty {
            WordStage(studio: studio, width: width, words: lines[index].words, fallback: lines[index].text)
        } else {
        VStack(spacing: textSize * 0.5) {
            ForEach((-2...2).filter { lines.indices.contains(index + $0) }, id: \.self) { relative in
                let line = lines[index + relative]
                HStack(spacing: 12) {
                    if relative == 0 && isVisual { Image(systemName: symbol(for: line.text)).foregroundStyle(studio.highlight).font(.system(size: textSize * 0.85)) }
                    if relative == 0 && !line.words.isEmpty {
                        Text(highlighted(line)).multilineTextAlignment(.center)
                    } else {
                        Text(line.text.isEmpty ? "♪" : line.text).foregroundStyle(relative == 0 ? studio.highlight : studio.lyricColor.opacity(abs(relative) == 1 ? 0.5 : 0.23)).multilineTextAlignment(.center)
                    }
                }
                .font(.system(size: textSize * (relative == 0 ? 1 : 0.86), weight: relative == 0 ? .bold : .medium, design: .rounded))
                .lineLimit(3)
                .minimumScaleFactor(0.65)
                .frame(maxWidth: width * 0.78)
                .scaleEffect(isLens ? (relative == 0 ? 1.1 : 1 - Double(abs(relative)) * 0.14) : 1)
                .rotation3DEffect(.degrees(studio.effectiveMotion == "Still" && studio.reduceMotion ? 0 : studio.style == "Ship" ? Double(relative) * -10 : isLens ? Double(relative) * 14 : 0), axis: (x: 1, y: 0, z: 0), perspective: 0.6)
                .blur(radius: isLens && abs(relative) == 2 ? 1 : 0)
                .shadow(color: .black.opacity(0.55), radius: 6, y: 2)
                .id(index + relative)
            }
        }
        .animation(studio.respectReduceMotion && studio.reduceMotion ? nil : .easeInOut(duration:0.32),value:index)
        }
        }
    }
    func highlighted(_ line: LyricLine) -> AttributedString {
        var result = AttributedString("")
        for (i, word) in line.words.enumerated() {
            var text = AttributedString((word.exactSpacing == true || i == 0 ? "" : " ") + word.text)
            text.foregroundColor = word.time <= studio.position + studio.lyricOffset ? NSColor(studio.highlight) : NSColor(studio.lyricColor).withAlphaComponent(0.4)
            result.append(text)
        }
        return result
    }
}
struct WordStage: View {
    @ObservedObject var studio: Studio
    var width: CGFloat
    var words: [LyricWord]
    var fallback = ""
    var current: Int? { words.lastIndex { $0.time <= studio.position + studio.lyricOffset && ($0.end.map { studio.position + studio.lyricOffset < $0 } ?? true) } }
    var size: CGFloat { min(studio.fontSize * 1.8, width / 9) }
    var lens: Bool { studio.style.contains("Fisheye") }
    var visual: Bool { studio.style.contains("Visual") }
    var body: some View {
        if let current {
            VStack(spacing: size * 0.08) {
                ForEach((-2...2).filter { words.indices.contains(current + $0) }, id: \.self) { relative in
                    let word = words[current + relative]
                    HStack(spacing: size * 0.2) {
                        Text(word.text.trimmingCharacters(in:.whitespaces))
                            .font(.system(size: size, weight: .bold, design: .rounded))
                            .foregroundStyle(relative == 0 ? studio.highlight : studio.lyricColor.opacity(abs(relative) == 1 ? 0.58 : 0.28))
                            .padding(.horizontal, relative == 0 ? 10 : 0)
                            .background(relative == 0 ? studio.colorA.opacity(0.35) : Color.clear, in: RoundedRectangle(cornerRadius: 6))
                        if visual && relative == 0 { Image(systemName: icon(word.text)).font(.system(size: size * 0.65)).foregroundStyle(studio.colorB) }
                    }
                    .lineLimit(1).minimumScaleFactor(0.35).frame(maxWidth: width * 0.75)
                    .scaleEffect(relative == 0 ? 1 : lens ? 1 - Double(abs(relative)) * 0.19 : 0.84)
                    .rotation3DEffect(.degrees(lens ? Double(relative) * 18 : studio.style == "Ship" ? Double(relative) * -13 : 0), axis: (x: 1, y: 0, z: 0), perspective: 0.7)
                    .shadow(color: .black.opacity(0.45), radius: 8, y: 2)
                }
            }
        } else { Text(fallback).font(.system(size:size * 0.6,weight:.medium,design:.rounded)).foregroundStyle(studio.lyricColor.opacity(0.6)).multilineTextAlignment(.center) }
    }
    func icon(_ word: String) -> String {
        let text = word.lowercased()
        let map = [("light", "sparkles"), ("love", "heart.fill"), ("heart", "heart.fill"), ("night", "moon.stars.fill"), ("rain", "cloud.rain.fill"), ("sun", "sun.max.fill"), ("fire", "flame.fill"), ("star", "star.fill"), ("time", "clock.fill"), ("moment", "hourglass"), ("home", "house.fill"), ("music", "music.note"), ("world", "globe"), ("dream", "cloud.fill"), ("you", "person.fill")]
        return map.first { text.contains($0.0) }?.1 ?? "waveform"
    }
}
struct NowPlaying: View {
    @ObservedObject var studio: Studio
    var compact = false
    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 9).fill(LinearGradient(colors: [studio.colorA, studio.colorB], startPoint: .topLeading, endPoint: .bottomTrailing))
                if let art = studio.artwork { Image(nsImage: art).resizable().scaledToFill() }
                else { Image(systemName: "music.note").font(.system(size: compact ? 20 : 26, weight: .medium)).foregroundStyle(.white) }
            }.frame(width: compact ? 42 : 58, height: compact ? 42 : 58).clipShape(RoundedRectangle(cornerRadius: 9))
            VStack(alignment: .leading, spacing: 4) {
                Text(studio.track.title).font(.system(size: compact ? 11 : 14, weight: .semibold)).lineLimit(1)
                Text(studio.track.artist).font(.system(size: compact ? 9 : 12)).foregroundStyle(.secondary).lineLimit(1)
                GeometryReader { geo in
                    Capsule().fill(.white.opacity(0.15))
                    Capsule().fill(studio.colorA).frame(width: geo.size.width * max(0, min(1, studio.position / max(1, studio.track.duration))))
                }.frame(height: 3)
            }
            Image(systemName: studio.track.playing ? "waveform" : "pause.fill").foregroundStyle(studio.colorB)
        }.padding(compact ? 10 : 14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: compact ? 16 : 22))
        .overlay(RoundedRectangle(cornerRadius: compact ? 16 : 22).stroke(.white.opacity(0.12), lineWidth: 1))
        .shadow(color: .black.opacity(0.25), radius: 24, y: 8)
    }
}
struct StudioView: View {
    @ObservedObject var studio = Studio.shared
    var tab: String { studio.selectedTab }
    let tabs: [(String, String)] = [("Setup","checkmark.shield"),("Lighting", "light.beacon.max"), ("Lyrics", "text.alignleft"), ("Playback", "play.circle"),("Settings","gearshape"), ("About", "info.circle")]
    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Image(systemName: "waveform.path").font(.title2).foregroundStyle(LinearGradient(colors: [.purple, .cyan], startPoint: .topLeading, endPoint: .bottomTrailing))
                    Text("Auralis").font(.system(size: 25, weight: .semibold, design: .rounded))
                }.padding(.top, 28).padding(.bottom, 3)
                Text("LIGHT + LYRICS").font(.system(size: 9, weight: .bold)).tracking(2).foregroundStyle(.secondary).padding(.bottom, 28)
                ForEach(tabs, id: \.0) { item in
                    Button { studio.selectedTab = item.0 } label: {
                        Label(item.0, systemImage: item.1).font(.system(size: 13, weight: .medium)).frame(maxWidth: .infinity, alignment: .leading).padding(11)
                            .background(tab == item.0 ? Color.white.opacity(0.09) : .clear, in: RoundedRectangle(cornerRadius: 9))
                    }.buttonStyle(.plain).foregroundStyle(tab == item.0 ? .white : .white.opacity(0.5))
                }
                Spacer()
                VStack(alignment: .leading, spacing: 9) {
                    HStack(spacing: 6) { Circle().fill(studio.enabled ? Color.green : Color.gray).frame(width: 6, height: 6); Text(studio.enabled ? "Your space, in harmony" : "Visuals paused").font(.system(size: 10)) }
                    Text("Local app. No account.\nNo subscription.").font(.system(size: 10)).foregroundStyle(.secondary).lineSpacing(3)
                }.padding(.bottom, 20)
            }.padding(.horizontal, 18).frame(width: 155).background(Color(red: 0.065, green: 0.07, blue: 0.1))
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(tabHeading).font(.system(size: 26, weight: .semibold, design: .rounded))
                            Text(tabSubtitle).font(.system(size: 12)).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Toggle("Active", isOn: $studio.enabled).toggleStyle(.switch).labelsHidden().help("Enable or pause all desktop visuals")
                    }
                    if ["Lighting","Lyrics","Playback"].contains(tab) { preview }
                    if tab == "Setup" { setupControls }
                    if tab == "Settings" { settingsControls }
                    if tab == "Lighting" { lightingControls }
                    if tab == "Lyrics" { lyricControls }
                    if tab == "Playback" { playbackControls }
                    if tab == "About" { about }
                }.padding(28)
            }.background(Color(red: 0.09, green: 0.095, blue: 0.13))
        }.frame(minWidth: 900, idealWidth: 960, minHeight: 740, idealHeight: 800).preferredColorScheme(.dark)
    }
    var preview: some View {
        VStack(spacing: 10) {
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 20).fill(LinearGradient(colors: [Color(red: 0.15, green: 0.14, blue: 0.23), Color(red: 0.06, green: 0.1, blue: 0.16), Color(red: 0.1, green: 0.06, blue: 0.18)], startPoint: .topLeading, endPoint: .bottomTrailing))
                Ellipse().fill(studio.colorA.opacity(0.13)).blur(radius: 50).frame(width: 260, height: 130).offset(x: 50, y: 70)
                AmbientView(studio: studio, preview: true).clipShape(RoundedRectangle(cornerRadius: 20))
                if studio.track.app.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "music.note").font(.system(size: 25)).foregroundStyle(studio.colorB)
                        Text("Your music belongs here.").font(.system(size: 15, weight: .medium))
                        Text("Play a song, or explore the preview below.").font(.system(size: 11)).foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                Text(studio.demo ? "PREVIEW" : "LIVE CANVAS").font(.system(size: 8, weight: .bold)).tracking(2).foregroundStyle(.white.opacity(0.45)).padding(16)
            }.frame(height: 265)
            HStack {
                VStack(alignment: .leading, spacing: 4) { Text(studio.connection); if !studio.track.app.isEmpty { Text(studio.lyricStatus).foregroundStyle(studio.plainLyrics.isEmpty && studio.lines.isEmpty ? Color.orange : studio.colorB) } }.font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(2)
                Spacer()
                Button(studio.demo ? "End preview" : "Try preview", systemImage: studio.demo ? "stop.circle" : "play.circle") { studio.toggleDemo() }.font(.system(size: 11)).buttonStyle(.plain).foregroundStyle(studio.colorB)
            }
        }
    }
    func panel<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 15) {
            Text(title.uppercased()).font(.system(size: 10, weight: .semibold)).tracking(1.6).foregroundStyle(.secondary)
            content()
        }.padding(18).frame(maxWidth: .infinity, alignment: .leading).background(.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 14))
    }
    func slider(_ title: String, value: Binding<Double>, range: ClosedRange<Double>, suffix: String = "") -> some View {
        HStack(spacing: 18) { Text(title).font(.system(size: 12)).frame(width: 95, alignment: .leading); Slider(value: value, in: range).tint(studio.colorA); Text(String(format: "%.0f", value.wrappedValue) + suffix).font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary).frame(width: 40, alignment: .trailing) }
    }
    var lightingControls: some View {
        VStack(spacing: 16) {
            scenesControls
            panel("Ambient lighting") {
                Toggle("Edge lighting", isOn: $studio.lights).toggleStyle(.switch)
                Picker("Animation", selection: $studio.motion) { Text("Still").tag("Still"); Text("Flow").tag("Flow"); Text("Music").tag("Music"); Text("Disco").tag("Disco") }.pickerStyle(.segmented)
                if studio.motion == "Disco" {
                    Text("Color ribbons flow around the bezel. Follow album artwork matches the song’s palette; optional audio capture adds a music pulse.").font(.system(size: 11)).foregroundStyle(.secondary)
                    HStack {
                        Text("Flow speed").font(.system(size: 12)).frame(width: 95, alignment: .leading)
                        Slider(value: $studio.discoSpeed, in: 0.25...2.5).tint(studio.colorB)
                        Text(String(format: "%.2f×", studio.discoSpeed)).font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary).frame(width: 48)
                    }
                }
                HStack { Text("Neon lighting").font(.system(size: 11)).foregroundStyle(.secondary); Spacer(); Button("Apply vivid preset", systemImage: "sparkles") { studio.vividPreset() } }
                slider("Thickness", value: $studio.thickness, range: 1...24, suffix: " px")
                slider("Glow", value: $studio.glow, range: 0...100)
                HStack { Text("Brightness").font(.system(size: 12)).frame(width: 95, alignment: .leading); Slider(value: $studio.brightness, in: 0.1...1).tint(studio.colorA); Text("\(Int(studio.brightness * 100))%").font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary).frame(width: 40, alignment: .trailing) }
            }
            panel("Your palette") {
                Toggle("Follow album artwork", isOn: $studio.autoColor).toggleStyle(.switch)
                Picker("Artwork colors",selection:$studio.paletteStyle) { Text("Accurate").tag("Accurate"); Text("Vivid").tag("Vivid") }.pickerStyle(.segmented)
                HStack { ColorPicker("Primary", selection: $studio.primary, supportsOpacity: false); Spacer(minLength: 40); ColorPicker("Secondary", selection: $studio.secondary, supportsOpacity: false) }.font(.system(size: 12))
                Text(studio.autoColor ? "Artwork hues are boosted to full brightness and rich saturation; your palette is used when artwork is unavailable." : "Your two colors stay in control.").font(.system(size: 10)).foregroundStyle(.secondary)
            }
            panel("Audio response") {
                Picker("Audio source",selection:$studio.audioSource) { Text("Music player only").tag("Music player"); Text("All system audio").tag("System audio") }
                Picker("Response",selection:$studio.audioResponse) { Text("Loudness").tag("Loudness"); Text("Bass energy").tag("Bass") }.pickerStyle(.segmented)
                HStack { Text("Sensitivity").font(.system(size:12)); Slider(value:$studio.sensitivity,in:0.2...3).tint(studio.colorB) }
                HStack { VStack(alignment: .leading, spacing: 5) { Text(studio.audioStatus).font(.system(size: 11)); Text("Optional system audio permission. Audio is measured live and never saved.").font(.system(size: 10)).foregroundStyle(.secondary) }; Spacer(); Button(studio.audioRequested ? "Disable audio" : "Enable audio") { studio.toggleAudio() }.disabled(studio.audioBusy) }
                if studio.audioActive { AudioLevelView() }
                if studio.effectiveMotion == "Music" && !studio.audioActive { Text("Enable audio for real music response. Until then, the vivid glow flows gently.").font(.system(size: 10)).foregroundStyle(.orange) }
            }
            displayControls
        }
    }
    var lyricControls: some View {
        VStack(spacing: 16) {
            panel("Lyrics") {
                Toggle("Show desktop lyrics", isOn: $studio.lyrics).toggleStyle(.switch)
                Picker("Display style", selection: $studio.style) { ForEach(["Ship", "Fisheye", "Fisheye Visual", "Visual"], id: \.self) { Text($0) } }.pickerStyle(.segmented)
                Text(studio.style == "Ship" ? "A gently tilted stack of lines." : studio.style == "Visual" ? "Focused lyrics with matching symbols." : "A curved perspective with the current line brought forward.").font(.system(size: 10)).foregroundStyle(.secondary)
                slider("Text size", value: $studio.fontSize, range: 22...64, suffix: " pt")
                HStack { Text("Position").font(.system(size: 12)).frame(width: 95, alignment: .leading); Slider(value: $studio.vertical, in: 0.25...0.7).tint(studio.colorA); Text("\(Int(studio.vertical * 100))%").font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary).frame(width: 40, alignment: .trailing) }
                HStack { ColorPicker("Lyrics", selection: $studio.lyricColor, supportsOpacity: false); Spacer(minLength: 40); ColorPicker("Highlight", selection: $studio.highlight, supportsOpacity: false) }.font(.system(size: 12))
            }
            panel("Timing & source") {
                HStack { Text(studio.lyricStatus).font(.system(size: 12)).textSelection(.enabled); if studio.lyricsLoading { ProgressView().controlSize(.small) } }
                HStack { Text("This song’s timing").font(.system(size: 12)); Spacer(); Button("−0.1s") { studio.lyricOffset = max(-10, studio.lyricOffset - 0.1) }; Text(String(format: "%+.1fs", studio.lyricOffset)).monospacedDigit().frame(width: 55); Button("+0.1s") { studio.lyricOffset = min(10, studio.lyricOffset + 0.1) }; Button("Reset") { studio.lyricOffset = 0 } }.font(.system(size: 11))
                if !studio.plainLyrics.isEmpty {
                    Toggle("Auto-page untimed lyrics (reading mode)", isOn: $studio.autoReadPlain).toggleStyle(.switch)
                    Text("Optional reading pages spread across the track duration. This is not vocal synchronization. Use manual pages or the full reader for untimed lyrics.").font(.system(size: 10)).foregroundStyle(.secondary)
                    HStack {
                        Button("Previous page") { let previous = studio.readingPage - 1; studio.autoReadPlain = false; studio.plainPage = max(0, previous) }
                        Text("\(studio.readingPage + 1) / \(max(1, studio.plainPages.count))").font(.system(size: 11)).monospacedDigit()
                        Button("Next page") { let next = studio.readingPage + 1; studio.autoReadPlain = false; studio.plainPage = min(max(0, studio.plainPages.count - 1), next) }
                    }
                    ScrollView { Text(studio.plainLyrics).font(.system(size: 14)).lineSpacing(6).frame(maxWidth: .infinity, alignment: .leading).textSelection(.enabled).padding(12) }
                        .frame(height: 210).background(.black.opacity(0.2), in: RoundedRectangle(cornerRadius: 10))
                }
                HStack { Button("Import lyrics…", systemImage: "square.and.arrow.down") { studio.importLyrics() }; Button("Retry lookup", systemImage: "arrow.clockwise") { studio.loadLyrics(force: true) }.disabled(studio.demo || studio.track.app.isEmpty) }
                Text("Automatic online lyrics: LRCLIB exact match → broader search → lyrics.ovh fallback. Song metadata is sent to these sources. Untimed results appear in reading mode; no timing is invented. Positive adjustment advances timed lyrics.").font(.system(size: 10)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            if !studio.lines.isEmpty {
                panel("Full lyric reader") {
                    ScrollView { Text(studio.lines.map(\.text).joined(separator:"\n")).font(.system(size:14)).lineSpacing(6).textSelection(.enabled).frame(maxWidth:.infinity,alignment:.leading).padding(10) }
                        .frame(height:190).accessibilityLabel("Full lyric reader")
                }
            }
            searchControls
            panel("Visibility") {
                Text("Lyrics appear above your unlocked desktop and apps. This build does not display over the secure macOS lock screen.").font(.system(size: 11)).foregroundStyle(.secondary)
                Toggle("Keep display awake during playback", isOn: $studio.keepAwake).toggleStyle(.switch)
            }
        }
    }
    var playbackControls: some View {
        VStack(spacing: 16) {
            panel("Now playing") {
                Text(studio.track.title).font(.title3.bold()).textSelection(.enabled)
                Text(studio.track.artist).foregroundStyle(.secondary)
                HStack(spacing: 24) { Button { studio.command("previous track") } label: { Image(systemName: "backward.end.fill") }; Button { studio.command("playpause") } label: { Image(systemName: studio.track.playing ? "pause.fill" : "play.fill") }; Button { studio.command("next track") } label: { Image(systemName: "forward.end.fill") } }.buttonStyle(.bordered).disabled(studio.demo || studio.track.app.isEmpty)
                Toggle("Floating now-playing card", isOn: $studio.card).toggleStyle(.switch)
            }
            panel("Connection") {
                Text(studio.connection).font(.system(size: 12)).textSelection(.enabled)
                Text("Open Spotify or Apple Music and play a song. Allow Automation when macOS asks. When both apps are open, the playing app takes priority; Spotify wins if both are playing.").font(.system(size: 11)).foregroundStyle(.secondary)
                HStack { Button("Automation settings") { openPrivacy("Privacy_Automation") }; Button("Screen & audio settings") { openPrivacy("Privacy_ScreenCapture") } }
            }
            displayControls
        }
    }
    var displayControls: some View { displayControlsV2 }
    var about: some View {
        VStack(spacing: 16) {
            panel("Auralis 2.0 · Personal edition") {
                Text("Music, made visible.").font(.system(size: 30, weight: .semibold, design: .rounded)).foregroundStyle(LinearGradient(colors: [.purple, .cyan], startPoint: .leading, endPoint: .trailing))
                Text("Ambient edge lighting, artwork colors, synchronized lyrics and a floating player — in one native Mac app.").font(.system(size: 13)).lineSpacing(4)
                Text("Original software inspired by the publicly described features of Lumn and Verci. Not affiliated with either developer. No copied binaries, artwork, license checks or private services.").font(.system(size: 11)).foregroundStyle(.secondary)
            }
            panel("What to expect") {
                Text("• No subscription, activation or account.\n• Supports Apple silicon Macs with macOS 14 or later.\n• Spotify and Music use macOS Automation.\n• Audio-reactive glow uses ScreenCaptureKit with your permission.\n• Automatic LRCLIB search with lyrics.ovh fallback; saved lyrics work offline.\n• Real word timing is used from online Lyricsfile data or enhanced imports when available.\n• Curved lyrics approximate a fisheye effect; no Metal lens shader.\n• Secure lock-screen overlays are not supported.").font(.system(size: 12)).lineSpacing(7)
            }
            panel("Privacy") {
                Text("No telemetry. No microphone. No audio recording. Album artwork is retrieved from the URL provided by Spotify or locally from Music. Lyric lookups send track metadata to LRCLIB and, when needed, lyrics.ovh. Preferences and lyrics stay in your Mac user account. Audio capture receives only audio buffers; no screen images are processed or saved.").font(.system(size: 11)).foregroundStyle(.secondary).lineSpacing(4)
            }
        }
    }
    func openPrivacy(_ anchor: String) { if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(anchor)") { NSWorkspace.shared.open(url) } }
}
