import Foundation

public struct SamplePollResult: Sendable {
    public var database: PersistedUsageDatabase
    public var speed: LiveSpeedSnapshot
    public var wifiDeltaBytes: UInt64
    public var cellularDeltaBytes: UInt64
}

public final class UsageStore {
    public static let shared = UsageStore()

    private let lock = NSLock()
    private let fileURL: URL
    private let isUsingAppGroup: Bool
    private var database: PersistedUsageDatabase
    private var lastDiskWriteTime: Date = .distantPast
    private var unflushedDeltaBytes: UInt64 = 0
    private var lastKnownFileModDate: Date?

    public init() {
        let resolved = Self.resolveStorageLocation()
        self.fileURL = resolved.dir.appendingPathComponent("usage_store_v1.json")
        self.isUsingAppGroup = resolved.isAppGroup
        if let loaded = Self.loadFromDisk(url: self.fileURL) {
            self.database = loaded.db
            self.lastKnownFileModDate = loaded.modDate
        } else {
            let now = Date()
            let initialSnapshot = NetworkInterfaceReader.takeSnapshot(at: now)
            let todayKey = DatePeriodHelper.dayKey(for: now)
            var initialDB = PersistedUsageDatabase(
                schemaVersion: 1,
                installDate: now,
                lastUpdated: now,
                lastHardwareSnapshot: initialSnapshot,
                dailyRecords: [todayKey: DailyUsageRecord(dayKey: todayKey)],
                quotaSettings: QuotaSettings(),
                themePreference: .system,
                sentNotificationKeys: []
            )
            let period = DatePeriodHelper.currentBillingPeriod(
                referenceDate: now,
                startDay: initialDB.quotaSettings.billingCycleStartDay
            )
            initialDB.quotaSettings.calibrationPeriodKey = period.periodKey
            self.database = initialDB
            self.saveToDiskLocked(force: true)
        }
    }

    public var usesSharedAppGroupContainer: Bool {
        isUsingAppGroup
    }

    public func currentDatabase() -> PersistedUsageDatabase {
        lock.lock()
        defer { lock.unlock() }
        reloadIfDiskIsNewerLocked()
        return database
    }

