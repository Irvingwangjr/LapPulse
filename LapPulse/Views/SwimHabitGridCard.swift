import SwiftUI

// MARK: - Day Summary & Cached HabitKit Grid Snapshot

struct SwimDaySummary: Identifiable, Hashable {
    let date: Date
    let totalDistanceMeters: Double
    let sessionCount: Int
    let bestPaceSeconds: Double?
    let avgSwolf: Double?
    let hasPR: Bool

    var id: Date { date }

    var intensityLevel: Int {
        switch totalDistanceMeters {
        case ..<1: return 0
        case ..<800: return 1
        case ..<1500: return 2
        case ..<2500: return 3
        default: return 4
        }
    }
}

struct SwimHabitGridSnapshot {
    let weeks: [[Date]]
    let summaryByDay: [Date: SwimDaySummary]
    let totalSwimDaysThisYear: Int
    let longestWeekStreak: Int
    let thisWeekSwimDays: Int
    let swumToday: Bool

    static let empty = SwimHabitGridSnapshot(
        weeks: [],
        summaryByDay: [:],
        totalSwimDaysThisYear: 0,
        longestWeekStreak: 0,
        thisWeekSwimDays: 0,
        swumToday: false
    )
}

enum SwimHabitGridBuilder {
    static func buildGrid(
        sessions: [SwimSession],
        metricsByID: [String: SwimSessionMetrics],
        records: SwimPersonalRecords,
        unit: SwimUnitSystem,
        weekCount: Int
    ) -> SwimHabitGridSnapshot {
        var cal = Calendar.current
        cal.firstWeekday = 2
        let today = cal.startOfDay(for: Date())

        var grouped: [Date: [SwimSession]] = [:]
        for s in sessions {
            let day = cal.startOfDay(for: s.startDate)
            grouped[day, default: []].append(s)
        }

        var summaryByDay: [Date: SwimDaySummary] = [:]
        let currentYear = cal.component(.year, from: today)
        var yearSwimDays = 0

        for (day, list) in grouped {
            var totalDist = 0.0
            var bestPace: Double?
            var swolfVals: [Double] = []
            var hasPR = false
            for s in list {
                let m = metricsByID[s.id] ?? SwimAnalyticsEngine.analyze(session: s)
                totalDist += m.totalDistanceMeters
                if let p = m.activePacePer100(unit: unit) {
                    bestPace = bestPace.map { min($0, p) } ?? p
                }
                if let sw = m.averageSwolf {
                    swolfVals.append(sw)
                }
                if records.prSessionIDs.contains(s.id) {
                    hasPR = true
                }
            }
            let avgSwolf = swolfVals.isEmpty ? nil : swolfVals.reduce(0, +) / Double(swolfVals.count)
            summaryByDay[day] = SwimDaySummary(
                date: day,
                totalDistanceMeters: totalDist,
                sessionCount: list.count,
                bestPaceSeconds: bestPace,
                avgSwolf: avgSwolf,
                hasPR: hasPR
            )
            if cal.component(.year, from: day) == currentYear && totalDist > 0 {
                yearSwimDays += 1
            }
        }

        let weekStarts = Set(sessions.compactMap { cal.dateInterval(of: .weekOfYear, for: $0.startDate)?.start })
        let sortedWeeks = weekStarts.sorted()
        var bestStreak = sortedWeeks.isEmpty ? 0 : 1
        var running = 1
        if sortedWeeks.count >= 2 {
            for idx in 1..<sortedWeeks.count {
                let daysBetween = cal.dateComponents([.day], from: sortedWeeks[idx - 1], to: sortedWeeks[idx]).day ?? 0
                if daysBetween <= 8 {
                    running += 1
                    bestStreak = max(bestStreak, running)
                } else {
                    running = 1
                }
            }
        }

        let currentWeekStart = cal.dateInterval(of: .weekOfYear, for: today)?.start ?? today
        var weeks: [[Date]] = []
        weeks.reserveCapacity(weekCount)
        for offset in stride(from: weekCount - 1, through: 0, by: -1) {
            guard let wkStart = cal.date(byAdding: .weekOfYear, value: -offset, to: currentWeekStart) else { continue }
            var days: [Date] = []
            days.reserveCapacity(7)
            for d in 0..<7 {
                if let day = cal.date(byAdding: .day, value: d, to: wkStart) {
                    days.append(cal.startOfDay(for: day))
                }
            }
            weeks.append(days)
        }

        let wkInterval = cal.dateInterval(of: .weekOfYear, for: today)
        let thisWeekCount = wkInterval.map { iv in summaryByDay.keys.filter { iv.contains($0) }.count } ?? 0
        let swumToday = (summaryByDay[today]?.totalDistanceMeters ?? 0) > 0

        return SwimHabitGridSnapshot(
            weeks: weeks,
            summaryByDay: summaryByDay,
            totalSwimDaysThisYear: yearSwimDays,
            longestWeekStreak: max(bestStreak, records.currentWeekStreak),
            thisWeekSwimDays: thisWeekCount,
            swumToday: swumToday
        )
    }

