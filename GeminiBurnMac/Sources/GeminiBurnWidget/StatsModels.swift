import Foundation
import WidgetKit

struct StatsResponse: Codable {
    let status: String
    let updatedAt: String
    let today: TodayStats
    let week: WeekStats
    let pace: PaceStats
    let session: SessionStats
    let contextWindow: ContextWindowStats?
    let quotas: QuotasStats?
    let performance: PerformanceStats?
    let sparkline: [SparklineDay]
    let selectedDay: String?

    enum CodingKeys: String, CodingKey {
        case status
        case updatedAt = "updated_at"
        case today, week, pace, session
        case contextWindow = "context_window"
        case quotas, performance, sparkline
        case selectedDay = "selected_day"
    }
}

struct ContextWindowStats: Codable {
    let used: Int
    let usedFmt: String
    let limit: Int
    let limitFmt: String
    let pct: Double
    let cacheReadFmt: String
    let cacheHitPct: Double
    let breakdown: ContextBreakdown

    enum CodingKeys: String, CodingKey {
        case used, limit, pct, breakdown
        case usedFmt = "used_fmt"
        case limitFmt = "limit_fmt"
        case cacheReadFmt = "cache_read_fmt"
        case cacheHitPct = "cache_hit_pct"
    }
}

struct ContextBreakdown: Codable {
    let assistant: Int
    let assistantFmt: String
    let toolResults: Int
    let toolResultsFmt: String
    let userInput: Int
    let userInputFmt: String
    let system: Int
    let systemFmt: String

    enum CodingKeys: String, CodingKey {
        case assistant, system
        case assistantFmt = "assistant_fmt"
        case toolResults = "tool_results"
        case toolResultsFmt = "tool_results_fmt"
        case userInput = "user_input"
        case userInputFmt = "user_input_fmt"
        case systemFmt = "system_fmt"
    }
}

struct QuotasStats: Codable {
    let fiveHour: QuotaWindow
    let weekly: QuotaWindow

    enum CodingKeys: String, CodingKey {
        case fiveHour = "five_hour"
        case weekly
    }
}

struct QuotaWindow: Codable {
    let reqs: Int
    let tokens: Int
    let tokensFmt: String
    let costUsd: Double
    let pct: Double
    let resetsIn: String

    enum CodingKeys: String, CodingKey {
        case reqs, tokens, pct
        case tokensFmt = "tokens_fmt"
        case costUsd = "cost_usd"
        case resetsIn = "resets_in"
    }
}

struct PerformanceStats: Codable {
    let outputSpeedTokS: Double
    let avgSpeedTokS: Double
    let stepCostUsd: Double
    let todayCostUsd: Double
    let stepsCount: Int

    enum CodingKeys: String, CodingKey {
        case outputSpeedTokS = "output_speed_tok_s"
        case avgSpeedTokS = "avg_speed_tok_s"
        case stepCostUsd = "step_cost_usd"
        case todayCostUsd = "today_cost_usd"
        case stepsCount = "steps_count"
    }
}

struct TodayStats: Codable {
    let reqs: Int
    let totalTokensFmt: String
    let tokensInFmt: String
    let tokensOutFmt: String
    let limit: Int
    let pct: Double

    enum CodingKeys: String, CodingKey {
        case reqs, limit, pct
        case totalTokensFmt = "total_tokens_fmt"
        case tokensInFmt = "tokens_in_fmt"
        case tokensOutFmt = "tokens_out_fmt"
    }
}

struct WeekStats: Codable {
    let reqs: Int
    let totalTokensFmt: String

    enum CodingKeys: String, CodingKey {
        case reqs
        case totalTokensFmt = "total_tokens_fmt"
    }
}

struct PaceStats: Codable {
    let reqsHour: Int
    let tokensHourFmt: String
    let label: String
    let paceClass: String

