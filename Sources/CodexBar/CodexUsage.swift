import Foundation

struct CodexUsage: Equatable {
    var fiveHour: Window?
    var weekly: Window?

    struct Window: Decodable, Equatable {
        let usedPercent: Double
        let windowMinutes: Int?
        let resetsAt: TimeInterval?

        var remaining: Double? {
            if let resetsAt, resetsAt <= Date().timeIntervalSince1970 { return nil }
            return max(0, min(100, 100 - usedPercent))
        }

        enum CodingKeys: String, CodingKey {
            case usedPercent = "used_percent"
            case windowMinutes = "window_minutes"
            case resetsAt = "resets_at"
        }
    }

    private struct Event: Decodable {
        let timestamp: String
        let type: String
        let payload: Payload

        struct Payload: Decodable {
            let type: String
            let rateLimits: Limits?

            enum CodingKeys: String, CodingKey {
                case type
                case rateLimits = "rate_limits"
            }
        }

        struct Limits: Decodable {
            let limitID: String?
            let primary: Window?
            let secondary: Window?

            enum CodingKeys: String, CodingKey {
                case limitID = "limit_id"
                case primary, secondary
            }
        }
    }

    static func readLocalSessions() -> CodexUsage {
        let files = FileManager.default
        let home = ProcessInfo.processInfo.environment["CODEX_HOME"]
            .map { URL(fileURLWithPath: $0, isDirectory: true) }
            ?? files.homeDirectoryForCurrentUser.appendingPathComponent(".codex")
        let sessions = home.appendingPathComponent("sessions")
        let calendar = Calendar.current
        let today = Date()
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy/MM/dd"
        let key = URLResourceKey.contentModificationDateKey
        let rollouts = (0...7).flatMap { offset -> [(URL, Date)] in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { return [] }
            let directory = sessions.appendingPathComponent(formatter.string(from: day))
            let entries = (try? files.contentsOfDirectory(at: directory, includingPropertiesForKeys: [key])) ?? []
            return entries.compactMap { url in
                guard url.lastPathComponent.hasPrefix("rollout-"), url.pathExtension == "jsonl",
                      let modified = (try? url.resourceValues(forKeys: [key]))?.contentModificationDate
                else { return nil }
                return (url, modified)
            }
        }.sorted { $0.1 > $1.1 }

        let decoder = JSONDecoder()
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let plainISO = ISO8601DateFormatter()
        var latest: [Int: (date: Date, window: Window)] = [:]
        let tokenCount = Data("token_count".utf8)
        for (url, modified) in rollouts.prefix(16) {
            if let short = latest[300], let week = latest[10080],
               min(short.date, week.date) > modified { break }
            guard let tail = try? readTail(of: url) else { continue }
            var seen = Set<Int>()
            for line in tail.split(separator: 10).reversed() {
                guard line.range(of: tokenCount) != nil,
                      let event = try? decoder.decode(Event.self, from: Data(line)),
                      event.type == "event_msg", event.payload.type == "token_count",
                      let limits = event.payload.rateLimits,
                      limits.limitID == nil || limits.limitID == "codex",
                      let date = iso.date(from: event.timestamp) ?? plainISO.date(from: event.timestamp)
                else { continue }
                for window in [limits.primary, limits.secondary].compactMap({ $0 }) {
                    guard let minutes = window.windowMinutes else { continue }
                    guard minutes == 300 || minutes == 10080, seen.insert(minutes).inserted else { continue }
                    if latest[minutes].map({ date > $0.date }) ?? true {
                        latest[minutes] = (date, window)
                    }
                }
                if seen.count == 2 { break }
            }
        }
        return CodexUsage(fiveHour: latest[300]?.window, weekly: latest[10080]?.window)
    }

    private static func readTail(of url: URL) throws -> Data {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        let end = try handle.seekToEnd()
        let limit: UInt64 = 1_048_576
        let start = end > limit ? end - limit : 0
        try handle.seek(toOffset: start)
        let tail = try handle.read(upToCount: Int(end - start)) ?? Data()
        guard start > 0 else { return tail }
        guard let newline = tail.firstIndex(of: 10) else { return Data() }
        return Data(tail.suffix(from: tail.index(after: newline)))
    }
}