    static func tileColor(level: Int, isFuture: Bool) -> Color {
        if isFuture { return Color.white.opacity(0.02) }
        switch level {
        case 0: return Color(poolHex: "#151B24")
        case 1: return Color(poolHex: "#0A4A7A")
        case 2: return Color(poolHex: "#0A84FF")
        case 3: return Color(poolHex: "#5AC8FA")
        default: return Color(poolHex: "#A5E8FF")
        }
    }
}

// MARK: - Single-Pass Metal Canvas HabitKit Grid (119 Tiles in 1 Draw Call — Locked 120FPS!)

struct SwimHabitGridCard: View {
    let sessions: [SwimSession]
    let metricsByID: [String: SwimSessionMetrics]
    let gridSnapshot: SwimHabitGridSnapshot
    let records: SwimPersonalRecords
    let unit: SwimUnitSystem
    let weeklyGoalSessions: Int
    let onQuickLogToday: () -> Void
    let onSeeAllSwims: () -> Void

    @State private var selectedDay: Date?
    @State private var showingFullYearSheet = false
    @State private var showingGridShareSheet = false

    private var today: Date {
        Calendar.current.startOfDay(for: Date())
    }

    var body: some View {
        let data = gridSnapshot
        let swumToday = data.swumToday

        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(PoolPalette.poolBlue.opacity(0.18))
                        .frame(width: 42, height: 42)
                    Image(systemName: "figure.pool.swim")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(PoolPalette.aquaGlow)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(NSLocalizedString("habit.grid_title", comment: ""))
                        .font(.headline.bold())
                        .foregroundStyle(.white)
                    Text(String(
                        format: NSLocalizedString("habit.grid_subtitle", comment: ""),
                        data.thisWeekSwimDays,
                        max(1, weeklyGoalSessions),
                        records.currentWeekStreak
                    ))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.56))
                    .lineLimit(1)
                }

                Spacer(minLength: 4)

                Button {
                    PoolHaptics.impact(.light)
                    showingGridShareSheet = true
                } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.75))
                        .frame(width: 36, height: 36)
                        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                }
                .buttonStyle(BouncyButtonStyle(scale: 0.90))
                .accessibilityLabel(NSLocalizedString("habit.share_wall", comment: ""))

                Button {
                    if swumToday {
                        PoolHaptics.notify(.success)
                        withAnimation(PoolMotion.snappy) { selectedDay = today }
                    } else {
                        PoolHaptics.impact(.medium)
                        onQuickLogToday()
                    }
                } label: {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(
                                swumToday
                                    ? AnyShapeStyle(LinearGradient(colors: [PoolPalette.poolBlue, PoolPalette.aquaGlow], startPoint: .topLeading, endPoint: .bottomTrailing))
                                    : AnyShapeStyle(Color.white.opacity(0.08))
                            )
                            .frame(width: 40, height: 40)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(swumToday ? Color.white.opacity(0.28) : PoolPalette.aquaGlow.opacity(0.45), lineWidth: 1)
                            )

                        Image(systemName: swumToday ? "checkmark" : "plus")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(swumToday ? Color(poolHex: "#000000") : PoolPalette.aquaGlow)
                    }
                }
                .buttonStyle(BouncyButtonStyle(scale: 0.88))
            }

            if let picked = selectedDay {
                selectedDayPill(for: picked, summary: data.summaryByDay[picked])
                    .transition(.opacity)
            }

            // Single-Pass SwiftUI Canvas for 17x7 (119) Tiles + Exact Coordinate Tap Hit-Testing
            GeometryReader { geo in
                let cols = max(1, data.weeks.count)
                let rows = 7
                let gap: CGFloat = 4
                let cellSize = max(4, (geo.size.width - gap * CGFloat(cols - 1)) / CGFloat(cols))

                Canvas { ctx, _ in
                    for (c, week) in data.weeks.enumerated() {
                        for (r, day) in week.enumerated() {
                            let x = CGFloat(c) * (cellSize + gap)
                            let y = CGFloat(r) * (cellSize + gap)
                            let rect = CGRect(x: x, y: y, width: cellSize, height: cellSize)
                            let path = Path(roundedRect: rect, cornerRadius: 3.5)

                            let summary = data.summaryByDay[day]
                            let level = summary?.intensityLevel ?? 0
                            let isFuture = day > today
                            let isToday = day == today
                            let isSelected = selectedDay == day
                            let hasPR = summary?.hasPR ?? false

                            ctx.fill(path, with: .color(SwimHabitGridBuilder.tileColor(level: level, isFuture: isFuture)))

                            if isSelected {
                                ctx.stroke(path, with: .color(.white), lineWidth: 1.6)
                            } else if hasPR {
                                ctx.stroke(path, with: .color(PoolPalette.goldPR), lineWidth: 1.2)
                            } else if isToday {
                                ctx.stroke(path, with: .color(.white.opacity(0.70)), lineWidth: 1.1)
                            }
                        }
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture { loc in
                    let step = cellSize + gap
                    let c = Int(loc.x / step)
                    let r = Int(loc.y / step)
                    guard c >= 0, c < data.weeks.count, r >= 0, r < data.weeks[c].count else { return }
                    let day = data.weeks[c][r]
                    guard day <= today else { return }
                    if (data.summaryByDay[day]?.intensityLevel ?? 0) > 0 {
                        PoolHaptics.impact(.light, intensity: 0.8)
                    } else {
                        PoolHaptics.selection()
                    }
                    withAnimation(PoolMotion.snappy) {
                        selectedDay = (selectedDay == day) ? nil : day
                    }
                }
            }
            .aspectRatio(CGFloat(max(1, data.weeks.count)) / 7.0, contentMode: .fit)

            // Footer: Year Stats + Classic HabitKit Legend
            HStack(spacing: 8) {
                Button {
                    PoolHaptics.impact(.light)
                    showingFullYearSheet = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "calendar")
                            .font(.caption2.bold())
                        Text(String(
                            format: NSLocalizedString("habit.days_this_year", comment: ""),
                            data.totalSwimDaysThisYear
                        ))
                        .font(.caption2.bold())
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9, weight: .bold))
                    }
                    .foregroundStyle(PoolPalette.aquaGlow)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(PoolPalette.aquaGlow.opacity(0.14), in: Capsule())
                }
                .buttonStyle(BouncyButtonStyle(scale: 0.94))

                Spacer()

                HStack(spacing: 3) {
                    Text(NSLocalizedString("habit.legend_less", comment: ""))
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.45))
                    ForEach(0..<5, id: \.self) { lvl in
                        RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                            .fill(SwimHabitGridBuilder.tileColor(level: lvl, isFuture: false))
                            .frame(width: 10, height: 10)
                    }
                    Text(NSLocalizedString("habit.legend_more", comment: ""))
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.45))
                }
            }
        }
        .poolCard()
        .sheet(isPresented: $showingFullYearSheet) {
            FullYearHabitGridSheet(sessions: sessions, metricsByID: metricsByID, records: records, unit: unit)
        }
        .sheet(isPresented: $showingGridShareSheet) {
            SwimHabitWallShareSheet(sessions: sessions, metricsByID: metricsByID, records: records, unit: unit)
        }
    }

    private func selectedDayPill(for date: Date, summary: SwimDaySummary?) -> some View {
        HStack(spacing: 8) {
            Circle()
                .fill(summary != nil ? PoolPalette.aquaGlow : Color.white.opacity(0.3))
                .frame(width: 7, height: 7)
            Text(date.formatted(date: .abbreviated, time: .omitted))
                .font(.caption.bold())
                .foregroundStyle(.white)

            if let s = summary {
                Text("·").foregroundStyle(.white.opacity(0.4))
                Text(unit.formatDistance(s.totalDistanceMeters))
                    .font(.caption.bold().monospacedDigit())
                    .foregroundStyle(PoolPalette.aquaGlow)
                if let pace = s.bestPaceSeconds {
                    Text("· \(SwimFormatters.formatPace(pace))\(unit.paceUnitLabel)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.white.opacity(0.75))
                }
                if let sw = s.avgSwolf {
                    Text("· SWOLF \(Int(sw.rounded()))")
                        .font(.caption2.bold().monospacedDigit())
                        .foregroundStyle(PoolPalette.mintLane)
                }
            } else {
                Text("· \(NSLocalizedString("habit.rest_day", comment: ""))")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.55))
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

// MARK: - Full-Year 52-Week Scrollable Canvas Sheet

private struct FullYearHabitGridSheet: View {
    @Environment(\.dismiss) private var dismiss

    let sessions: [SwimSession]
    let metricsByID: [String: SwimSessionMetrics]
    let records: SwimPersonalRecords
    let unit: SwimUnitSystem

    @State private var yearData: SwimHabitGridSnapshot = .empty
    @State private var selectedDay: Date?

    private var today: Date {
        Calendar.current.startOfDay(for: Date())
    }

    var body: some View {
        let data = yearData
        let cell: CGFloat = 14
        let gap: CGFloat = 4
        let totalW = CGFloat(max(1, data.weeks.count)) * (cell + gap)
        let totalH = 7.0 * (cell + gap)

        NavigationStack {
            ZStack {
                PoolBackdrop(accent: PoolPalette.poolBlue, secondaryAccent: PoolPalette.aquaGlow)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        HStack(spacing: 10) {
                            statBox(
                                label: NSLocalizedString("habit.stat_swim_days", comment: ""),
                                value: "\(data.totalSwimDaysThisYear)",
                                color: PoolPalette.aquaGlow
                            )
                            statBox(
                                label: NSLocalizedString("habit.stat_best_streak", comment: ""),
                                value: String(format: NSLocalizedString("hub.week_streak", comment: ""), data.longestWeekStreak),
                                color: PoolPalette.goldPR
                            )
                            statBox(
                                label: NSLocalizedString("habit.stat_year_volume", comment: ""),
                                value: unit.formatDistance(records.yearlyDistanceMeters),
                                color: PoolPalette.mintLane
                            )
                        }

                        VStack(alignment: .leading, spacing: 12) {
                            Text(NSLocalizedString("habit.full_year_title", comment: ""))
                                .font(.headline.bold())
                                .foregroundStyle(.white)

                            ScrollView(.horizontal, showsIndicators: false) {
                                Canvas { ctx, _ in
                                    for (c, week) in data.weeks.enumerated() {
                                        for (r, day) in week.enumerated() {
                                            let rect = CGRect(
                                                x: CGFloat(c) * (cell + gap),
                                                y: CGFloat(r) * (cell + gap),
                                                width: cell,
                                                height: cell
                                            )
                                            let path = Path(roundedRect: rect, cornerRadius: 3.5)
                                            let summary = data.summaryByDay[day]
                                            let level = summary?.intensityLevel ?? 0
                                            ctx.fill(path, with: .color(SwimHabitGridBuilder.tileColor(level: level, isFuture: day > today)))
                                            if selectedDay == day {
                                                ctx.stroke(path, with: .color(.white), lineWidth: 1.5)
                                            }
                                        }
                                    }
                                }
                                .frame(width: totalW, height: totalH)
                                .contentShape(Rectangle())
                                .onTapGesture { loc in
                                    let c = Int(loc.x / (cell + gap))
                                    let r = Int(loc.y / (cell + gap))
                                    guard c >= 0, c < data.weeks.count, r >= 0, r < data.weeks[c].count else { return }
                                    let day = data.weeks[c][r]
                                    guard day <= today else { return }
                                    PoolHaptics.selection()
                                    withAnimation(PoolMotion.snappy) { selectedDay = day }
                                }
                            }
                            .defaultScrollAnchor(.trailing)

                            if let day = selectedDay {
                                let s = data.summaryByDay[day]
                                HStack {
                                    Text(day.formatted(date: .abbreviated, time: .omitted))
                                        .font(.caption.bold())
                                        .foregroundStyle(.white)
                                    Text("·").foregroundStyle(.white.opacity(0.4))
                                    Text(s != nil ? unit.formatDistance(s!.totalDistanceMeters) : NSLocalizedString("habit.rest_day", comment: ""))
                                        .font(.caption.bold().monospacedDigit())
                                        .foregroundStyle(s != nil ? PoolPalette.aquaGlow : .white.opacity(0.55))
                                    Spacer()
                                }
                                .padding(10)
                                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                        }
                        .poolCard()
                    }
                    .padding(18)
                }
            }
            .navigationTitle(NSLocalizedString("habit.grid_title", comment: ""))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(NSLocalizedString("action.done", comment: "")) {
                        PoolHaptics.impact(.light)
                        dismiss()
                    }
                }
            }
            .onAppear {
                yearData = SwimHabitGridBuilder.buildGrid(
                    sessions: sessions,
                    metricsByID: metricsByID,
                    records: records,
                    unit: unit,
                    weekCount: 52
                )
            }
        }
        .preferredColorScheme(.dark)
    }

    private func statBox(label: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.55))
                .lineLimit(1)
            Text(value)
                .font(.headline.bold().monospacedDigit())
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .poolCard(cornerRadius: 16, padding: 12)
    }
}

