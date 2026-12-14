import Foundation

/// Privacy-first analytics facade. Default sink is a no-op.
/// Plug TelemetryDeck (or similar) later via `AppConfig.telemetryAppID` without changing call sites.
enum AnalyticsEvent: Equatable {
    case scanStarted
    case scanSucceeded(itemCount: Int, confidence: Double?, hadMismatch: Bool)
    case scanFailed(message: String)
    case splitCompleted(memberCount: Int, total: Double)
    case requestSent(method: String)
    case gamePlayed(name: String)
    case shareTapped(channel: String)
    case remindAll(count: Int)

    var name: String {
        switch self {
        case .scanStarted: return "scan_started"
        case .scanSucceeded: return "scan_succeeded"
        case .scanFailed: return "scan_failed"
        case .splitCompleted: return "split_completed"
        case .requestSent: return "request_sent"
        case .gamePlayed: return "game_played"
        case .shareTapped: return "share_tapped"
        case .remindAll: return "remind_all"
        }
    }

    var parameters: [String: String] {
        switch self {
        case .scanStarted:
            return [:]
        case .scanSucceeded(let itemCount, let confidence, let hadMismatch):
            var params = [
                "item_count": "\(itemCount)",
                "had_mismatch": hadMismatch ? "1" : "0"
            ]
            if let confidence {
                params["confidence"] = String(format: "%.2f", confidence)
            }
            return params
        case .scanFailed(let message):
            return ["message": String(message.prefix(80))]
        case .splitCompleted(let memberCount, let total):
            return [
                "member_count": "\(memberCount)",
                "total": String(format: "%.2f", total)
            ]
        case .requestSent(let method):
            return ["method": method]
        case .gamePlayed(let name):
            return ["game": name]
        case .shareTapped(let channel):
            return ["channel": channel]
        case .remindAll(let count):
            return ["count": "\(count)"]
        }
    }
}

protocol AnalyticsSink: Sendable {
    func track(_ event: AnalyticsEvent)
}

/// Default: swallow events. Swap in TelemetryDeck when `AppConfig.telemetryAppID` is set.
struct NoOpAnalyticsSink: AnalyticsSink {
    func track(_ event: AnalyticsEvent) {}
}

/// Placeholder for a future TelemetryDeck-backed sink. Logs in DEBUG only; never ships PII.
struct DebugPrintAnalyticsSink: AnalyticsSink {
    func track(_ event: AnalyticsEvent) {
        #if DEBUG
        print("[analytics] \(event.name) \(event.parameters)")
        #endif
    }
}

@MainActor
final class Analytics {
    static let shared = Analytics()

    private var sink: any AnalyticsSink

    init(sink: (any AnalyticsSink)? = nil) {
        if let sink {
            self.sink = sink
        } else if AppConfig.telemetryAppID != nil {
            // Ready for a TelemetryDeck sink once the SDK is added — keep no-op until then.
            self.sink = DebugPrintAnalyticsSink()
        } else {
            self.sink = NoOpAnalyticsSink()
        }
    }

    func setSink(_ sink: any AnalyticsSink) {
        self.sink = sink
    }

    func track(_ event: AnalyticsEvent) {
        sink.track(event)
    }
}