    enum CodingKeys: String, CodingKey {
        case label
        case reqsHour = "reqs_hour"
        case tokensHourFmt = "tokens_hour_fmt"
        case paceClass = "class"
    }
}

struct SessionStats: Codable {
    let activeConvShort: String
    let model: String
    let toolsCount: Int
    let lastActive: String

    enum CodingKeys: String, CodingKey {
        case model
        case activeConvShort = "active_conv_short"
        case toolsCount = "tools_count"
        case lastActive = "last_active"
    }
}

struct SparklineDay: Codable, Identifiable {
    var id: String { date }
    let date: String
    let dateShort: String?
    let label: String
    let reqs: Int
    let tokensFmt: String
    let tokensInFmt: String?
    let tokensOutFmt: String?
    let costUsd: Double?
    let pct: Double?
    let isToday: Bool

    enum CodingKeys: String, CodingKey {
        case date, label, reqs, pct
        case dateShort = "date_short"
        case tokensFmt = "tokens_fmt"
        case tokensInFmt = "tokens_in_fmt"
        case tokensOutFmt = "tokens_out_fmt"
        case costUsd = "cost_usd"
        case isToday = "is_today"
    }
}

struct BurnEntry: TimelineEntry {
    let date: Date
    let stats: StatsResponse
    let isConnected: Bool

    static let placeholder = BurnEntry(
        date: Date(),
        stats: StatsResponse(
            status: "connected",
            updatedAt: "--:--:--",
            today: TodayStats(reqs: 142, totalTokensFmt: "1.24M", tokensInFmt: "1.10M", tokensOutFmt: "140K", limit: 500, pct: 28.4),
            week: WeekStats(reqs: 410, totalTokensFmt: "3.42M"),
            pace: PaceStats(reqsHour: 24, tokensHourFmt: "210K", label: "Ativo ⚡", paceClass: "active"),
            session: SessionStats(activeConvShort: "497ad1b2...", model: "Gemini 3.8 Flash", toolsCount: 1280, lastActive: "agora"),
            contextWindow: ContextWindowStats(
                used: 295200, usedFmt: "295.2K", limit: 512000, limitFmt: "512.0K", pct: 57.7,
                cacheReadFmt: "210.4K", cacheHitPct: 71.3,
                breakdown: ContextBreakdown(
                    assistant: 192600, assistantFmt: "192.6K",
                    toolResults: 55100, toolResultsFmt: "55.1K",
                    userInput: 29900, userInputFmt: "29.9K",
                    system: 17600, systemFmt: "17.6K"
                )
            ),
            quotas: QuotasStats(
                fiveHour: QuotaWindow(reqs: 48, tokens: 5500000, tokensFmt: "5.50M", costUsd: 3.54, pct: 13.2, resetsIn: "4h 0m"),
                weekly: QuotaWindow(reqs: 410, tokens: 17500000, tokensFmt: "17.50M", costUsd: 9.53, pct: 8.7, resetsIn: "6d 2h")
            ),
            performance: PerformanceStats(outputSpeedTokS: 52.4, avgSpeedTokS: 148.2, stepCostUsd: 0.018, todayCostUsd: 1.42, stepsCount: 179),
            sparkline: [
                SparklineDay(date: "2026-12-02", dateShort: "02/12", label: "Qui", reqs: 80, tokensFmt: "640K", tokensInFmt: "520K", tokensOutFmt: "120K", costUsd: 0.42, pct: 16.0, isToday: false),
                SparklineDay(date: "2026-12-03", dateShort: "03/12", label: "Sex", reqs: 45, tokensFmt: "320K", tokensInFmt: "260K", tokensOutFmt: "60K", costUsd: 0.21, pct: 9.0, isToday: false),
                SparklineDay(date: "2026-12-04", dateShort: "04/12", label: "Sáb", reqs: 110, tokensFmt: "890K", tokensInFmt: "740K", tokensOutFmt: "150K", costUsd: 0.65, pct: 22.0, isToday: false),
                SparklineDay(date: "2026-12-05", dateShort: "05/12", label: "Dom", reqs: 165, tokensFmt: "1.4M", tokensInFmt: "1.2M", tokensOutFmt: "200K", costUsd: 1.05, pct: 33.0, isToday: false),
                SparklineDay(date: "2026-12-06", dateShort: "06/12", label: "Seg", reqs: 92, tokensFmt: "780K", tokensInFmt: "650K", tokensOutFmt: "130K", costUsd: 0.54, pct: 18.4, isToday: false),
                SparklineDay(date: "2026-12-07", dateShort: "07/12", label: "Ter", reqs: 30, tokensFmt: "210K", tokensInFmt: "170K", tokensOutFmt: "40K", costUsd: 0.14, pct: 6.0, isToday: false),
                SparklineDay(date: "2026-12-08", dateShort: "08/12", label: "Hoje", reqs: 142, tokensFmt: "1.24M", tokensInFmt: "1.10M", tokensOutFmt: "140K", costUsd: 1.42, pct: 28.4, isToday: true),
            ],
            selectedDay: nil
        ),
        isConnected: true
    )

