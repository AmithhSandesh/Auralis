import Foundation
import Yams

enum LyricsfileReader {
    struct Document: Decodable {
        var version: String
        var metadata: Metadata
        var lines: [Line]?
        var plain: String?
    }
    struct Metadata: Decodable { var title: String?; var artist: String?; var instrumental: Bool? }
    struct Line: Decodable { var text: String; var start_ms: Int; var end_ms: Int?; var words: [Word]? }
    struct Word: Decodable { var text: String; var start_ms: Int; var end_ms: Int? }
    static func read(_ text: String) -> (lines:[LyricLine],plain:String,instrumental:Bool)? {
        guard text.utf8.count <= 2_000_000 else { return nil }
        // YAML is data only. Decoding into these structs ignores unknown keys;
        // there is no object construction, external resource loading or code evaluation.
        guard let document = try? YAMLDecoder().decode(Document.self,from:text), document.version == "1.0" else { return nil }
        if document.metadata.instrumental == true { return ([],"",true) }
        var result: [LyricLine] = []
        for line in document.lines ?? [] {
            guard line.start_ms >= 0, line.end_ms.map({$0 >= line.start_ms}) ?? true else { continue }
            let words: [LyricWord] = (line.words ?? []).filter { $0.start_ms >= 0 && ($0.end_ms == nil || $0.end_ms! >= $0.start_ms) }.map { word in
                .init(time:Double(word.start_ms)/1000,text:word.text,end:word.end_ms.map{Double($0)/1000},exactSpacing:true)
            }.sorted{$0.time < $1.time}
            result.append(.init(time:Double(line.start_ms)/1000,text:line.text,words:words,end:line.end_ms.map{Double($0)/1000}))
        }
        // Rendering currently has one active line; simultaneous lines are combined
        // rather than silently dropped or assigned duplicate SwiftUI identities.
        var merged: [Double:LyricLine] = [:]
        for line in result {
            if var previous = merged[line.time] {
                previous.text += "\n" + line.text; previous.words = []
                previous.end = [previous.end,line.end].compactMap{$0}.max(); merged[line.time] = previous
            } else { merged[line.time] = line }
        }
        return (merged.values.sorted{$0.time < $1.time},document.plain ?? "",false)
    }
}
