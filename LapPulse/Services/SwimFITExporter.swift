import Foundation

/// Pure-Swift Garmin FIT Protocol 2.0 binary encoder for non-destructive export of
/// post-Lap-Fixer corrected swim sessions (compatible with Strava, Garmin Connect & Intervals.icu).
enum SwimFITExporter {
    /// FIT epoch: 1989-12-31T00:00:00Z
    static let fitEpochUnixSeconds: TimeInterval = 631_065_600

    private static let crcTable: [UInt16] = [
        0x0000, 0xCC01, 0xD801, 0x1400, 0xF001, 0x3C00, 0x2800, 0xE401,
        0xA001, 0x6C00, 0x7800, 0xB400, 0x5000, 0x9C01, 0x8801, 0x4400
    ]

    static func crc16(_ data: Data) -> UInt16 {
        var crc: UInt16 = 0
        for byte in data {
            var tmp = crcTable[Int(crc & 0x0F)]
            crc = (crc >> 4) & 0x0FFF
            crc ^= tmp ^ crcTable[Int(byte & 0x0F)]

            tmp = crcTable[Int(crc & 0x0F)]
            crc = (crc >> 4) & 0x0FFF
            crc ^= tmp ^ crcTable[Int((byte >> 4) & 0x0F)]
        }
        return crc
    }

    static func fitTimestamp(from date: Date) -> UInt32 {
        let delta = max(0, date.timeIntervalSince1970 - fitEpochUnixSeconds)
        return UInt32(min(Double(UInt32.max - 1), delta.rounded()))
    }

