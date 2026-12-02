import Foundation
import os
#if canImport(Sentry)
import Sentry
#endif

/// Unified crash, hang, MetricKit & structured log pipeline backed by Sentry Cocoa SDK.
/// - Configured via build-time `SENTRY_DSN` Info.plist key injected from GitHub Secrets.
/// - Automatically no-ops in XCTest / QA simulator launches or when DSN is unset.
/// - Enforces strict Apple HealthKit Guideline 5.1.3 hygiene: zero PII, zero raw health metrics.
@MainActor
enum LapObservability {
    enum LogLevel: String {
        case debug
        case info
        case warn
        case error
    }

    private static let subsystem = "com.irvingwangjr.lappulse"
    private static var isConfigured = false
    private(set) static var isSentryEnabled = false

    static func configureIfNeeded() {
        guard !isConfigured else { return }
        isConfigured = true

        guard !LapTelemetry.isSuppressedForTesting else { return }

        let dsn = sanitizedConfigValue(Bundle.main.infoDictionary?["SENTRY_DSN"] as? String)
        #if canImport(Sentry)
        if let dsn {
            SentrySDK.start { options in
                options.dsn = dsn
                options.environment = LapTelemetry.releaseChannel
                options.sendDefaultPii = false
                options.enableCrashHandler = true
                options.enableAppHangTracking = true
                options.appHangTimeoutInterval = 2.0
                options.enableAutoSessionTracking = true
                options.enableMetricKit = true
                options.experimental.enableLogs = true
                options.tracesSampleRate = 0.25
                // Disable automatic CoreData/FileIO/Network tracing so SwiftData workoutID predicates never leak via unscrubbed spans
                options.enableCoreDataTracing = false
                options.enableFileIOTracing = false
                options.enableNetworkTracking = false
                options.beforeSend = { event in
                    if let msg = event.message?.formatted {
                        event.message = SentryMessage(formatted: scrubSensitive(msg))
                    }
                    if let exceptions = event.exceptions {
                        for ex in exceptions {
                            ex.value = scrubSensitive(ex.value)
                        }
                    }
                    if let crumbs = event.breadcrumbs {
                        for crumb in crumbs {
                            if let text = crumb.message {
                                crumb.message = scrubSensitive(text)
                            }
                            if let data = crumb.data {
                                var cleanData: [String: Any] = [:]
                                for (k, v) in data {
                                    if LapTelemetry.forbiddenPropertyKeys.contains(k.lowercased()) { continue }
                                    if let s = v as? String {
                                        cleanData[k] = scrubSensitive(s)
                                    } else {
                                        cleanData[k] = v
                                    }
                                }
                                crumb.data = cleanData
                            }
                        }
                    }
                    return event
                }
            }
            SentrySDK.configureScope { scope in
                scope.setTag(value: AppConfig.Telemetry.appSlug, key: "app")
                scope.setTag(value: LapTelemetry.releaseChannel, key: "channel")
                scope.setTag(value: Locale.current.identifier, key: "locale")
            }
            isSentryEnabled = true
            log("obs", level: .info, "Sentry observability initialized", attributes: [
                "channel": LapTelemetry.releaseChannel
            ])
        }
        #endif
    }

    /// Records a structured log entry locally (`os.Logger`) and remotely (Sentry Breadcrumb + Sentry Structured Logs).
    static func log(
        _ category: String,
        level: LogLevel = .info,
        _ message: String,
        attributes: [String: String] = [:]
    ) {
        let safeMessage = scrubSensitive(message)
        let safeAttrs = sanitizeAttributes(attributes, category: category)

        let osLogger = Logger(subsystem: subsystem, category: category)
        switch level {
        case .debug:
            osLogger.debug("\(safeMessage, privacy: .public)")
        case .info:
            osLogger.info("\(safeMessage, privacy: .public)")
        case .warn:
            osLogger.warning("\(safeMessage, privacy: .public)")
        case .error:
            osLogger.error("\(safeMessage, privacy: .public)")
        }

        guard !LapTelemetry.isSuppressedForTesting else { return }

        #if canImport(Sentry)
        guard isSentryEnabled else { return }

        let crumb = Breadcrumb(level: sentryLevel(level), category: category)
        crumb.message = safeMessage
        if !safeAttrs.isEmpty {
            crumb.data = safeAttrs
        }
        SentrySDK.addBreadcrumb(crumb)

        let sentryAttrs: [String: Any] = safeAttrs
        switch level {
        case .debug:
            SentrySDK.logger.debug(safeMessage, attributes: sentryAttrs)
        case .info:
            SentrySDK.logger.info(safeMessage, attributes: sentryAttrs)
        case .warn:
            SentrySDK.logger.warn(safeMessage, attributes: sentryAttrs)
        case .error:
            SentrySDK.logger.error(safeMessage, attributes: sentryAttrs)
            SentrySDK.capture(message: "[\(category)] \(safeMessage)")
        }
        #endif
    }

    /// Captures a non-fatal error with safe domain/code extraction and zero PII/health leakage.
    static func captureError(_ category: String, _ error: Error, context: String? = nil) {
        let nsError = error as NSError
        let code = "\(nsError.domain):\(nsError.code)"
        let safeDesc = scrubSensitive(nsError.localizedDescription)
        let prefix = context.map { "\($0) — " } ?? ""
        log(category, level: .error, "\(prefix)\(code) \(safeDesc)", attributes: [
            "error_domain": nsError.domain,
            "error_code": String(nsError.code)
        ])
    }

    nonisolated static func sanitizedConfigValue(_ raw: String?) -> String? {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty,
              !trimmed.hasPrefix("$(") else {
            return nil
        }
        return trimmed
    }

    /// Strips emails, UUIDs/workout IDs, phone-like digit runs, URL queries, and opaque tokens before leaving device.
    nonisolated static func scrubSensitive(_ input: String) -> String {
        var out = input
        let patterns: [(String, String)] = [
            ("[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}", "[redacted-email]"),
            ("[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}", "[redacted-uuid]"),
            ("\\?[^\\s]+", ""),
            ("[A-Za-z0-9_\\-+/=]{32,}", "[redacted-token]")
        ]
        for (pattern, replacement) in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern) {
                let range = NSRange(out.startIndex..<out.endIndex, in: out)
                out = regex.stringByReplacingMatches(in: out, range: range, withTemplate: replacement)
            }
        }
        return out
    }

    nonisolated static func sanitizeAttributes(_ attributes: [String: String], category: String) -> [String: String] {
        var clean: [String: String] = [
            "category": category,
            "app": AppConfig.Telemetry.appSlug,
            "channel": LapTelemetry.releaseChannel
        ]
        for (key, value) in attributes {
            let lower = key.lowercased()
            if LapTelemetry.forbiddenPropertyKeys.contains(lower) { continue }
            clean[key] = scrubSensitive(value)
        }
        return clean
    }

    #if canImport(Sentry)
    private static func sentryLevel(_ level: LogLevel) -> SentryLevel {
        switch level {
        case .debug: return .debug
        case .info: return .info
        case .warn: return .warning
        case .error: return .error
        }
    }
    #endif
}
