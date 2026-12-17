import Foundation

public enum ThemePreference: String, Codable, CaseIterable, Identifiable, Sendable {
    case system
    case light
    case dark
    case oledBlack

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .system:
            return "Sistem (Otomatik)"
        case .light:
            return "Açık Tema"
        case .dark:
            return "Koyu Tema"
        case .oledBlack:
            return "Saf Siyah (OLED)"
        }
    }

    public var subtitle: String {
        switch self {
        case .system:
            return "iPhone'un gündüz/gece ayarına uyar"
        case .light:
            return "Her zaman aydınlık görünüm"
        case .dark:
            return "Standart iOS koyu gri kart görünümü"
        case .oledBlack:
            return "Tam siyah arka plan ve yüksek kontrast"
        }
    }
}

public struct RawInterfaceBytes: Codable, Equatable, Sendable {
    public var rx: UInt32
    public var tx: UInt32

    public init(rx: UInt32, tx: UInt32) {
        self.rx = rx
        self.tx = tx
    }
}

public struct HardwareNetworkSnapshot: Codable, Equatable, Sendable {
    public var timestamp: Date
    public var bootTime: TimeInterval
    public var interfaces: [String: RawInterfaceBytes]

    public init(timestamp: Date, bootTime: TimeInterval, interfaces: [String: RawInterfaceBytes]) {
        self.timestamp = timestamp
        self.bootTime = bootTime
        self.interfaces = interfaces
    }

    public var totalWiFiRx: UInt64 {
        UInt64(interfaces["en0"]?.rx ?? 0)
    }

    public var totalWiFiTx: UInt64 {
        UInt64(interfaces["en0"]?.tx ?? 0)
    }

    public var totalCellularRx: UInt64 {
        interfaces
            .filter { $0.key.hasPrefix("pdp_ip") }
            .reduce(0) { $0 + UInt64($1.value.rx) }
    }

    public var totalCellularTx: UInt64 {
        interfaces
            .filter { $0.key.hasPrefix("pdp_ip") }
            .reduce(0) { $0 + UInt64($1.value.tx) }
    }
}

public struct DailyUsageRecord: Codable, Equatable, Identifiable, Sendable {
    public var dayKey: String
    public var wifiRxBytes: UInt64
    public var wifiTxBytes: UInt64
    public var cellularRxBytes: UInt64
    public var cellularTxBytes: UInt64

    public var id: String { dayKey }

    public init(
        dayKey: String,
        wifiRxBytes: UInt64 = 0,
        wifiTxBytes: UInt64 = 0,
        cellularRxBytes: UInt64 = 0,
        cellularTxBytes: UInt64 = 0
    ) {
        self.dayKey = dayKey
        self.wifiRxBytes = wifiRxBytes
        self.wifiTxBytes = wifiTxBytes
        self.cellularRxBytes = cellularRxBytes
        self.cellularTxBytes = cellularTxBytes
    }

    public var wifiTotalBytes: UInt64 {
        wifiRxBytes &+ wifiTxBytes
    }

    public var cellularTotalBytes: UInt64 {
        cellularRxBytes &+ cellularTxBytes
    }

    public var combinedTotalBytes: UInt64 {
        wifiTotalBytes &+ cellularTotalBytes
    }

    public var date: Date {
        DatePeriodHelper.date(fromDayKey: dayKey) ?? Date()
    }
}

public struct QuotaSettings: Codable, Equatable, Sendable {
    public var billingCycleStartDay: Int
    public var monthlyWiFiLimitEnabled: Bool
    public var monthlyWiFiLimitGB: Double
    public var dailyWiFiLimitEnabled: Bool
    public var dailyWiFiLimitGB: Double
    public var monthlyCellularLimitEnabled: Bool
    public var monthlyCellularLimitGB: Double
    public var notificationsEnabled: Bool
    public var warnAtPercent: Int
    public var manualWiFiOffsetBytes: UInt64
    public var manualCellularOffsetBytes: UInt64
    public var calibrationPeriodKey: String?

    public init(
        billingCycleStartDay: Int = 1,
        monthlyWiFiLimitEnabled: Bool = false,
        monthlyWiFiLimitGB: Double = 150.0,
        dailyWiFiLimitEnabled: Bool = false,
        dailyWiFiLimitGB: Double = 5.0,
        monthlyCellularLimitEnabled: Bool = false,
        monthlyCellularLimitGB: Double = 20.0,
        notificationsEnabled: Bool = true,
        warnAtPercent: Int = 80,
        manualWiFiOffsetBytes: UInt64 = 0,
        manualCellularOffsetBytes: UInt64 = 0,
        calibrationPeriodKey: String? = nil
    ) {
        self.billingCycleStartDay = min(max(billingCycleStartDay, 1), 28)
        self.monthlyWiFiLimitEnabled = monthlyWiFiLimitEnabled
        self.monthlyWiFiLimitGB = max(monthlyWiFiLimitGB, 0.1)
        self.dailyWiFiLimitEnabled = dailyWiFiLimitEnabled
        self.dailyWiFiLimitGB = max(dailyWiFiLimitGB, 0.1)
        self.monthlyCellularLimitEnabled = monthlyCellularLimitEnabled
        self.monthlyCellularLimitGB = max(monthlyCellularLimitGB, 0.1)
        self.notificationsEnabled = notificationsEnabled
        self.warnAtPercent = min(max(warnAtPercent, 50), 95)
        self.manualWiFiOffsetBytes = manualWiFiOffsetBytes
        self.manualCellularOffsetBytes = manualCellularOffsetBytes
        self.calibrationPeriodKey = calibrationPeriodKey
    }