    /// Samples kernel interface counters, handles 32-bit 4 GiB wrap-around & iPhone reboots, updates daily records, and returns live speed.
    @discardableResult
    public func pollAndRecord(now: Date = Date(), forceFlush: Bool = false) -> SamplePollResult {
        lock.lock()
        defer { lock.unlock() }

        reloadIfDiskIsNewerLocked()

        let currentSnapshot = NetworkInterfaceReader.takeSnapshot(at: now)
        ensureActivePeriodCalibrationValidityLocked(now: now)

        guard let previousSnapshot = database.lastHardwareSnapshot else {
            let todayKey = DatePeriodHelper.dayKey(for: now)
            if database.dailyRecords[todayKey] == nil {
                database.dailyRecords[todayKey] = DailyUsageRecord(dayKey: todayKey)
            }
            database.lastHardwareSnapshot = currentSnapshot
            database.lastUpdated = now
            saveToDiskLocked(force: true)
            return SamplePollResult(
                database: database,
                speed: .zero,
                wifiDeltaBytes: 0,
                cellularDeltaBytes: 0
            )
        }

        let elapsed = max(0.05, now.timeIntervalSince(previousSnapshot.timestamp))
        let sameBootSession = abs(currentSnapshot.bootTime - previousSnapshot.bootTime) < 5.0

        var wifiRxDelta: UInt64 = 0
        var wifiTxDelta: UInt64 = 0
        var cellRxDelta: UInt64 = 0
        var cellTxDelta: UInt64 = 0

        for (ifName, currentBytes) in currentSnapshot.interfaces {
            let rxDelta: UInt64
            let txDelta: UInt64

            if sameBootSession, let prevBytes = previousSnapshot.interfaces[ifName] {
                rxDelta = Self.computeCounterDelta(
                    current: currentBytes.rx,
                    previous: prevBytes.rx,
                    elapsedSeconds: elapsed
                )
                txDelta = Self.computeCounterDelta(
                    current: currentBytes.tx,
                    previous: prevBytes.tx,
                    elapsedSeconds: elapsed
                )
            } else {
                // Either phone rebooted (new boot session started counters from 0) or new pdp_ip interface came online
                rxDelta = UInt64(currentBytes.rx)
                txDelta = UInt64(currentBytes.tx)
            }

            if ifName == "en0" {
                wifiRxDelta &+= rxDelta
                wifiTxDelta &+= txDelta
            } else if ifName.hasPrefix("pdp_ip") {
                cellRxDelta &+= rxDelta
                cellTxDelta &+= txDelta
            }
        }

        let totalDelta = wifiRxDelta &+ wifiTxDelta &+ cellRxDelta &+ cellTxDelta
        if totalDelta > 0 {
            applyDeltaAcrossDaysLocked(
                from: previousSnapshot.timestamp,
                to: now,
                wifiRx: wifiRxDelta,
                wifiTx: wifiTxDelta,
                cellRx: cellRxDelta,
                cellTx: cellTxDelta
            )
        } else {
            let todayKey = DatePeriodHelper.dayKey(for: now)
            if database.dailyRecords[todayKey] == nil {
                database.dailyRecords[todayKey] = DailyUsageRecord(dayKey: todayKey)
            }
        }

        database.lastHardwareSnapshot = currentSnapshot
        database.lastUpdated = now
        unflushedDeltaBytes &+= totalDelta

        // Live speed is meaningful only for short interactive intervals (not multi-minute background jumps)
        let speed: LiveSpeedSnapshot
        if sameBootSession && elapsed <= 10.0 {
            speed = LiveSpeedSnapshot(
                wifiDownloadBps: Double(wifiRxDelta) / elapsed,
                wifiUploadBps: Double(wifiTxDelta) / elapsed,
                cellularDownloadBps: Double(cellRxDelta) / elapsed,
                cellularUploadBps: Double(cellTxDelta) / elapsed
            )
        } else {
            speed = .zero
        }

        let timeSinceLastWrite = now.timeIntervalSince(lastDiskWriteTime)
        let shouldWrite = forceFlush
            || (unflushedDeltaBytes > 0 && timeSinceLastWrite >= 5.0)
            || unflushedDeltaBytes >= 262_144

        if shouldWrite {
            saveToDiskLocked(force: true)
        }

        return SamplePollResult(
            database: database,
            speed: speed,
            wifiDeltaBytes: wifiRxDelta &+ wifiTxDelta,
            cellularDeltaBytes: cellRxDelta &+ cellTxDelta
        )
    }

    public func flushToDisk() {
        lock.lock()
        defer { lock.unlock() }
        saveToDiskLocked(force: true)
    }

    // MARK: - Queries & Aggregations

    public static func todayRecord(in db: PersistedUsageDatabase, now: Date = Date()) -> DailyUsageRecord {
        let key = DatePeriodHelper.dayKey(for: now)
        return db.dailyRecords[key] ?? DailyUsageRecord(dayKey: key)
    }

    public static func recentRecords(in db: PersistedUsageDatabase, days: Int, endingAt now: Date = Date()) -> [DailyUsageRecord] {
        let count = max(1, days)
        let todayStart = DatePeriodHelper.startOfDay(for: now)
        return (0..<count).reversed().map { offset in
            let date = DatePeriodHelper.addDays(-offset, to: todayStart)
            let key = DatePeriodHelper.dayKey(for: date)
            return db.dailyRecords[key] ?? DailyUsageRecord(dayKey: key)
        }
    }

