import SwiftUI

// MARK: - Day Summary Model for HabitKit Swim Contribution Grid

struct SwimDaySummary: Identifiable, Hashable {
    let date: Date
    let totalDistanceMeters: Double
    let sessionCount: Int
    let bestPaceSeconds: Double?
    let avgSwolf: Double?
    let hasPR: Bool

    var id: Date { date }

    /// 0 = empty, 1..4 = glowing aquatic intensity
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

enum SwimHabitGridBuilder {
    /// Builds `weekCount` columns × 7 rows ending on the current week's Sunday (or Saturday per locale).
    static func buildGrid(
        sessions: [SwimSession],
        records: SwimPersonalRecords,
        unit: SwimUnitSystem,
        weekCount: Int
    ) -> (weeks: [[Date]], summaryByDay: [Date: SwimDaySummary], totalSwimDaysThisYear: Int, longestWeekStreak: Int) {
        var cal = Calendar.current
        cal.firstWeekday = 2 // Monday top row (HabitKit style!)
        let today = cal.startOfDay(for: Date())

        // Aggregate sessions by startOfDay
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
                let m = SwimAnalyticsEngine.analyze(session: s)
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

        // Longest weekly streak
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

        // Build `weekCount` columns ending at current week
        let currentWeekStart = cal.dateInterval(of: .weekOfYear, for: today)?.start ?? today
        var weeks: [[Date]] = []
        for offset in stride(from: weekCount - 1, through: 0, by: -1) {
            guard let wkStart = cal.date(byAdding: .weekOfYear, value: -offset, to: currentWeekStart) else { continue }
            var days: [Date] = []
            for d in 0..<7 {
                if let day = cal.date(byAdding: .day, value: d, to: wkStart) {
                    days.append(cal.startOfDay(for: day))
                }
            }
            weeks.append(days)
        }

        return (weeks, summaryByDay, yearSwimDays, max(bestStreak, records.currentWeekStreak))
    }

    static func tileColor(level: Int, isFuture: Bool) -> Color {
        if isFuture { return Color.white.opacity(0.025) }
        switch level {
        case 0: return Color(poolHex: "#102136")
        case 1: return Color(poolHex: "#0369A1").opacity(0.75)
        case 2: return Color(poolHex: "#0EA5E9")
        case 3: return Color(poolHex: "#22D3EE")
        default: return Color(poolHex: "#67E8F9")
        }
    }
}

// MARK: - HabitKit-Style Swim Check-In Grid Card (Zero TabView Gesture Conflict!)

struct SwimHabitGridCard: View {
    let sessions: [SwimSession]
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

    private var gridData: (weeks: [[Date]], summaryByDay: [Date: SwimDaySummary], totalSwimDaysThisYear: Int, longestWeekStreak: Int) {
        SwimHabitGridBuilder.buildGrid(sessions: sessions, records: records, unit: unit, weekCount: 17)
    }

    private var swumToday: Bool {
        (gridData.summaryByDay[today]?.totalDistanceMeters ?? 0) > 0
    }

    private var thisWeekSwimDays: Int {
        var cal = Calendar.current
        cal.firstWeekday = 2
        guard let wkInterval = cal.dateInterval(of: .weekOfYear, for: today) else { return 0 }
        return gridData.summaryByDay.keys.filter { wkInterval.contains($0) }.count
    }

    var body: some View {
        let data = gridData

        VStack(alignment: .leading, spacing: 14) {
            // HabitKit Iconic Header: Icon + Title/Streak + Share + Check-In Rounded Square
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [PoolPalette.poolBlue.opacity(0.32), PoolPalette.aquaGlow.opacity(0.22)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 42, height: 42)
                    Image(systemName: "figure.pool.swim")
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(PoolPalette.aquaGlow)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(NSLocalizedString("habit.grid_title", comment: ""))
                        .font(.headline.bold())
                        .foregroundStyle(.white)
                    Text(String(
                        format: NSLocalizedString("habit.grid_subtitle", comment: ""),
                        thisWeekSwimDays,
                        max(1, weeklyGoalSessions),
                        records.currentWeekStreak
                    ))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.62))
                    .lineLimit(1)
                }

                Spacer(minLength: 4)