// MARK: - HabitKit-Style 4:5 Shareable Annual Swim Check-In Wall Card

private struct SwimHabitWallShareSheet: View {
    @Environment(\.dismiss) private var dismiss

    let sessions: [SwimSession]
    let metricsByID: [String: SwimSessionMetrics]
    let records: SwimPersonalRecords
    let unit: SwimUnitSystem

    @State private var renderedImage: UIImage?
    @State private var shareData: SwimHabitGridSnapshot = .empty

    private var wallCardCanvas: some View {
        let data = shareData
        let today = Calendar.current.startOfDay(for: Date())

        return ZStack {
            LinearGradient(
                colors: [Color(poolHex: "#000000"), Color(poolHex: "#08121E"), Color(poolHex: "#03060B")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [PoolPalette.aquaGlow.opacity(0.18), Color.clear],
                center: UnitPoint(x: 0.85, y: 0.08),
                startRadius: 10,
                endRadius: 240
            )

            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    HStack(spacing: 8) {
                        Image(systemName: "figure.pool.swim")
                            .font(.headline.bold())
                            .foregroundStyle(PoolPalette.aquaGlow)
                        Text("LAPPULSE")
                            .font(.caption.weight(.heavy))
                            .tracking(2.2)
                            .foregroundStyle(.white)
                    }
                    Spacer()
                    Text("\(Calendar.current.component(.year, from: Date()))")
                        .font(.caption.bold().monospacedDigit())
                        .foregroundStyle(PoolPalette.aquaGlow)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(PoolPalette.aquaGlow.opacity(0.16), in: Capsule())
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(unit.formatDistance(records.yearlyDistanceMeters))
                        .font(.system(size: 42, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                    Text(String(
                        format: NSLocalizedString("habit.share_subtitle", comment: ""),
                        data.totalSwimDaysThisYear,
                        data.longestWeekStreak
                    ))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.72))
                }

                // Glowing 20-week HabitKit Canvas Wall
                Canvas { ctx, size in
                    let cols = max(1, data.weeks.count)
                    let gap: CGFloat = 3.5
                    let cell = max(4, (size.width - gap * CGFloat(cols - 1)) / CGFloat(cols))
                    for (c, week) in data.weeks.enumerated() {
                        for (r, day) in week.enumerated() {
                            let rect = CGRect(x: CGFloat(c) * (cell + gap), y: CGFloat(r) * (cell + gap), width: cell, height: cell)
                            let path = Path(roundedRect: rect, cornerRadius: 3)
                            let s = data.summaryByDay[day]
                            ctx.fill(path, with: .color(SwimHabitGridBuilder.tileColor(level: s?.intensityLevel ?? 0, isFuture: day > today)))
                            if s?.hasPR ?? false {
                                ctx.stroke(path, with: .color(PoolPalette.goldPR), lineWidth: 1)
                            }
                        }
                    }
                }
                .frame(height: 108)
                .padding(14)
                .background(Color.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.12), lineWidth: 0.7)
                )