    static let disconnected = BurnEntry(
        date: Date(),
        stats: StatsResponse(
            status: "offline",
            updatedAt: "--:--",
            today: TodayStats(reqs: 0, totalTokensFmt: "0", tokensInFmt: "0", tokensOutFmt: "0", limit: 500, pct: 0),
            week: WeekStats(reqs: 0, totalTokensFmt: "0"),
            pace: PaceStats(reqsHour: 0, tokensHourFmt: "0", label: "Offline", paceClass: "idle"),
            session: SessionStats(activeConvShort: "idle", model: "Abra o Gemini Burn", toolsCount: 0, lastActive: "offline"),
            contextWindow: nil,
            quotas: nil,
            performance: nil,
            sparkline: [],
            selectedDay: nil
        ),
        isConnected: false
    )
}

struct StatsTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> BurnEntry {
        .placeholder
    }

    func getSnapshot(in context: Context, completion: @escaping (BurnEntry) -> Void) {
        if context.isPreview {
            completion(.placeholder)
            return
        }
        fetchStats { entry in
            completion(entry)
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<BurnEntry>) -> Void) {
        fetchStats { entry in
            let nextUpdate = Calendar.current.date(byAdding: .minute, value: 5, to: Date()) ?? Date().addingTimeInterval(300)
            let timeline = Timeline(entries: [entry], policy: .after(nextUpdate))
            completion(timeline)
        }
    }

    private func fetchStats(completion: @escaping (BurnEntry) -> Void) {
        fetchFromPorts(Array(5678...5683), index: 0, completion: completion)
    }

    private func fetchFromPorts(_ ports: [Int], index: Int, completion: @escaping (BurnEntry) -> Void) {
        guard index < ports.count else {
            completion(.disconnected)
            return
        }
        fetchFromPort(ports[index]) { entry in
            if let entry = entry {
                completion(entry)
            } else {
                self.fetchFromPorts(ports, index: index + 1, completion: completion)
            }
        }
    }

    private func fetchFromPort(_ port: Int, completion: @escaping (BurnEntry?) -> Void) {
        guard let url = URL(string: "http://127.0.0.1:\(port)/api/stats") else {
            completion(nil)
            return
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = 2.0
        request.cachePolicy = .reloadIgnoringLocalCacheData

        URLSession.shared.dataTask(with: request) { data, response, _ in
            guard let http = response as? HTTPURLResponse,
                  http.statusCode == 200,
                  let data = data,
                  let decoded = try? JSONDecoder().decode(StatsResponse.self, from: data) else {
                completion(nil)
                return
            }
            completion(BurnEntry(date: Date(), stats: decoded, isConnected: true))
        }.resume()
    }
}
