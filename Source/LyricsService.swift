import Foundation

struct LyricQuery: Equatable, Sendable {
    var title: String; var artist: String; var album: String; var duration: Double
}
struct LyricsResult: Codable, Sendable {
    var lines: [LyricLine]
    var plain: String
    var source: String
    var instrumental: Bool
    var fetchedAt: Date
    var hasContent: Bool { !lines.isEmpty || !plain.isEmpty || instrumental }
}
struct LyricsRecord: Codable, Sendable {
    var trackName: String?; var artistName: String?; var albumName: String?; var duration: Double?
    var syncedLyrics: String?; var plainLyrics: String?; var instrumental: Bool?
}
struct PlainResponse: Decodable { var lyrics: String? }
enum LyricsFailure: LocalizedError {
    case unavailable, busy(Date), service(String)
    var errorDescription: String? {
        switch self {
        case .unavailable: return "No lyrics published by either source yet"
        case .busy: return "Lyrics service is busy"
        case .service: return "Could not reach the lyric sources"
        }
    }
}

enum SongMatch {
    static func cleanTitle(_ input: String) -> String {
        input.replacingOccurrences(of: #"\s*[\(\[]\s*(?:feat\.?|ft\.?|featuring)\s+[^\)\]]*[\)\]]"#, with: "", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: #"\s*[-–—]\s*(?:\d{4}\s+)?remaster(?:ed)?(?:\s+\d{4})?\s*$"#, with: "", options: [.regularExpression, .caseInsensitive])
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
    static func normalize(_ value: String) -> String {
        value.folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .replacingOccurrences(of: "&", with: " and ")
            .replacingOccurrences(of: #"[^\p{L}\p{M}\p{N}]+"#, with: " ", options: .regularExpression)
            .split(separator: " ").joined(separator: " ")
    }
    static func mainArtist(_ value: String) -> String {
        let components = value.components(separatedBy: CharacterSet(charactersIn: ",;&"))
        let first = components.first ?? value
        return first.replacingOccurrences(of: #"\s+(?:feat\.?|ft\.?|featuring)\s+.*$"#, with: "", options: [.regularExpression, .caseInsensitive]).trimmingCharacters(in: .whitespaces)
    }
    static func artistMatches(_ a: String, _ b: String) -> Bool {
        let left = normalize(a), right = normalize(b)
        guard !left.isEmpty, !right.isEmpty else { return false }
        return left == right || normalize(mainArtist(a)) == normalize(mainArtist(b))
    }
    static func score(_ record: LyricsRecord, for query: LyricQuery) -> Double? {
        guard normalize(cleanTitle(record.trackName ?? "")) == normalize(cleanTitle(query.title)), artistMatches(record.artistName ?? "", query.artist) else { return nil }
        var score = 100.0
        if let duration = record.duration, query.duration > 0 {
            let delta = abs(duration - query.duration)
            guard delta <= max(8, query.duration * 0.06) else { return nil }
            score -= delta
        }
        if normalize(record.albumName ?? "") == normalize(query.album) { score += 5 }
        if !(record.syncedLyrics ?? "").isEmpty { score += 30 }
        return score
    }
    static func best(_ records: [LyricsRecord], for query: LyricQuery) -> LyricsRecord? {
        records.compactMap { record -> (LyricsRecord, Double)? in score(record, for: query).map { (record, $0) } }.max { $0.1 < $1.1 }?.0
    }
}

actor LyricsClient {
    private let session: URLSession
    private var blockedUntil: [String: Date] = [:]
    private var lastRequest = Date.distantPast
    init(session: URLSession = .shared) { self.session = session }
    private func get(_ host: String, path: String, items: [URLQueryItem] = []) async throws -> (Data, Int) {
        try Task.checkCancellation()
        if let blocked = blockedUntil[host], blocked > Date() { throw LyricsFailure.busy(blocked) }
        // Serialize requests from this actor and leave breathing room for the free services.
        let delay = 0.35 - Date().timeIntervalSince(lastRequest)
        if delay > 0 { try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000)) }
        lastRequest = Date()
        var components = URLComponents(); components.scheme = "https"; components.host = host; components.path = path
        if !items.isEmpty { components.queryItems = items }
        guard let url = components.url else { throw URLError(.badURL) }
        var request = URLRequest(url: url); request.timeoutInterval = 10
        request.setValue("Auralis/1.1 (personal macOS music companion)", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await session.data(for: request)
        try Task.checkCancellation()
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        if http.statusCode == 429 {
            let value = http.value(forHTTPHeaderField: "Retry-After") ?? "60"
            let formatter = DateFormatter(); formatter.locale = Locale(identifier: "en_US_POSIX"); formatter.timeZone = TimeZone(secondsFromGMT: 0); formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss z"
            let seconds = max(1, Double(value) ?? formatter.date(from: value).map { $0.timeIntervalSinceNow } ?? 60)
            let until = Date().addingTimeInterval(seconds + Double.random(in: 0...min(10, seconds * 0.2)))
            blockedUntil[host] = until; throw LyricsFailure.busy(until)
        }
        if http.statusCode >= 500 { throw LyricsFailure.service(host) }
        return (data, http.statusCode)
    }
    private func result(_ record: LyricsRecord) -> LyricsResult {
        LyricsResult(lines: LyricsParser.parse(record.syncedLyrics ?? ""), plain: Self.cleanPlain(record.plainLyrics ?? ""), source: "LRCLIB", instrumental: record.instrumental == true, fetchedAt: Date())
    }
    static func cleanPlain(_ input: String) -> String {
        var text = input.replacingOccurrences(of: "\r\n", with: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("Paroles de la chanson") || text.hasPrefix("Lyrics of the song") { text = text.components(separatedBy: "\n").dropFirst().joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines) }
        return text
    }
    func fetch(_ query: LyricQuery) async throws -> LyricsResult {
        var fallback: LyricsResult?
        var lastError: Error = LyricsFailure.unavailable
        let title = SongMatch.cleanTitle(query.title)
        let artist = SongMatch.mainArtist(query.artist)
        let base = [URLQueryItem(name: "track_name", value: query.title), .init(name: "artist_name", value: query.artist)]
        var exact = base
        if !query.album.isEmpty { exact.append(.init(name: "album_name", value: query.album)) }
        if query.duration >= 1 && query.duration <= 3600 { exact.append(.init(name: "duration", value: String(Int(query.duration.rounded())))) }
        var attempts: [(String, [URLQueryItem])] = [("/api/get", exact)]
        if exact != base { attempts.append(("/api/get", base)) }
        attempts.append(("/api/search", [.init(name: "track_name", value: title), .init(name: "artist_name", value: artist)]))
        if SongMatch.normalize(artist) != SongMatch.normalize(query.artist) || title != query.title {
            attempts.append(("/api/search", [.init(name: "q", value: "\(artist) \(title)")]))
        }
        for (path, items) in attempts {
            do {
                let (data, code) = try await get("lrclib.net", path: path, items: items)
                guard code == 200 else { continue }
                let record: LyricsRecord?
                if path == "/api/search" { record = SongMatch.best(try JSONDecoder().decode([LyricsRecord].self, from: data), for: query) }
                else {
                    let candidate = try JSONDecoder().decode(LyricsRecord.self, from: data)
                    record = SongMatch.score(candidate, for: query) == nil ? nil : candidate
                }
                guard let record else { continue }
                let lyrics = result(record)
                if !lyrics.lines.isEmpty || lyrics.instrumental { return lyrics }
                if !lyrics.plain.isEmpty { fallback = lyrics }
            } catch {
                if Task.isCancelled { throw CancellationError() }
                lastError = error
                // A throttled or unreachable source should not delay trying the other provider.
                if error is URLError || (error as? LyricsFailure).map({ if case .busy = $0 { return true }; return false }) == true { break }
            }
        }
        if let fallback { return fallback }
        do {
            // URLComponents.path escapes artist/title safely, including non-Latin scripts and punctuation.
            // A literal slash inside metadata needs to remain escaped as one path segment.
            var allowed = CharacterSet.urlPathAllowed; allowed.remove(charactersIn: "/?#%")
            let a = artist.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
            let t = title.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
            var components = URLComponents(); components.scheme = "https"; components.host = "api.lyrics.ovh"; components.percentEncodedPath = "/v1/\(a)/\(t)"
            guard let url = components.url else { throw URLError(.badURL) }
            // Use the common request path without double-escaping percent-encoded metadata.
            let (data, code) = try await getPlain(url)
            if code == 200 {
                let plain = Self.cleanPlain(try JSONDecoder().decode(PlainResponse.self, from: data).lyrics ?? "")
                if !plain.isEmpty { return .init(lines: [], plain: plain, source: "lyrics.ovh", instrumental: false, fetchedAt: Date()) }
            }
        } catch { if Task.isCancelled { throw CancellationError() }; lastError = error }
        throw lastError
    }
    private func getPlain(_ url: URL) async throws -> (Data, Int) {
        let host = url.host ?? "api.lyrics.ovh"
        if let blocked = blockedUntil[host], blocked > Date() { throw LyricsFailure.busy(blocked) }
        try Task.checkCancellation()
        var request = URLRequest(url: url); request.timeoutInterval = 12
        request.setValue("Auralis/1.1", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await session.data(for: request)
        try Task.checkCancellation()
        guard let response = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        if response.statusCode == 429 {
            let until = Date().addingTimeInterval(max(60, Double(response.value(forHTTPHeaderField: "Retry-After") ?? "60") ?? 60) + 2)
            blockedUntil[host] = until; throw LyricsFailure.busy(until)
        }
        return (data, response.statusCode)
    }
}