    public var monthlyWiFiLimitBytes: UInt64 {
        UInt64(max(monthlyWiFiLimitGB, 0.1) * 1_073_741_824.0)
    }

    public var dailyWiFiLimitBytes: UInt64 {
        UInt64(max(dailyWiFiLimitGB, 0.1) * 1_073_741_824.0)
    }

    public var monthlyCellularLimitBytes: UInt64 {
        UInt64(max(monthlyCellularLimitGB, 0.1) * 1_073_741_824.0)
    }
}

public struct LiveSpeedSnapshot: Equatable, Sendable {
    public var wifiDownloadBps: Double
    public var wifiUploadBps: Double
    public var cellularDownloadBps: Double
    public var cellularUploadBps: Double

    public init(
        wifiDownloadBps: Double = 0,
        wifiUploadBps: Double = 0,
        cellularDownloadBps: Double = 0,
        cellularUploadBps: Double = 0
    ) {
        self.wifiDownloadBps = max(0, wifiDownloadBps)
        self.wifiUploadBps = max(0, wifiUploadBps)
        self.cellularDownloadBps = max(0, cellularDownloadBps)
        self.cellularUploadBps = max(0, cellularUploadBps)
    }

    public static let zero = LiveSpeedSnapshot()

    public var wifiTotalBps: Double {
        wifiDownloadBps + wifiUploadBps
    }

    public var cellularTotalBps: Double {
        cellularDownloadBps + cellularUploadBps
    }
}

public struct PeriodUsageSummary: Equatable, Sendable {
    public var startDate: Date
    public var endDate: Date
    public var periodKey: String
    public var daysElapsed: Int
    public var totalDaysInPeriod: Int
    public var wifiRxBytes: UInt64
    public var wifiTxBytes: UInt64
    public var wifiOffsetBytes: UInt64
    public var cellularRxBytes: UInt64
    public var cellularTxBytes: UInt64
    public var cellularOffsetBytes: UInt64

    public var daysRemaining: Int {
        max(0, totalDaysInPeriod - daysElapsed)
    }

    public var wifiMeasuredBytes: UInt64 {
        wifiRxBytes &+ wifiTxBytes
    }

    public var wifiTotalBytes: UInt64 {
        wifiMeasuredBytes &+ wifiOffsetBytes
    }

    public var cellularMeasuredBytes: UInt64 {
        cellularRxBytes &+ cellularTxBytes
    }

    public var cellularTotalBytes: UInt64 {
        cellularMeasuredBytes &+ cellularOffsetBytes
    }

    public var dailyAverageWiFiBytes: UInt64 {
        let divisor = UInt64(max(daysElapsed, 1))
        return wifiTotalBytes / divisor
    }

    public var projectedEndOfPeriodWiFiBytes: UInt64 {
        let avg = Double(wifiTotalBytes) / Double(max(daysElapsed, 1))
        return UInt64(avg * Double(max(totalDaysInPeriod, 1)))
    }
}

public struct PersistedUsageDatabase: Codable, Sendable {
    public var schemaVersion: Int
    public var installDate: Date
    public var lastUpdated: Date
    public var lastHardwareSnapshot: HardwareNetworkSnapshot?
    public var dailyRecords: [String: DailyUsageRecord]
    public var quotaSettings: QuotaSettings
    public var themePreference: ThemePreference
    public var sentNotificationKeys: [String]

    public init(
        schemaVersion: Int = 1,
        installDate: Date = Date(),
        lastUpdated: Date = Date(),
        lastHardwareSnapshot: HardwareNetworkSnapshot? = nil,
        dailyRecords: [String: DailyUsageRecord] = [:],
        quotaSettings: QuotaSettings = QuotaSettings(),
        themePreference: ThemePreference = .system,
        sentNotificationKeys: [String] = []
    ) {
        self.schemaVersion = schemaVersion
        self.installDate = installDate
        self.lastUpdated = lastUpdated
        self.lastHardwareSnapshot = lastHardwareSnapshot
        self.dailyRecords = dailyRecords
        self.quotaSettings = quotaSettings
        self.themePreference = themePreference
        self.sentNotificationKeys = sentNotificationKeys
    }
}
