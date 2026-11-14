import Foundation

struct LyricWord: Codable, Equatable, Sendable { var time: Double; var text: String; var end: Double? = nil; var exactSpacing: Bool? = nil }
struct LyricLine: Codable, Equatable, Identifiable, Sendable {
    var time: Double
    var text: String
    var words: [LyricWord]
    var end: Double? = nil
    var id: Double { time }
}
enum LyricsParser {
    static func timestamp(_ s: String) -> Double? {
        let bits = s.split(separator: ":"); guard bits.count == 2, let m = Double(bits[0]), let sec = Double(bits[1]), m >= 0, sec >= 0, sec < 60 else { return nil }
        let time = m * 60 + sec
        return time.isFinite && time <= 31_536_000 ? time : nil
    }
    static func parse(_ content: String) -> [LyricLine] {
        guard content.utf8.count <= 2_000_000 else { return [] }
        let lineRE = try! NSRegularExpression(pattern: #"\[(\d+:\d+(?:\.\d+)?)\]"#)
        let wordRE = try! NSRegularExpression(pattern: #"<(\d+:\d+(?:\.\d+)?)>"#)
        let offsetRE = try! NSRegularExpression(pattern: #"\[offset:([+-]?\d+)\]"#)
        let all = content as NSString
        let rawOffset = offsetRE.firstMatch(in: content, range: NSRange(location: 0, length: all.length)).flatMap { Double(all.substring(with: $0.range(at: 1))) }.map { $0 / 1000 } ?? 0
        let offset = rawOffset.isFinite && abs(rawOffset) <= 3600 ? rawOffset : 0
        var result: [LyricLine] = []
        for raw in content.components(separatedBy: .newlines) {
            let ns = raw as NSString
            let tags = lineRE.matches(in: raw, range: NSRange(location: 0, length: ns.length))
            guard let last = tags.last else { continue }
            let tail = ns.substring(from: last.range.location + last.range.length)
            let body = tail as NSString
            let matches = wordRE.matches(in: tail, range: NSRange(location: 0, length: body.length))
            var words: [LyricWord] = []
            for (i, match) in matches.enumerated() {
                let start = match.range.location + match.range.length
                let end = i + 1 < matches.count ? matches[i + 1].range.location : body.length
                let text = body.substring(with: NSRange(location: start, length: end - start)).trimmingCharacters(in: .whitespaces)
                if let time = timestamp(body.substring(with: match.range(at: 1))), !text.isEmpty { words.append(.init(time: max(0, time + offset), text: text)) }
            }
            let clean = wordRE.stringByReplacingMatches(in: tail, range: NSRange(location: 0, length: body.length), withTemplate: "").trimmingCharacters(in: .whitespaces)
            for tag in tags {
                if let time = timestamp(ns.substring(with: tag.range(at: 1))) {
                    result.append(.init(time: max(0, time + offset), text: clean, words: tags.count == 1 ? words : []))
                }
            }
        }
        // One stable entry per timestamp keeps SwiftUI identity and lyric lookup deterministic.
        var unique: [Double: LyricLine] = [:]
        for line in result { unique[line.time] = line }
        return unique.values.sorted { $0.time < $1.time }
    }
    static func index(at time: Double, in lines: [LyricLine]) -> Int? {
        var low = 0, high = lines.count
        while low < high { let mid = (low + high) / 2; if lines[mid].time <= time { low = mid + 1 } else { high = mid } }
        return low > 0 ? low - 1 : nil
    }
}
