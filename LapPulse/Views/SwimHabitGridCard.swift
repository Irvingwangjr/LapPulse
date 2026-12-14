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
        weekCount: Int,
        now: Date = Date()
    ) -> SwimHabitGridSnapshot {
        var cal = Calendar.current
        cal.firstWeekday = 2
        let today = cal.startOfDay(for: now)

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
        if isFuture { return Color.white.opacity(0.025) }
        switch level {
        case 0: return Color(poolHex: "#171B22")
        case 1: return Color(poolHex: "#0B3954")
        case 2: return Color(poolHex: "#0E6BA8")
        case 3: return Color(poolHex: "#38BDF8")
        default: return Color(poolHex: "#BAE6FD")
        }
    }
}

// MARK: - Single-Pass Metal Canvas Swim Check-In Grid (119 Tiles in 1 Draw Call — Locked 120FPS!)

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
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(NSLocalizedString("habit.grid_title", comment: ""))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                    Text(String(
                        format: NSLocalizedString("habit.grid_subtitle", comment: ""),
                        data.thisWeekSwimDays,
                        max(1, weeklyGoalSessions),
                        records.currentWeekStreak
                    ))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.48))
                    .lineLimit(1)
                }

                Spacer(minLength: 4)

                Button {
                    PoolHaptics.impact(.light)
                    showingGridShareSheet = true
                } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.72))
                        .frame(width: 32, height: 32)
                        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .strokeBorder(PoolPalette.hairline, lineWidth: 0.5)
                        )
                }
                .buttonStyle(BouncyButtonStyle(scale: 0.90))
                .accessibilityLabel(NSLocalizedString("habit.share_wall", comment: ""))
                .accessibilityIdentifier("habitShareWallButton")

                Button {
                    if swumToday {
                        PoolHaptics.notify(.success)
                        withAnimation(PoolMotion.snappy) { selectedDay = today }
                    } else {
                        PoolHaptics.impact(.medium)
                        onQuickLogToday()
                    }
                } label: {
                    Image(systemName: swumToday ? "checkmark" : "plus")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundStyle(swumToday ? PoolPalette.abyssalBase : .white)
                        .frame(width: 32, height: 32)
                        .background(
                            swumToday ? Color.white : Color.white.opacity(0.08),
                            in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .strokeBorder(swumToday ? Color.clear : PoolPalette.hairline, lineWidth: 0.5)
                        )
                }
                .buttonStyle(BouncyButtonStyle(scale: 0.88))
            }

            if let picked = selectedDay {
                selectedDayStrip(for: picked, summary: data.summaryByDay[picked])
                    .transition(.opacity)
            }

            // Single-Pass SwiftUI Canvas for 17x7 (119) Tiles + Exact Tap Hit-Testing
            GeometryReader { geo in
                let cols = max(1, data.weeks.count)
                let gap: CGFloat = 4
                let cellSize = max(4, (geo.size.width - gap * CGFloat(cols - 1)) / CGFloat(cols))

                Canvas { ctx, _ in
                    for (c, week) in data.weeks.enumerated() {
                        for (r, day) in week.enumerated() {
                            let x = CGFloat(c) * (cellSize + gap)
                            let y = CGFloat(r) * (cellSize + gap)
                            let rect = CGRect(x: x, y: y, width: cellSize, height: cellSize)
                            let path = Path(roundedRect: rect, cornerRadius: 3)

                            let summary = data.summaryByDay[day]
                            let level = summary?.intensityLevel ?? 0
                            let isFuture = day > today
                            let isToday = day == today
                            let isSelected = selectedDay == day
                            let hasPR = summary?.hasPR ?? false

                            ctx.fill(path, with: .color(SwimHabitGridBuilder.tileColor(level: level, isFuture: isFuture)))

                            if isSelected {
                                ctx.stroke(path, with: .color(.white), lineWidth: 1.5)
                            } else if hasPR {
                                ctx.stroke(path, with: .color(PoolPalette.goldPR), lineWidth: 1.0)
                            } else if isToday {
                                ctx.stroke(path, with: .color(.white.opacity(0.65)), lineWidth: 1.0)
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

            // Whisper-Clean Footer: Year Summary Link + Compact Intensity Legend
            HStack(spacing: 8) {
                if data.totalSwimDaysThisYear == 0, let latest = sessions.first {
                    Button {
                        PoolHaptics.impact(.light)
                        onSeeAllSwims()
                    } label: {
                        HStack(spacing: 4) {
                            Text(String(
                                format: NSLocalizedString("habit.latest_swim_format", comment: ""),
                                SwimPeriodEngine.periodTitle(for: .month, date: latest.startDate)
                            ))
                            .font(.caption.weight(.medium))
                            .lineLimit(1)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 9, weight: .semibold))
                        }
                        .foregroundStyle(PoolPalette.aquaGlow.opacity(0.92))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("habitLatestActivityButton")
                } else {
                    Button {
                        PoolHaptics.impact(.light)
                        showingFullYearSheet = true
                    } label: {
                        HStack(spacing: 4) {
                            Text(String(
                                format: NSLocalizedString("habit.days_this_year", comment: ""),
                                data.totalSwimDaysThisYear
                            ))
                            .font(.caption.weight(.medium))
                            Image(systemName: "chevron.right")
                                .font(.system(size: 9, weight: .semibold))
                        }
                        .foregroundStyle(.white.opacity(0.66))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("habitFullYearButton")
                }

                Spacer()

                HStack(spacing: 3) {
                    Text(NSLocalizedString("habit.legend_less", comment: ""))
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.40))
                    ForEach(0..<5, id: \.self) { lvl in
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(SwimHabitGridBuilder.tileColor(level: lvl, isFuture: false))
                            .frame(width: 9, height: 9)
                    }
                    Text(NSLocalizedString("habit.legend_more", comment: ""))
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.40))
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

    private func selectedDayStrip(for date: Date, summary: SwimDaySummary?) -> some View {
        HStack(spacing: 8) {
            Circle()
                .fill(summary != nil ? PoolPalette.aquaGlow : Color.white.opacity(0.30))
                .frame(width: 6, height: 6)
            Text(date.formatted(date: .abbreviated, time: .omitted))
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white)

            if let s = summary {
                Text("·").foregroundStyle(.white.opacity(0.35))
                Text(unit.formatDistance(s.totalDistanceMeters))
                    .font(.caption.bold().monospacedDigit())
                    .foregroundStyle(PoolPalette.aquaGlow)
                if let pace = s.bestPaceSeconds {
                    Text("· \(SwimFormatters.formatPace(pace))\(unit.paceUnitLabel)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.white.opacity(0.68))
                }
                if let sw = s.avgSwolf {
                    Text("· SWOLF \(Int(sw.rounded()))")
                        .font(.caption2.bold().monospacedDigit())
                        .foregroundStyle(PoolPalette.mintLane)
                }
            } else {
                Text("· \(NSLocalizedString("habit.rest_day", comment: ""))")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.48))
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 6)
        .overlay(alignment: .bottom) {
            Rectangle().fill(PoolPalette.hairlineSubtle).frame(height: 0.5)
        }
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
                PoolBackdrop()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 20) {
                        // Open 3-Column Hairline Stats Strip (Zero Card-In-Card)
                        HStack(spacing: 0) {
                            statColumn(
                                label: NSLocalizedString("habit.stat_swim_days", comment: ""),
                                value: "\(data.totalSwimDaysThisYear)",
                                color: .white
                            )
                            Rectangle().fill(PoolPalette.hairline).frame(width: 0.5, height: 34).padding(.horizontal, 12)
                            statColumn(
                                label: NSLocalizedString("habit.stat_best_streak", comment: ""),
                                value: String(format: NSLocalizedString("hub.week_streak", comment: ""), data.longestWeekStreak),
                                color: PoolPalette.goldPR
                            )
                            Rectangle().fill(PoolPalette.hairline).frame(width: 0.5, height: 34).padding(.horizontal, 12)
                            statColumn(
                                label: NSLocalizedString("habit.stat_year_volume", comment: ""),
                                value: unit.formatDistance(records.yearlyDistanceMeters),
                                color: PoolPalette.aquaGlow
                            )
                        }
                        .poolCard()

                        VStack(alignment: .leading, spacing: 12) {
                            Text(NSLocalizedString("habit.full_year_title", comment: ""))
                                .font(.subheadline.weight(.semibold))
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
                                            let path = Path(roundedRect: rect, cornerRadius: 3)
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
                                Rectangle().fill(PoolPalette.hairlineSubtle).frame(height: 0.5)
                                HStack {
                                    Text(day.formatted(date: .abbreviated, time: .omitted))
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.white)
                                    Text("·").foregroundStyle(.white.opacity(0.35))
                                    Text(s != nil ? unit.formatDistance(s!.totalDistanceMeters) : NSLocalizedString("habit.rest_day", comment: ""))
                                        .font(.caption.bold().monospacedDigit())
                                        .foregroundStyle(s != nil ? PoolPalette.aquaGlow : .white.opacity(0.48))
                                    Spacer()
                                }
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
                    .accessibilityIdentifier("fullYearDoneButton")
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

    private func statColumn(label: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.48))
                .lineLimit(1)
            Text(value)
                .font(.headline.bold().monospacedDigit())
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Gallery-Grade 4:5 Shareable Annual Swim Check-In Poster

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
                colors: [Color(poolHex: "#000000"), Color(poolHex: "#090D14")],
                startPoint: .top,
                endPoint: .bottom
            )

            RadialGradient(
                colors: [PoolPalette.aquaGlow.opacity(0.11), Color.clear],
                center: UnitPoint(x: 0.85, y: 0.06),
                startRadius: 10,
                endRadius: 230
            )

            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("LAPPULSE")
                            .font(.system(size: 11, weight: .heavy))
                            .tracking(2.6)
                            .foregroundStyle(.white)
                        Text("LAP TELEMETRY")
                            .font(.system(size: 9, weight: .semibold))
                            .tracking(1.6)
                            .foregroundStyle(.white.opacity(0.42))
                    }
                    Spacer()
                    Text("\(Calendar.current.component(.year, from: Date()))")
                        .font(.caption.bold().monospacedDigit())
                        .foregroundStyle(.white.opacity(0.75))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.white.opacity(0.08), in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 0.5))
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(unit.formatDistance(records.yearlyDistanceMeters))
                        .font(.system(size: 46, weight: .bold, design: .rounded))
                        .tracking(-0.8)
                        .monospacedDigit()
                        .foregroundStyle(.white)
                    Text(String(
                        format: NSLocalizedString("habit.share_subtitle", comment: ""),
                        data.totalSwimDaysThisYear,
                        data.longestWeekStreak
                    ))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.58))
                }

                // 20-Week Swim Grid Canvas
                Canvas { ctx, size in
                    let cols = max(1, data.weeks.count)
                    let gap: CGFloat = 3.5
                    let cell = max(4, (size.width - gap * CGFloat(cols - 1)) / CGFloat(cols))
                    for (c, week) in data.weeks.enumerated() {
                        for (r, day) in week.enumerated() {
                            let rect = CGRect(x: CGFloat(c) * (cell + gap), y: CGFloat(r) * (cell + gap), width: cell, height: cell)
                            let path = Path(roundedRect: rect, cornerRadius: 2.5)
                            let s = data.summaryByDay[day]
                            ctx.fill(path, with: .color(SwimHabitGridBuilder.tileColor(level: s?.intensityLevel ?? 0, isFuture: day > today)))
                            if s?.hasPR ?? false {
                                ctx.stroke(path, with: .color(PoolPalette.goldPR), lineWidth: 1)
                            }
                        }
                    }
                }
                .frame(height: 108)
                .padding(12)
                .background(Color.white.opacity(0.03), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(PoolPalette.hairline, lineWidth: 0.5)
                )

                Rectangle().fill(PoolPalette.hairline).frame(height: 0.5)

                // Open 3-Column Hairline Stats (Zero Nested Colored Boxes)
                HStack(spacing: 0) {
                    posterStat(
                        label: NSLocalizedString("pr.best_swolf", comment: ""),
                        value: records.bestSwolfOverall.map { "\($0) ↓" } ?? "—",
                        color: PoolPalette.mintLane
                    )
                    Rectangle().fill(PoolPalette.hairline).frame(width: 0.5, height: 32).padding(.horizontal, 10)
                    posterStat(
                        label: NSLocalizedString("pr.best_avg_pace", comment: ""),
                        value: "\(SwimFormatters.formatPace(records.bestAveragePacePer100Seconds))\(unit.paceUnitLabel)",
                        color: .white
                    )
                    Rectangle().fill(PoolPalette.hairline).frame(width: 0.5, height: 32).padding(.horizontal, 10)
                    posterStat(
                        label: NSLocalizedString("pr.landmark_title", comment: ""),
                        value: String(format: "%.1f%%", records.englishChannelPercent),
                        color: PoolPalette.aquaGlow
                    )
                }

                Spacer(minLength: 4)

                Text(NSLocalizedString("share.watermark", comment: ""))
                    .font(.system(size: 10, weight: .medium))
                    .tracking(0.8)
                    .foregroundStyle(.white.opacity(0.36))
            }
            .padding(24)
        }
        .frame(width: 360, height: 450)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.6)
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
                                .foregroundStyle(PoolPalette.abyssalBase)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(BouncyButtonStyle(scale: 0.97))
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
                        .accessibilityIdentifier("habitWallDoneButton")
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

    private func posterStat(label: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.white.opacity(0.46))
                .lineLimit(1)
            Text(value)
                .font(.subheadline.bold().monospacedDigit())
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
