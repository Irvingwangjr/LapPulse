import Foundation
import QuartzCore
import SwiftUI
import UIKit

/// Zero-SDK, privacy-first anonymous product analytics & screen dwell tracker backed by PostHog HTTP Capture API.
/// - Enforces Apple HealthKit Guideline 5.1.3: zero health values, zero PII, zero IDFA, personless PostHog events.
/// - Automatically suppressed during XCTest and QA simulator runs.
enum LapTelemetry {
    private static let installIDKey = "lappulse.telemetry.anonymousInstallID"

    /// Blocked keys to guarantee raw HealthKit workout metrics or PII can never be accidentally transmitted.
    static let forbiddenPropertyKeys: Set<String> = [
        "heart_rate", "heartrate", "avg_hr", "max_hr",
        "swolf", "average_swolf", "best_swolf",
        "pace", "active_pace", "distance", "distance_meters",
        "calories", "active_calories", "kcal",
        "strokes", "stroke_count", "dps", "css",
        "workout_id", "workout_uuid", "email", "name", "phone",
        "nickname", "feedback_message"
    ]

    static var isSuppressedForTesting: Bool {
        let env = ProcessInfo.processInfo.environment
        if env["XCTestConfigurationFilePath"] != nil { return true }
        let args = ProcessInfo.processInfo.arguments
        return args.contains("-qaResetState") || args.contains("-qaScreen")
    }

    static var releaseChannel: String {
        #if DEBUG
        return "debug"
        #else
        if Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt" {
            return "testflight"
        }
        return "app_store"
        #endif
    }

    /// True in TestFlight and local Debug builds; false in App Store production releases.
    static var isBetaBuild: Bool {
        releaseChannel != "app_store"
    }

    static var anonymousInstallID: String {
        let defaults = UserDefaults.standard
        if let existing = defaults.string(forKey: installIDKey), !existing.isEmpty {
            return existing
        }
        let generated = "anon-\(UUID().uuidString.lowercased())"
        defaults.set(generated, forKey: installIDKey)
        return generated
    }

    static func sanitizeProperties(_ raw: [String: Any]) -> [String: Any] {
        var clean: [String: Any] = [:]
        for (key, value) in raw {
            if forbiddenPropertyKeys.contains(key.lowercased()) { continue }
            if let str = value as? String {
                clean[key] = LapObservability.scrubSensitive(str)
            } else if let d = value as? Double {
                if d.isFinite { clean[key] = d }
            } else if let f = value as? Float {
                if f.isFinite { clean[key] = f }
            } else if value is Int || value is Bool {
                clean[key] = value
            }
        }
        return clean
    }

    /// Pure payload builder (unit-tested for zero PII, zero HealthKit leakage & personless PostHog mode).
    static func buildPayload(
        event: String,
        properties: [String: Any] = [:],
        distinctID: String = anonymousInstallID,
        apiKey: String = AppConfig.Telemetry.postHogAPIKey
    ) -> [String: Any] {
        var props = sanitizeProperties(properties)
        props["$process_person_profile"] = false
        props["$lib"] = "lappulse-swift-http"
        props["app"] = AppConfig.Telemetry.appSlug
        props["channel"] = releaseChannel
        props["app_version"] = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        props["build_number"] = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        props["locale"] = Locale.current.identifier
        props["os_version"] = ProcessInfo.processInfo.operatingSystemVersionString
        return [
            "api_key": apiKey,
            "event": event,
            "distinct_id": distinctID,
            "properties": props
        ]
    }

    static func track(_ event: String, properties: [String: Any] = [:]) {
        guard !isSuppressedForTesting else { return }
        let key = AppConfig.Telemetry.postHogAPIKey
        guard !key.isEmpty, let url = URL(string: "\(AppConfig.Telemetry.postHogHost)/i/v0/e/") else {
            return
        }

        let payload = buildPayload(event: event, properties: properties, apiKey: key)
        guard JSONSerialization.isValidJSONObject(payload),
              let body = try? JSONSerialization.data(withJSONObject: payload) else { return }

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.httpBody = body
        req.timeoutInterval = 8
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")

        Task { @MainActor in
            var bgTaskID: UIBackgroundTaskIdentifier = .invalid
            bgTaskID = UIApplication.shared.beginBackgroundTask(withName: "LapTelemetry.track") {
                if bgTaskID != .invalid {
                    UIApplication.shared.endBackgroundTask(bgTaskID)
                    bgTaskID = .invalid
                }
            }
            let task = URLSession.shared.dataTask(with: req) { _, _, _ in
                Task { @MainActor in
                    if bgTaskID != .invalid {
                        UIApplication.shared.endBackgroundTask(bgTaskID)
                        bgTaskID = .invalid
                    }
                }
            }
            task.resume()
        }
    }

    /// Buckets workout counts into coarse ranges so sync telemetry stays privacy-safe while revealing empty vs active users.
    static func countBucket(_ count: Int) -> String {
        switch count {
        case ...0: return "0"
        case 1...5: return "1-5"
        case 6...20: return "6-20"
        case 21...50: return "21-50"
        default: return "51+"
        }
    }
}