                Button {
                    PoolHaptics.impact(.light)
                    showingGridShareSheet = true
                } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white.opacity(0.75))
                        .frame(width: 36, height: 36)
                        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                }
                .buttonStyle(BouncyButtonStyle(scale: 0.90))
                .accessibilityLabel(NSLocalizedString("habit.share_wall", comment: ""))

                // HabitKit Signature Check-In Action Tile (Glows Cyan ✓ when swum today, + to quick log)
                Button {
                    if swumToday {
                        PoolHaptics.notify(.success)
                        withAnimation(PoolMotion.snappy) {
                            selectedDay = today
                        }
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
                                    : AnyShapeStyle(Color.white.opacity(0.09))
                            )
                            .frame(width: 40, height: 40)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(swumToday ? Color.white.opacity(0.28) : PoolPalette.aquaGlow.opacity(0.45), lineWidth: 1.2)
                            )
                            .shadow(color: swumToday ? PoolPalette.aquaGlow.opacity(0.45) : .clear, radius: 8, y: 2)

                        Image(systemName: swumToday ? "checkmark" : "plus")
                            .font(.system(size: 17, weight: .heavy))
                            .foregroundStyle(swumToday ? Color(poolHex: "#040C18") : PoolPalette.aquaGlow)
                    }
                }
                .buttonStyle(BouncyButtonStyle(scale: 0.88))
            }

            // Selected Day Live Inspector Pill (appears when tapping any tile!)
            if let picked = selectedDay {
                selectedDayPill(for: picked, summary: data.summaryByDay[picked])
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }

            // 17-Week Glowing Tile Matrix (Fits cleanly edge-to-edge on iPhone, zero swipe conflict!)
            HStack(spacing: 4) {
                ForEach(Array(data.weeks.enumerated()), id: \.offset) { _, week in
                    VStack(spacing: 4) {
                        ForEach(week, id: \.self) { day in
                            let summary = data.summaryByDay[day]
                            let level = summary?.intensityLevel ?? 0
                            let isToday = day == today
                            let isFuture = day > today
                            let isSelected = selectedDay == day
                            let hasPR = summary?.hasPR ?? false

                            RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                                .fill(SwimHabitGridBuilder.tileColor(level: level, isFuture: isFuture))
                                .aspectRatio(1, contentMode: .fit)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                                        .strokeBorder(
                                            isSelected
                                                ? Color.white
                                                : (hasPR ? PoolPalette.goldPR : (isToday ? Color.white.opacity(0.75) : Color.clear)),
                                            lineWidth: isSelected ? 1.6 : (hasPR || isToday ? 1.2 : 0)
                                        )
                                )
                                .shadow(
                                    color: level >= 3 ? PoolPalette.aquaGlow.opacity(0.48) : .clear,
                                    radius: 4
                                )
                                .scaleEffect(isSelected ? 1.22 : 1.0)
                                .onTapGesture {
                                    guard !isFuture else { return }
                                    if level > 0 {
                                        PoolHaptics.impact(.light, intensity: 0.85)
                                    } else {
                                        PoolHaptics.selection()
                                    }
                                    withAnimation(PoolMotion.snappy) {
                                        selectedDay = (selectedDay == day) ? nil : day
                                    }
                                }
                        }
                    }
                }
            }
            .padding(.vertical, 2)

            // Footer: Compact Stats + Full Year (52w) + Classic HabitKit Legend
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
                        .foregroundStyle(.white.opacity(0.48))
                    ForEach(0..<5, id: \.self) { lvl in
                        RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                            .fill(SwimHabitGridBuilder.tileColor(level: lvl, isFuture: false))
                            .frame(width: 10, height: 10)
                    }
                    Text(NSLocalizedString("habit.legend_more", comment: ""))
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.48))
                }
            }
        }
        .poolCard()
        .sheet(isPresented: $showingFullYearSheet) {
            FullYearHabitGridSheet(sessions: sessions, records: records, unit: unit)
        }
        .sheet(isPresented: $showingGridShareSheet) {
            SwimHabitWallShareSheet(sessions: sessions, records: records, unit: unit)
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
                Text("·")
                    .foregroundStyle(.white.opacity(0.4))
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
        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

// MARK: - Full-Year 52-Week Scrollable HabitKit Sheet

private struct FullYearHabitGridSheet: View {
    @Environment(\.dismiss) private var dismiss

    let sessions: [SwimSession]
    let records: SwimPersonalRecords
    let unit: SwimUnitSystem

    @State private var selectedDay: Date?

    private var today: Date {
        Calendar.current.startOfDay(for: Date())
    }

    private var yearData: (weeks: [[Date]], summaryByDay: [Date: SwimDaySummary], totalSwimDaysThisYear: Int, longestWeekStreak: Int) {
        SwimHabitGridBuilder.buildGrid(sessions: sessions, records: records, unit: unit, weekCount: 52)
    }

    var body: some View {
        let data = yearData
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

                            ScrollViewReader { proxy in
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 4) {
                                        ForEach(Array(data.weeks.enumerated()), id: \.offset) { idx, week in
                                            VStack(spacing: 4) {
                                                ForEach(week, id: \.self) { day in
                                                    let summary = data.summaryByDay[day]
                                                    let level = summary?.intensityLevel ?? 0
                                                    let isFuture = day > today
                                                    let isSelected = selectedDay == day

                                                    RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                                                        .fill(SwimHabitGridBuilder.tileColor(level: level, isFuture: isFuture))
                                                        .frame(width: 14, height: 14)
                                                        .overlay(
                                                            RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                                                                .strokeBorder(isSelected ? Color.white : Color.clear, lineWidth: 1.4)
                                                        )
                                                        .onTapGesture {
                                                            guard !isFuture else { return }
                                                            PoolHaptics.selection()
                                                            withAnimation(PoolMotion.snappy) { selectedDay = day }
                                                        }
                                                }
                                            }
                                            .id(idx)
                                        }
                                    }
                                    .padding(.vertical, 4)
                                }
                                .onAppear {
                                    proxy.scrollTo(max(0, data.weeks.count - 1), anchor: .trailing)
                                }
                            }

                            if let day = selectedDay {
                                let s = data.summaryByDay[day]
                                HStack {
                                    Text(day.formatted(date: .abbreviated, time: .omitted))
                                        .font(.caption.bold())
                                        .foregroundStyle(.white)
                                    Text("·")
                                        .foregroundStyle(.white.opacity(0.4))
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
        }
        .preferredColorScheme(.dark)
    }

    private func statBox(label: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.58))
                .lineLimit(1)
            Text(value)
                .font(.headline.bold().monospacedDigit())
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .poolCard(cornerRadius: 16, padding: 0)
        .padding(0)
    }
}