                HStack(spacing: 10) {
                    sharePill(
                        label: NSLocalizedString("pr.best_swolf", comment: ""),
                        value: records.bestSwolfOverall.map { "\($0) ↓" } ?? "—",
                        color: PoolPalette.mintLane
                    )
                    sharePill(
                        label: NSLocalizedString("pr.fastest_100", comment: ""),
                        value: "\(SwimFormatters.formatPace(records.fastest100PaceSeconds))\(unit.paceUnitLabel)",
                        color: PoolPalette.aquaGlow
                    )
                    sharePill(
                        label: NSLocalizedString("pr.landmark_title", comment: ""),
                        value: String(format: "%.1f%%", records.englishChannelPercent),
                        color: PoolPalette.goldPR
                    )
                }

                Spacer(minLength: 4)

                Text(NSLocalizedString("share.watermark", comment: ""))
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.45))
            }
            .padding(24)
        }
        .frame(width: 360, height: 450)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(Color.white.opacity(0.16), lineWidth: 0.8)
        )
    }

    var body: some View {
        NavigationStack {
            ZStack {
                PoolBackdrop()
                VStack(spacing: 20) {
                    wallCardCanvas

                    if let renderedImage {
                        ShareLink(
                            item: Image(uiImage: renderedImage),
                            preview: SharePreview("LapPulse Swim Grid", image: Image(uiImage: renderedImage))
                        ) {
                            Label(NSLocalizedString("habit.share_wall", comment: ""), systemImage: "square.and.arrow.up")
                                .font(.headline.bold())
                                .foregroundStyle(Color(poolHex: "#000000"))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(Color.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        }
                        .buttonStyle(BouncyButtonStyle(scale: 0.96))
                        .padding(.horizontal, 22)
                    }
                }
                .padding(.vertical, 20)
            }
            .navigationTitle(NSLocalizedString("habit.share_wall", comment: ""))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(NSLocalizedString("action.done", comment: "")) { dismiss() }
                }
            }
            .onAppear {
                shareData = SwimHabitGridBuilder.buildGrid(
                    sessions: sessions,
                    metricsByID: metricsByID,
                    records: records,
                    unit: unit,
                    weekCount: 20
                )
                let renderer = ImageRenderer(content: wallCardCanvas)
                renderer.scale = 3.0
                renderedImage = renderer.uiImage
            }
        }
        .preferredColorScheme(.dark)
    }

    private func sharePill(label: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.white.opacity(0.55))
                .lineLimit(1)
            Text(value)
                .font(.caption.bold().monospacedDigit())
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