    /// Encode a single SwimSession (using post-Lap-Fixer laps & pool length) into a valid FIT 2.0 binary payload.
    static func encode(session: SwimSession, unit: SwimUnitSystem = .metric) -> Data {
        let metrics = SwimAnalyticsEngine.analyze(session: session, unit: unit)
        var records = Data()

        let startTS = fitTimestamp(from: session.startDate)
        let elapsedSeconds = max(1.0, metrics.totalElapsedSeconds)
        let activeSeconds = max(1.0, metrics.activeDurationSeconds)
        let endTS = fitTimestamp(from: session.startDate.addingTimeInterval(elapsedSeconds))

        let totalElapsedMs = scaledUInt32(elapsedSeconds, scale: 1000.0)
        let totalActiveMs = scaledUInt32(activeSeconds, scale: 1000.0)
        let totalDistanceCm = scaledUInt32(metrics.totalDistanceMeters, scale: 100.0)
        let calories = session.activeEnergyKcal.flatMap { $0 > 0 ? UInt16(min(65534, Int($0.rounded()))) : nil } ?? 0xFFFF
        let avgHR = session.averageHeartRate.flatMap { $0 > 0 ? UInt8(min(254, Int($0.rounded()))) : nil } ?? 0xFF
        let maxHR = session.maxHeartRate.flatMap { $0 > 0 ? UInt8(min(254, Int($0.rounded()))) : nil } ?? 0xFF
        let subSport: UInt8 = session.isOpenWater ? 18 : 17 // 17 = lap_swimming, 18 = open_water

        // MARK: Local 0 -> Global 0 (file_id)
        appendDefinition(&records, localNum: 0, globalNum: 0, fields: [
            (0, 1, 0x00),   // type (enum)
            (1, 2, 0x84),   // manufacturer (uint16)
            (2, 2, 0x84),   // product (uint16)
            (3, 4, 0x8C),   // serial_number (uint32z)
            (4, 4, 0x86),   // time_created (uint32)
        ])
        records.append(0x00) // data header local 0
        records.append(4)    // activity
        appendLE(&records, UInt16(255)) // development manufacturer
        appendLE(&records, UInt16(1))   // LapPulse product id
        appendLE(&records, UInt32(max(1, abs(session.id.hashValue) & 0x7FFF_FFFF)))
        appendLE(&records, startTS)

        // MARK: Local 1 -> Global 12 (sport)
        appendDefinition(&records, localNum: 1, globalNum: 12, fields: [
            (0, 1, 0x00),   // sport (enum)
            (1, 1, 0x00),   // sub_sport (enum)
        ])
        records.append(0x01)
        records.append(5)        // swimming
        records.append(subSport) // lap_swimming or open_water

        // MARK: Local 2 -> Global 101 (length) — emitted for pool swims with lap data
        let exportLaps = session.laps.filter { $0.durationSeconds > 0 }
        let activeLapCount = exportLaps.filter { !$0.isRest && $0.distanceMeters > 0 }.count
        if !session.isOpenWater && !exportLaps.isEmpty {
            appendDefinition(&records, localNum: 2, globalNum: 101, fields: [
                (253, 4, 0x86), // timestamp
                (2, 4, 0x86),   // start_time
                (3, 4, 0x86),   // total_elapsed_time (ms)
                (4, 4, 0x86),   // total_timer_time (ms)
                (5, 2, 0x84),   // total_strokes (uint16)
                (6, 2, 0x84),   // avg_speed (mm/s, uint16)
                (7, 1, 0x00),   // swim_stroke (enum)
                (9, 1, 0x02),   // avg_swimming_cadence (strokes/min, uint8)
                (0, 1, 0x00),   // event (enum = 28 length)
                (1, 1, 0x00),   // event_type (enum = 1 stop)
                (12, 1, 0x00),  // length_type (enum: 1 active, 0 idle)
            ])

            var cursor = session.startDate
            for lap in exportLaps {
                let dur = max(0.5, lap.durationSeconds)
                let lapStartTS = fitTimestamp(from: cursor)
                cursor = cursor.addingTimeInterval(dur)
                let lapEndTS = fitTimestamp(from: cursor)
                let durMs = scaledUInt32(dur, scale: 1000.0)
                let isActive = !lap.isRest && lap.distanceMeters > 0
                let strokes: UInt16 = isActive ? UInt16(min(65534, max(0, lap.strokeCount ?? 0))) : 0xFFFF
                let speedMmPerSec: UInt16 = isActive
                    ? UInt16(min(65534, max(0, Int(((lap.distanceMeters / dur) * 1000.0).rounded()))))
                    : 0
                let cadence: UInt8 = {
                    guard isActive, let sc = lap.strokeCount, sc > 0 else { return 0xFF }
                    let spm = (Double(sc) / dur) * 60.0
                    return UInt8(min(254, max(1, Int(spm.rounded()))))
                }()

                records.append(0x02)
                appendLE(&records, lapEndTS)
                appendLE(&records, lapStartTS)
                appendLE(&records, durMs)
                appendLE(&records, durMs)
                appendLE(&records, strokes)
                appendLE(&records, speedMmPerSec)
                records.append(isActive ? fitSwimStroke(lap.strokeStyle) : 0xFF)
                records.append(cadence)
                records.append(28) // length
                records.append(1)  // stop
                records.append(isActive ? 1 : 0)
            }
        }

        // MARK: Local 3 -> Global 19 (lap)
        appendDefinition(&records, localNum: 3, globalNum: 19, fields: [
            (253, 4, 0x86), // timestamp
            (2, 4, 0x86),   // start_time
            (7, 4, 0x86),   // total_elapsed_time (ms)
            (8, 4, 0x86),   // total_timer_time (ms)
            (9, 4, 0x86),   // total_distance (cm)
            (11, 2, 0x84),  // total_calories
            (15, 1, 0x02),  // avg_heart_rate
            (16, 1, 0x02),  // max_heart_rate
            (25, 1, 0x00),  // sport
            (32, 2, 0x84),  // num_lengths
            (40, 2, 0x84),  // num_active_lengths
            (0, 1, 0x00),   // event (9 = lap)
            (1, 1, 0x00),   // event_type (1 = stop)
        ])
        records.append(0x03)
        appendLE(&records, endTS)
        appendLE(&records, startTS)
        appendLE(&records, totalElapsedMs)
        appendLE(&records, totalActiveMs)
        appendLE(&records, totalDistanceCm)
        appendLE(&records, calories)
        records.append(avgHR)
        records.append(maxHR)
        records.append(5) // swimming
        appendLE(&records, session.isOpenWater ? UInt16(0xFFFF) : UInt16(min(65534, exportLaps.count)))
        appendLE(&records, session.isOpenWater ? UInt16(0xFFFF) : UInt16(min(65534, activeLapCount)))
        records.append(9) // lap
        records.append(1) // stop

        // MARK: Local 4 -> Global 18 (session)
        let poolLenCm: UInt16 = session.isOpenWater
            ? 0xFFFF
            : UInt16(min(65534, max(100, Int((metrics.poolLengthMeters * 100.0).rounded()))))
        let poolUnitByte: UInt8 = session.isOpenWater
            ? 0xFF
            : (abs(metrics.poolLengthMeters - 22.86) < 0.5 ? 1 : 0) // 0=metric, 1=statute

        appendDefinition(&records, localNum: 4, globalNum: 18, fields: [
            (253, 4, 0x86), // timestamp
            (2, 4, 0x86),   // start_time
            (5, 1, 0x00),   // sport
            (6, 1, 0x00),   // sub_sport
            (7, 4, 0x86),   // total_elapsed_time (ms)
            (8, 4, 0x86),   // total_timer_time (ms)
            (9, 4, 0x86),   // total_distance (cm)
            (11, 2, 0x84),  // total_calories
            (16, 1, 0x02),  // avg_heart_rate
            (17, 1, 0x02),  // max_heart_rate
            (33, 2, 0x84),  // num_active_lengths
            (44, 2, 0x84),  // pool_length (cm)
            (46, 1, 0x00),  // pool_length_unit
            (26, 2, 0x84),  // num_laps
            (0, 1, 0x00),   // event (8 = session)
            (1, 1, 0x00),   // event_type (1 = stop)
        ])
        records.append(0x04)
        appendLE(&records, endTS)
        appendLE(&records, startTS)
        records.append(5)
        records.append(subSport)
        appendLE(&records, totalElapsedMs)
        appendLE(&records, totalActiveMs)
        appendLE(&records, totalDistanceCm)
        appendLE(&records, calories)
        records.append(avgHR)
        records.append(maxHR)
        appendLE(&records, session.isOpenWater ? UInt16(0xFFFF) : UInt16(min(65534, activeLapCount)))
        appendLE(&records, poolLenCm)
        records.append(poolUnitByte)
        appendLE(&records, UInt16(1))
        records.append(8) // session
        records.append(1) // stop

        // MARK: Local 5 -> Global 34 (activity)
        appendDefinition(&records, localNum: 5, globalNum: 34, fields: [
            (253, 4, 0x86), // timestamp
            (0, 4, 0x86),   // total_timer_time (ms)
            (1, 2, 0x84),   // num_sessions
            (2, 1, 0x00),   // type (0 = manual)
            (3, 1, 0x00),   // event (26 = activity)
            (4, 1, 0x00),   // event_type (1 = stop)
        ])
        records.append(0x05)
        appendLE(&records, endTS)
        appendLE(&records, totalActiveMs)
        appendLE(&records, UInt16(1))
        records.append(0)
        records.append(26)
        records.append(1)

        // MARK: 14-byte FIT 2.0 Header + Data + Trailing File CRC-16
        var header = Data()
        header.append(14)           // header size
        header.append(0x20)         // FIT protocol 2.0
        appendLE(&header, UInt16(2132)) // profile 21.32
        appendLE(&header, UInt32(records.count))
        header.append(contentsOf: [0x2E, 0x46, 0x49, 0x54]) // ".FIT"
        let headerCRC = crc16(header)
        appendLE(&header, headerCRC)

        var file = Data()
        file.append(header)
        file.append(records)
        // Because crc16(header) == 0 once headerCRC is appended, crc16(file) == crc16(records)
        let fileCRC = crc16(file)
        appendLE(&file, fileCRC)
        return file
    }