    public static func activePeriodSummary(in db: PersistedUsageDatabase, now: Date = Date()) -> PeriodUsageSummary {
        let period = DatePeriodHelper.currentBillingPeriod(
            referenceDate: now,
            startDay: db.quotaSettings.billingCycleStartDay
        )

        var wifiRx: UInt64 = 0
        var wifiTx: UInt64 = 0
        var cellRx: UInt64 = 0
        var cellTx: UInt64 = 0

        var cursor = period.start
        while cursor <= period.end {
            let key = DatePeriodHelper.dayKey(for: cursor)
            if let rec = db.dailyRecords[key] {
                wifiRx &+= rec.wifiRxBytes
                wifiTx &+= rec.wifiTxBytes
                cellRx &+= rec.cellularRxBytes
                cellTx &+= rec.cellularTxBytes
            }
            cursor = DatePeriodHelper.addDays(1, to: cursor)
        }

        let validCalibration = (db.quotaSettings.calibrationPeriodKey == period.periodKey)
        let wifiOffset = validCalibration ? db.quotaSettings.manualWiFiOffsetBytes : 0
        let cellOffset = validCalibration ? db.quotaSettings.manualCellularOffsetBytes : 0

        return PeriodUsageSummary(
            startDate: period.start,
            endDate: period.end,
            periodKey: period.periodKey,
            daysElapsed: period.elapsedDays,
            totalDaysInPeriod: period.totalDays,
            wifiRxBytes: wifiRx,
            wifiTxBytes: wifiTx,
            wifiOffsetBytes: wifiOffset,
            cellularRxBytes: cellRx,
            cellularTxBytes: cellTx,
            cellularOffsetBytes: cellOffset
        )
    }

    // MARK: - Settings, Calibration & Reset

    public func updateQuotaSettings(_ transform: (inout QuotaSettings) -> Void) -> PersistedUsageDatabase {
        lock.lock()
        defer { lock.unlock() }
        reloadIfDiskIsNewerLocked()
        transform(&database.quotaSettings)
        let period = DatePeriodHelper.currentBillingPeriod(
            referenceDate: Date(),
            startDay: database.quotaSettings.billingCycleStartDay
        )
        database.quotaSettings.calibrationPeriodKey = period.periodKey
        database.lastUpdated = Date()
        saveToDiskLocked(force: true)
        return database
    }

    public func updateThemePreference(_ preference: ThemePreference) -> PersistedUsageDatabase {
        lock.lock()
        defer { lock.unlock() }
        reloadIfDiskIsNewerLocked()
        database.themePreference = preference
        database.lastUpdated = Date()
        saveToDiskLocked(force: true)
        return database
    }

    public func markNotificationSent(_ key: String) {
        lock.lock()
        defer { lock.unlock() }
        reloadIfDiskIsNewerLocked()
        if !database.sentNotificationKeys.contains(key) {
            database.sentNotificationKeys.append(key)
            if database.sentNotificationKeys.count > 60 {
                database.sentNotificationKeys.removeFirst(database.sentNotificationKeys.count - 60)
            }
            database.lastUpdated = Date()
            saveToDiskLocked(force: true)
        }
    }

    public func resetToday(now: Date = Date()) -> PersistedUsageDatabase {
        lock.lock()
        defer { lock.unlock() }
        let key = DatePeriodHelper.dayKey(for: now)
        database.dailyRecords[key] = DailyUsageRecord(dayKey: key)
        database.lastHardwareSnapshot = NetworkInterfaceReader.takeSnapshot(at: now)
        database.lastUpdated = now
        saveToDiskLocked(force: true)
        return database
    }

    public func resetAllHistory(now: Date = Date()) -> PersistedUsageDatabase {
        lock.lock()
        defer { lock.unlock() }
        let key = DatePeriodHelper.dayKey(for: now)
        database.dailyRecords = [key: DailyUsageRecord(dayKey: key)]
        database.quotaSettings.manualWiFiOffsetBytes = 0
        database.quotaSettings.manualCellularOffsetBytes = 0
        database.sentNotificationKeys = []
        database.lastHardwareSnapshot = NetworkInterfaceReader.takeSnapshot(at: now)
        database.installDate = now
        database.lastUpdated = now
        saveToDiskLocked(force: true)
        return database
    }

    // MARK: - CSV Export