// MARK: - HabitKit-Style 4:5 Shareable Annual Swim Check-In Wall Card

private struct SwimHabitWallShareSheet: View {
    @Environment(\.dismiss) private var dismiss

    let sessions: [SwimSession]
    let records: SwimPersonalRecords
    let unit: SwimUnitSystem

    @State private var renderedImage: UIImage?

    private var shareData: (weeks: [[Date]], summaryByDay: [Date: SwimDaySummary], totalSwimDaysThisYear: Int, longestWeekStreak: Int) {
        SwimHabitGridBuilder.buildGrid(sessions: sessions, records: records, unit: unit, weekCount: 20)
    }

    private var wallCardCanvas: some View {
        let data = shareData
        let today = Calendar.current.startOfDay(for: Date())

        return ZStack {
            LinearGradient(
                colors: [Color(poolHex: "#030A14"), Color(poolHex: "#071C36"), Color(poolHex: "#040E1D")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(PoolPalette.aquaGlow.opacity(0.24))
                .frame(width: 260, height: 260)
                .blur(radius: 70)
                .offset(x: 110, y: -160)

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
                        .font(.system(size: 42, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                    Text(String(
                        format: NSLocalizedString("habit.share_subtitle", comment: ""),
                        data.totalSwimDaysThisYear,
                        data.longestWeekStreak
                    ))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.75))
                }

                // Glowing 20-week HabitKit Contribution Wall
                HStack(spacing: 4) {
                    ForEach(Array(data.weeks.enumerated()), id: \.offset) { _, week in
                        VStack(spacing: 4) {
                            ForEach(week, id: \.self) { day in
                                let summary = data.summaryByDay[day]
                                let level = summary?.intensityLevel ?? 0
                                let isFuture = day > today
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .fill(SwimHabitGridBuilder.tileColor(level: level, isFuture: isFuture))
                                    .aspectRatio(1, contentMode: .fit)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                                            .strokeBorder((summary?.hasPR ?? false) ? PoolPalette.goldPR : Color.clear, lineWidth: 1)
                                    )
                            }
                        }
                    }
                }
                .padding(14)
                .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(PoolPalette.aquaGlow.opacity(0.24), lineWidth: 0.9)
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
                .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
        )
    }

    var body: some View {
        NavigationStack {
            ZStack {
                PoolBackdrop()
                VStack(spacing: 20) {
                    wallCardCanvas
                        .shadow(color: PoolPalette.poolBlue.opacity(0.35), radius: 24, y: 12)

                    if let renderedImage {
                        ShareLink(
                            item: Image(uiImage: renderedImage),
                            preview: SharePreview("LapPulse Swim Grid", image: Image(uiImage: renderedImage))
                        ) {
                            Label(NSLocalizedString("habit.share_wall", comment: ""), systemImage: "square.and.arrow.up")
                                .font(.headline.bold())
                                .foregroundStyle(Color(poolHex: "#040C18"))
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
