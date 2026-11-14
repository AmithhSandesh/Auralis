import SwiftUI
import AppKit

struct AmbientView: View {
    @ObservedObject var studio: Studio
    @ObservedObject private var audio = AudioEnvelope.shared
    var preview = false
    var displayID = ""
    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation(minimumInterval: studio.animationInterval, paused: !studio.needsFrames)) { timeline in
                let time = timeline.date.timeIntervalSinceReferenceDate
                let rhythm = audio.rhythm
                let musicPhase = studio.audioActive ? rhythm.phase(at:time)*studio.discoSpeed : time*studio.discoSpeed/3
                let hasCard = studio.layerEnabled("card",on:displayID) && !studio.track.app.isEmpty
                let location = studio.location(on:displayID)
                let lyricBox = LyricLayout.bounds(in:geo.size,preview:preview,card:hasCard,location:CGPoint(x:location.0,y:preview ? 0.4 : location.1))
                let live = studio.audioActive && studio.effectiveMotion == "Music" ? studio.level : 0
                let flow = studio.effectiveMotion == "Flow" || (studio.effectiveMotion == "Music" && !studio.audioActive) ? (sin(time * 1.6) + 1) * 0.08 : 0
                let power = studio.brightness * (studio.effectiveMotion == "Music" && studio.audioActive ? 0.68 + live * 0.32 : 0.84 + flow)
                let border = preview ? max(2, studio.thickness * 0.65) : studio.thickness
                let blur = preview ? studio.glow * 0.48 : studio.glow
                let angle = studio.effectiveMotion == "Still" ? 0 : sin(time * 0.12) * 0.3
                let gradient = LinearGradient(colors: [studio.colorA, studio.colorB, studio.colorA], startPoint: UnitPoint(x: 0.1 + angle, y: 0), endPoint: UnitPoint(x: 0.9 - angle, y: 1))
                ZStack {
                    Group {
                    if studio.layerEnabled("lights",on:displayID) && ["Disco","Music"].contains(studio.effectiveMotion) {
                        DiscoRibbon(first: studio.colorA, second: studio.colorB, time: time, speed: studio.discoSpeed, thickness: border, glow: blur, brightness: studio.brightness, audioLevel: studio.level, audioActive: studio.audioActive, rhythm: rhythm, chasePhase: musicPhase, cornerRadius:studio.cornerRadius, notch:preview ? .zero : ScreenEdge.notch(on:displayID), compact: preview)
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
                        LyricsStage(studio:studio,index:index,width:lyricBox.width,height:lyricBox.height,lines:studio.lines,compact:preview,animationPhase:studio.effectiveMotion == "Still" ? 0 : (studio.audioActive ? rhythm.phase(at:time) : time*0.08))
                            .gesture(DragGesture(coordinateSpace:.named("overlay")).onChanged { value in if studio.editLayout && !preview { studio.moveLyrics(to:value.location,in:geo.size,on:displayID) } },including:studio.editLayout ? .all : .none)
                            .position(x:lyricBox.midX,y:lyricBox.midY)
                    }
                    if studio.layerEnabled("lyrics",on:displayID) && !studio.track.app.isEmpty && studio.lines.isEmpty {
                        if !studio.plainLyrics.isEmpty {
                            PlainLyricsStage(studio:studio,width:lyricBox.width,height:lyricBox.height,compact:preview)
                                .gesture(DragGesture(coordinateSpace:.named("overlay")).onChanged { value in if studio.editLayout && !preview { studio.moveLyrics(to:value.location,in:geo.size,on:displayID) } },including:studio.editLayout ? .all : .none)
                                .position(x:lyricBox.midX,y:lyricBox.midY)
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
                if studio.motion != "Still" && studio.reduceMotion && studio.respectReduceMotion {
                    HStack { Text("macOS Reduce Motion is keeping the lights still.").font(.system(size: 11)).foregroundStyle(.orange); Spacer(); Button("Enable animation in Auralis") { studio.respectReduceMotion = false } }
                }
                if studio.motion == "Disco" {
                    Text("Orbiting light trails and rising/falling waves follow live audio energy and detected rhythmic activity. Enable audio for automatic fast/slow response.").font(.system(size: 11)).foregroundStyle(.secondary)
                    HStack {
                        Text("Flow speed").font(.system(size: 12)).frame(width: 95, alignment: .leading)
                        Slider(value: $studio.discoSpeed, in: 0.5...5).tint(studio.colorB)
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
                HStack { VStack(alignment: .leading, spacing: 5) { Text(studio.audioStatus).font(.system(size: 11)); Text("Optional system audio permission. Audio is measured live and never saved.").font(.system(size: 10)).foregroundStyle(.secondary) }; Spacer(); Button(studio.audioRequested ? (studio.audioBusy ? "Cancel audio" : "Disable audio") : "Enable audio") { studio.toggleAudio() } }
                HStack { Button("Retry audio") { studio.retryAudio() }.disabled(studio.audioBusy); Button("Capture permission settings") { NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!) } }.font(.system(size:11))
                if studio.audioActive { AudioLevelView() }
                if ["Music","Disco"].contains(studio.effectiveMotion) && !studio.audioActive { Text("Enable audio for automatic fast/slow response. Until then, lighting is a decorative animation.").font(.system(size: 10)).foregroundStyle(.orange) }
            }
            displayControls
        }
    }
    var lyricControls: some View {
        VStack(spacing: 16) {
            panel("Lyrics") {
                Toggle("Show desktop lyrics", isOn: $studio.lyrics).toggleStyle(.switch)
                Picker("Display style", selection: $studio.style) { ForEach(["Aurora", "Karaoke", "Neon", "Cinema", "Glass"], id: \.self) { Text($0) } }.pickerStyle(.segmented)
                Text("Aurora floats artwork colors behind complete, readable lines. Real word timestamps highlight words when available.").font(.system(size: 10)).foregroundStyle(.secondary)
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
                Text("Open Spotify or Apple Music and play a song. Allow Automation when macOS asks. The playing app takes priority. If both play, the foreground player takes over; otherwise Auralis keeps its current player.").font(.system(size: 11)).foregroundStyle(.secondary)
                HStack { Button("Automation settings") { openPrivacy("Privacy_Automation") }; Button("Screen & audio settings") { openPrivacy("Privacy_ScreenCapture") } }
            }
            displayControls
        }
    }
    var displayControls: some View { displayControlsV2 }
    var about: some View {
        VStack(spacing: 16) {
            panel("Auralis 2.1 · Personal edition") {
                Text("Music, made visible.").font(.system(size: 30, weight: .semibold, design: .rounded)).foregroundStyle(LinearGradient(colors: [.purple, .cyan], startPoint: .leading, endPoint: .trailing))
                Text("Ambient edge lighting, artwork colors, synchronized lyrics and a floating player — in one native Mac app.").font(.system(size: 13)).lineSpacing(4)
                Text("Original software inspired by the publicly described features of Lumn and Verci. Not affiliated with either developer. No copied binaries, artwork, license checks or private services.").font(.system(size: 11)).foregroundStyle(.secondary)
            }
            panel("What to expect") {
                Text("• No subscription, activation or account.\n• Supports Apple silicon Macs with macOS 14 or later.\n• Spotify and Music use macOS Automation.\n• Audio-reactive glow uses ScreenCaptureKit with your permission.\n• Automatic LRCLIB search with lyrics.ovh fallback; saved lyrics work offline.\n• Real word timing is used from online Lyricsfile data or enhanced imports when available.\n• Full-line Aurora, Karaoke, Neon, Cinema and Glass presentations.\n• Secure lock-screen overlays are not supported.").font(.system(size: 12)).lineSpacing(7)
            }
            panel("Privacy") {
                Text("No telemetry. No microphone. No audio recording. Album artwork is retrieved from the URL provided by Spotify or locally from Music. Lyric lookups send track metadata to LRCLIB and, when needed, lyrics.ovh. Preferences and lyrics stay in your Mac user account. Audio capture receives only audio buffers; no screen images are processed or saved.").font(.system(size: 11)).foregroundStyle(.secondary).lineSpacing(4)
            }
        }
    }
    func openPrivacy(_ anchor: String) { if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(anchor)") { NSWorkspace.shared.open(url) } }
}