    static func exportURL(session: SwimSession, unit: SwimUnitSystem = .metric) -> URL? {
        let data = encode(session: session, unit: unit)
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.dateFormat = "yyyyMMdd-HHmm"
        let stamp = fmt.string(from: session.startDate)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("LapPulse-\(stamp).fit")
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    // MARK: - Helpers

    private static func fitSwimStroke(_ style: SwimStrokeStyle) -> UInt8 {
        switch style {
        case .freestyle: return 0
        case .backstroke: return 1
        case .breaststroke: return 2
        case .butterfly: return 3
        case .kickboard: return 4 // drill
        case .mixed: return 5
        }
    }

    private static func scaledUInt32(_ value: Double, scale: Double) -> UInt32 {
        let scaled = max(0, (value * scale).rounded())
        return UInt32(min(Double(UInt32.max - 1), scaled))
    }

    private static func appendDefinition(
        _ data: inout Data,
        localNum: UInt8,
        globalNum: UInt16,
        fields: [(UInt8, UInt8, UInt8)]
    ) {
        data.append(0x40 | (localNum & 0x0F)) // definition message header
        data.append(0x00)                     // reserved
        data.append(0x00)                     // architecture: little-endian
        appendLE(&data, globalNum)
        data.append(UInt8(fields.count))
        for (fieldNum, size, baseType) in fields {
            data.append(fieldNum)
            data.append(size)
            data.append(baseType)
        }
    }

    private static func appendLE(_ data: inout Data, _ value: UInt16) {
        var le = value.littleEndian
        withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
    }

    private static func appendLE(_ data: inout Data, _ value: UInt32) {
        var le = value.littleEndian
        withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
    }
}