    public func exportCSV() -> String {
        let db = currentDatabase()
        var lines: [String] = [
            "Tarih,WiFi_Indirme_MB,WiFi_Yukleme_MB,WiFi_Toplam_MB,Hucresel_Indirme_MB,Hucresel_Yukleme_MB,Hucresel_Toplam_MB"
        ]
        let sortedKeys = db.dailyRecords.keys.sorted()
        let mb = 1_048_576.0
        for key in sortedKeys {
            guard let rec = db.dailyRecords[key] else { continue }
            let row = String(
                format: "%@,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f",
                key,
                Double(rec.wifiRxBytes) / mb,
                Double(rec.wifiTxBytes) / mb,
                Double(rec.wifiTotalBytes) / mb,
                Double(rec.cellularRxBytes) / mb,
                Double(rec.cellularTxBytes) / mb,
                Double(rec.cellularTotalBytes) / mb
            )
            lines.append(row)
        }
        return lines.joined(separator: "\n")
    }

    // MARK: - Internal Delta & Storage Helpers

    private static func computeCounterDelta(current: UInt32, previous: UInt32, elapsedSeconds: TimeInterval) -> UInt64 {
        if current >= previous {
            return UInt64(current - previous)
        }
        // Unsigned 32-bit modular wrap-around (4 GiB boundary)
        let wrappedDelta = UInt64(current &- previous)
        // Plausibility cap: 2 Gbps (~250 MB/s) sustained over elapsed time, minimum 512 MB window
        let maxPlausible = max(UInt64(elapsedSeconds * 250_000_000.0), 536_870_912)
        if wrappedDelta <= maxPlausible {
            return wrappedDelta
        } else {
            return UInt64(current)
        }
    }

    private func ensureActivePeriodCalibrationValidityLocked(now: Date) {
        let period = DatePeriodHelper.currentBillingPeriod(
            referenceDate: now,
            startDay: database.quotaSettings.billingCycleStartDay
        )
        if database.quotaSettings.calibrationPeriodKey != period.periodKey {
            database.quotaSettings.calibrationPeriodKey = period.periodKey
            database.quotaSettings.manualWiFiOffsetBytes = 0
            database.quotaSettings.manualCellularOffsetBytes = 0
        }
    }

    private func applyDeltaAcrossDaysLocked(
        from startDate: Date,
        to endDate: Date,
        wifiRx: UInt64,
        wifiTx: UInt64,
        cellRx: UInt64,
        cellTx: UInt64
    ) {
        let startKey = DatePeriodHelper.dayKey(for: startDate)
        let endKey = DatePeriodHelper.dayKey(for: endDate)

        if startKey == endKey || endDate <= startDate {
            addBytesLocked(dayKey: endKey, wifiRx: wifiRx, wifiTx: wifiTx, cellRx: cellRx, cellTx: cellTx)
            return
        }

        // If interval spans more than 31 days, attribute directly to endKey
        let totalDuration = endDate.timeIntervalSince(startDate)
        if totalDuration <= 0 || totalDuration > (31.0 * 86_400.0) {
            addBytesLocked(dayKey: endKey, wifiRx: wifiRx, wifiTx: wifiTx, cellRx: cellRx, cellTx: cellTx)
            return
        }

        var segments: [(key: String, duration: TimeInterval)] = []
        var cursor = startDate
        while cursor < endDate {
            let dayStart = DatePeriodHelper.startOfDay(for: cursor)
            let nextMidnight = DatePeriodHelper.addDays(1, to: dayStart)
            let segmentEnd = min(nextMidnight, endDate)
            let duration = max(0, segmentEnd.timeIntervalSince(cursor))
            segments.append((key: DatePeriodHelper.dayKey(for: cursor), duration: duration))
            if segmentEnd >= endDate { break }
            cursor = segmentEnd
        }

        guard !segments.isEmpty else {
            addBytesLocked(dayKey: endKey, wifiRx: wifiRx, wifiTx: wifiTx, cellRx: cellRx, cellTx: cellTx)
            return
        }

        var remWifiRx = wifiRx
        var remWifiTx = wifiTx
        var remCellRx = cellRx
        var remCellTx = cellTx

        for idx in segments.indices {
            let seg = segments[idx]
            if idx == segments.count - 1 {
                addBytesLocked(dayKey: seg.key, wifiRx: remWifiRx, wifiTx: remWifiTx, cellRx: remCellRx, cellTx: remCellTx)
            } else {
                let ratio = min(max(seg.duration / totalDuration, 0), 1)
                let partWifiRx = min(remWifiRx, UInt64(Double(wifiRx) * ratio))
                let partWifiTx = min(remWifiTx, UInt64(Double(wifiTx) * ratio))
                let partCellRx = min(remCellRx, UInt64(Double(cellRx) * ratio))
                let partCellTx = min(remCellTx, UInt64(Double(cellTx) * ratio))

                remWifiRx -= partWifiRx
                remWifiTx -= partWifiTx
                remCellRx -= partCellRx
                remCellTx -= partCellTx

                addBytesLocked(dayKey: seg.key, wifiRx: partWifiRx, wifiTx: partWifiTx, cellRx: partCellRx, cellTx: partCellTx)
            }
        }
    }