/// Monotonic screen dwell & foreground session duration tracker.
/// Automatically flushes active screen timers when the app enters background so lock-screen time is never counted.
@MainActor
final class LapDwellTracker {
    static let shared = LapDwellTracker()

    private struct ActiveScreen {
        let name: String
        var startedAt: CFTimeInterval
        var properties: [String: Any]
    }

    private var activeScreens: [String: ActiveScreen] = [:]
    private var currentRootTabScreen: String?
    private var sessionStartedAt: CFTimeInterval?
    private let minimumDwellSeconds: Double = 0.3
    private let maximumDwellSeconds: Double = 14_400.0

    func onAppForegrounded(now: CFTimeInterval = CACurrentMediaTime()) {
        guard sessionStartedAt == nil else {
            // Returning from transient .inactive (StoreKit sheet, HealthKit prompt, Control Center) — preserve ongoing screen dwell!
            return
        }
        sessionStartedAt = now
        LapTelemetry.track("app_foregrounded")
        LapObservability.log("lifecycle", level: .info, "App entered foreground")
        // Reset start time on any still-mounted screens so prior background/lock time is excluded
        for key in activeScreens.keys {
            activeScreens[key]?.startedAt = now
        }
    }

    func onAppBackgrounded(now: CFTimeInterval = CACurrentMediaTime()) {
        // Flush every currently visible screen before closing session
        for key in Array(activeScreens.keys) {
            if let entry = activeScreens[key] {
                emitDwellIfMeaningful(entry: entry, now: now, reason: "background")
                activeScreens[key]?.startedAt = now
            }
        }
        if let start = sessionStartedAt {
            let duration = clampDwell(now - start)
            sessionStartedAt = nil
            if duration >= minimumDwellSeconds {
                LapTelemetry.track("app_backgrounded", properties: [
                    "session_duration_sec": duration
                ])
                LapObservability.log("lifecycle", level: .info, "App entered background", attributes: [
                    "session_duration_sec": String(format: "%.1f", duration)
                ])
            }
        }
    }

    func switchRootTab(to screenName: String, now: CFTimeInterval = CACurrentMediaTime()) {
        if let previous = currentRootTabScreen, previous != screenName {
            leaveScreen(previous, reason: "tab_switch", now: now)
            LapTelemetry.track("tab_switched", properties: [
                "from_tab": previous,
                "to_tab": screenName
            ])
        }
        currentRootTabScreen = screenName
        if activeScreens[screenName] == nil {
            enterScreen(screenName, now: now)
        }
    }

    func enterScreen(_ screenName: String, properties: [String: Any] = [:], now: CFTimeInterval = CACurrentMediaTime()) {
        guard activeScreens[screenName] == nil else { return }
        activeScreens[screenName] = ActiveScreen(name: screenName, startedAt: now, properties: properties)
        var eventProps = properties
        eventProps["screen"] = screenName
        LapTelemetry.track("screen_viewed", properties: eventProps)
        LapObservability.log("nav", level: .info, "Entered screen: \(screenName)", attributes: ["screen": screenName])
    }

    @discardableResult
    func leaveScreen(_ screenName: String, reason: String = "disappear", now: CFTimeInterval = CACurrentMediaTime()) -> Double? {
        guard let entry = activeScreens.removeValue(forKey: screenName) else { return nil }
        return emitDwellIfMeaningful(entry: entry, now: now, reason: reason)
    }

    @discardableResult
    private func emitDwellIfMeaningful(entry: ActiveScreen, now: CFTimeInterval, reason: String) -> Double? {
        let duration = clampDwell(now - entry.startedAt)
        guard duration >= minimumDwellSeconds else { return nil }
        var props = entry.properties
        props["screen"] = entry.name
        props["duration_sec"] = duration
        props["exit_reason"] = reason
        LapTelemetry.track("screen_dwell", properties: props)
        LapObservability.log("dwell", level: .info, "Screen dwell: \(entry.name) (\(String(format: "%.1f", duration))s)", attributes: [
            "screen": entry.name,
            "duration_sec": String(format: "%.1f", duration),
            "exit_reason": reason
        ])
        return duration
    }

    func clampDwell(_ raw: Double) -> Double {
        let bounded = max(0, min(maximumDwellSeconds, raw))
        return (bounded * 10).rounded() / 10
    }

    /// Test helper to reset singleton dwell state cleanly between test cases.
    func resetForTesting() {
        activeScreens.removeAll()
        currentRootTabScreen = nil
        sessionStartedAt = nil
    }
}

private struct LapScreenDwellModifier: ViewModifier {
    let screenName: String
    let properties: [String: Any]

    func body(content: Content) -> some View {
        content
            .onAppear {
                LapDwellTracker.shared.enterScreen(screenName, properties: properties)
            }
            .onDisappear {
                LapDwellTracker.shared.leaveScreen(screenName, reason: "disappear")
            }
    }
}

extension View {
    func trackLapScreenDwell(_ screenName: String, properties: [String: Any] = [:]) -> some View {
        modifier(LapScreenDwellModifier(screenName: screenName, properties: properties))
    }
}
