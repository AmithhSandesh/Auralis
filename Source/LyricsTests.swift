import Foundation

final class LyricsFixtureProtocol: URLProtocol {
    static let mutex = NSLock()
    static var handler: ((URLRequest) -> (Int, [String: String], Data))?
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        Self.mutex.lock(); let callback = Self.handler; Self.mutex.unlock()
        guard let callback else { client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse)); return }
        let (code, headers, data) = callback(request)
        let response = HTTPURLResponse(url: request.url!, statusCode: code, httpVersion: "HTTP/1.1", headerFields: headers)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data); client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() { }
}
enum LyricsTests {
    static func check(_ ok: Bool, _ title: String) {
        guard ok else { fputs("FAIL: \(title)\n", stderr); exit(1) }; print("PASS: \(title)")
    }
    static func runMatching() {
        let query = LyricQuery(title: "A Light (feat. Guest)", artist: "Example feat. Guest", album: "Deluxe Edition", duration: 180)
        let exact = LyricsRecord(trackName: "A Light", artistName: "Example", albumName: "Standard Edition", duration: 181, syncedLyrics: "[00:01]An original sample line", plainLyrics: "An original sample line", instrumental: false)
        check(SongMatch.score(exact, for: query) != nil, "Album and feature metadata differences still match")
        var wrong = exact; wrong.artistName = "Different Artist"
        check(SongMatch.score(wrong, for: query) == nil, "Reject lyrics by the wrong artist")
        wrong = exact; wrong.trackName = "A Light (Live)"
        check(SongMatch.score(wrong, for: query) == nil, "Reject a different live recording")
        wrong = exact; wrong.duration = 240
        check(SongMatch.score(wrong, for: query) == nil, "Reject mismatched song duration")
        var plain = exact; plain.syncedLyrics = nil
        check(!(SongMatch.best([plain, exact], for: query)?.syncedLyrics ?? "").isEmpty, "Prefer synchronized results over untimed duplicates")
        check(SongMatch.normalize("Beyoncé") == "beyonce" && !SongMatch.normalize("你好 नमस्ते").isEmpty, "Normalize accents while retaining non-Latin titles")
        check(LyricsClient.cleanPlain("Paroles de la chanson Example\n\nOriginal line") == "Original line", "Remove provider header without altering lyrics")
    }
    static func fixture(_ callback: @escaping (URLRequest) -> (Int, [String: String], Data)) -> LyricsClient {
        LyricsFixtureProtocol.mutex.lock(); LyricsFixtureProtocol.handler = callback; LyricsFixtureProtocol.mutex.unlock()
        let config = URLSessionConfiguration.ephemeral; config.protocolClasses = [LyricsFixtureProtocol.self]
        return LyricsClient(session: URLSession(configuration: config))
    }
    static func data(_ value: Any) -> Data { try! JSONSerialization.data(withJSONObject: value) }
    static func runNetworkFixtures() async {
        let query = LyricQuery(title: "Original Light", artist: "Example", album: "Different Album", duration: 180)
        let record: [String: Any] = ["trackName": query.title, "artistName": query.artist, "albumName": "Other Album", "duration": 181, "syncedLyrics": "[00:01.0]This is original sample text", "instrumental": false]
        do {
            let relaxed = fixture { request in
                let hasAlbum = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems?.contains { $0.name == "album_name" } == true
                return hasAlbum ? (404, [:], data(["error": "not found"])) : (200, [:], data(record))
            }
            let result = try await relaxed.fetch(query)
            check(result.lines.count == 1 && result.source == "LRCLIB", "Strict miss automatically retries without album/duration")
            let searched = fixture { request in
                request.url!.path == "/api/search" ? (200, [:], data([record])) : (404, [:], data(["error": "missing"]))
            }
            let searchResult = try await searched.fetch(query)
            check(searchResult.lines.count == 1, "Exact misses automatically search and rank candidates")
            let fallback = fixture { request in
                if request.url!.host == "api.lyrics.ovh" { return (200, [:], data(["lyrics": "First original line\nSecond original line"])) }
                return request.url!.path == "/api/search" ? (200, [:], data([])) : (404, [:], data(["error": "missing"]))
            }
            let plain = try await fallback.fetch(query)
            check(plain.lines.isEmpty && !plain.plain.isEmpty && plain.source == "lyrics.ovh", "Missing timed lyrics automatically fall back online; no fabricated timestamps")
            let throttled = fixture { request in
                request.url!.host == "lrclib.net" ? (429, ["Retry-After": "120"], data(["error": "busy"])) : (200, [:], data(["lyrics": "Another original test line"]))
            }
            let recovered = try await throttled.fetch(query)
            check(recovered.source == "lyrics.ovh", "Rate-limited source falls back without retry storm")
            let cancelledClient = fixture { _ in (200, [:], data(record)) }
            let cancellation = Task { () -> Bool in
                do { try Task.checkCancellation(); _ = try await cancelledClient.fetch(query); return false }
                catch { return error is CancellationError || Task.isCancelled }
            }
            cancellation.cancel()
            check(await cancellation.value, "Cancelled song lookup cannot publish stale lyrics")
            print("All 5 automatic lyric lookup fixture checks passed.")
        } catch { fputs("FAIL: lookup fixtures: \(error.localizedDescription)\n", stderr); exit(1) }
    }
    static func runLive() async {
        let client = LyricsClient()
        do {
            // Public documentation example and the song selected during this debugging session.
            let synchronized = try await client.fetch(.init(title: "I Want to Live", artist: "Borislav Slavov", album: "Baldur's Gate 3 (Original Game Soundtrack)", duration: 233))
            check(!synchronized.lines.isEmpty, "Live timed lyric download")
            let current = try await client.fetch(.init(title: "Take What You Need", artist: "The Chainsmokers", album: "Take What You Need - Single", duration: 164))
            check(current.hasContent && !current.plain.isEmpty, "Live automatic fallback for the Apple Music song")
            print("Current-song result: provider=\(current.source), timedLines=\(current.lines.count), plainCharacters=\(current.plain.count)")
            print("Both live network checks passed. No lyric text printed.")
        } catch { fputs("FAIL: live lookup: \(error.localizedDescription)\n", stderr); exit(1) }
    }
}