    private func addBytesLocked(dayKey: String, wifiRx: UInt64, wifiTx: UInt64, cellRx: UInt64, cellTx: UInt64) {
        var record = database.dailyRecords[dayKey] ?? DailyUsageRecord(dayKey: dayKey)
        record.wifiRxBytes &+= wifiRx
        record.wifiTxBytes &+= wifiTx
        record.cellularRxBytes &+= cellRx
        record.cellularTxBytes &+= cellTx
        database.dailyRecords[dayKey] = record

        // Keep up to ~400 days of daily records to stay feather-light forever
        if database.dailyRecords.count > 420 {
            let keysToRemove = database.dailyRecords.keys.sorted().prefix(database.dailyRecords.count - 400)
            for k in keysToRemove {
                database.dailyRecords.removeValue(forKey: k)
            }
        }
    }

    private static func resolveStorageLocation() -> (dir: URL, isAppGroup: Bool) {
        let fm = FileManager.default
        var candidateGroups: [String] = []

        if let bundleID = Bundle.main.bundleIdentifier {
            let lowered = bundleID.lowercased()
            let baseID: String
            if lowered.hasSuffix(".widget") {
                baseID = String(bundleID.dropLast(".widget".count))
            } else {
                baseID = bundleID
            }
            candidateGroups.append("group.\(baseID)")
        }

        let defaultGroup = "group.com.seyitali.veritakip"
        if !candidateGroups.contains(defaultGroup) {
            candidateGroups.append(defaultGroup)
        }

        for group in candidateGroups {
            if let container = fm.containerURL(forSecurityApplicationGroupIdentifier: group) {
                let dir = container.appendingPathComponent("VeriTakipStore", isDirectory: true)
                try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
                return (dir, true)
            }
        }

        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fm.temporaryDirectory
        let fallback = base.appendingPathComponent("VeriTakipStore", isDirectory: true)
        try? fm.createDirectory(at: fallback, withIntermediateDirectories: true)
        return (fallback, false)
    }

    private static func loadFromDisk(url: URL) -> (db: PersistedUsageDatabase, modDate: Date?)? {
        guard let data = try? Data(contentsOf: url) else {
            return nil
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let decoded = try? decoder.decode(PersistedUsageDatabase.self, from: data) else {
            return nil
        }
        let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
        let modDate = attrs?[.modificationDate] as? Date
        return (decoded, modDate)
    }

    private func reloadIfDiskIsNewerLocked() {
        let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path)
        guard let diskModDate = attrs?[.modificationDate] as? Date else { return }
        if let known = lastKnownFileModDate, diskModDate <= known {
            return
        }
        if let loaded = Self.loadFromDisk(url: fileURL),
           loaded.db.lastUpdated > database.lastUpdated {
            database = loaded.db
            lastKnownFileModDate = loaded.modDate
        }
    }

    private func saveToDiskLocked(force: Bool) {
        guard force else { return }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(database) else { return }
        do {
            try data.write(to: fileURL, options: .atomic)
            lastDiskWriteTime = Date()
            unflushedDeltaBytes = 0
            let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path)
            lastKnownFileModDate = attrs?[.modificationDate] as? Date
        } catch {
            // Ignore transient I/O errors
        }
    }
}
