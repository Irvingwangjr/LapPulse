import Foundation

enum SwimCSVExporter {
    static func exportURL(sessions: [SwimSession], unit: SwimUnitSystem) -> URL? {
        var lines: [String] = [
            "Date,Source,PoolLength,Distance(\(unit.shortUnit)),ActiveDuration(s),RestDuration(s),ActivePace(\(unit.paceUnitLabel)),AvgSWOLF,AvgHR,Calories(kcal),PrimaryStroke,Notes"
        ]
        let iso = ISO8601DateFormatter()
        for s in sessions {
            let m = SwimAnalyticsEngine.analyze(session: s, unit: unit)
            let dist = String(format: "%.0f", unit.convertMeters(m.totalDistanceMeters))
            let active = String(format: "%.0f", m.activeDurationSeconds)
            let rest = String(format: "%.0f", m.restDurationSeconds)
            let pace = SwimFormatters.formatPace(m.activePacePer100(unit: unit))
            let swolf = m.averageSwolf.map { String(format: "%.1f", $0) } ?? ""
            let hr = s.averageHeartRate.map { String(format: "%.0f", $0) } ?? ""
            let kcal = s.activeEnergyKcal.flatMap { $0 > 0 ? String(format: "%.0f", $0) : nil } ?? ""
            let pool = s.isOpenWater ? "OpenWater" : unit.formatShortPoolLength(s.poolLengthMeters)
            let notes = s.notes.replacingOccurrences(of: "\"", with: "\"\"")
            lines.append("\"\(iso.string(from: s.startDate))\",\"\(s.sourceName)\",\"\(pool)\",\(dist),\(active),\(rest),\"\(pace)\",\(swolf),\(hr),\(kcal),\"\(m.primaryStroke.localizedTitle)\",\"\(notes)\"")
        }
        let csv = lines.joined(separator: "\n") + "\n"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("LapPulse-Swims.csv")
        do {
            try csv.write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }
}
