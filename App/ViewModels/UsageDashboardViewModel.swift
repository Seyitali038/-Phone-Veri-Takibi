import Foundation
import SwiftUI
import WidgetKit

@MainActor
public final class UsageDashboardViewModel: ObservableObject {
    @Published public private(set) var database: PersistedUsageDatabase
    @Published public private(set) var liveSpeed: LiveSpeedSnapshot = .zero
    @Published public private(set) var connectionKind: ActiveConnectionKind = .wifi
    @Published public var selectedTab: Int = 0

    private var timer: Timer?
    private var pathObserver: NetworkPathObserver?
    private var tickCounter: Int = 0

    public init() {
        let result = UsageStore.shared.pollAndRecord(forceFlush: true)
        self.database = result.database
        self.liveSpeed = result.speed
        setupNetworkPathObserver()
    }

    // MARK: - Computed Dashboard Properties

    public var todayRecord: DailyUsageRecord {
        UsageStore.todayRecord(in: database)
    }

    public var periodSummary: PeriodUsageSummary {
        UsageStore.activePeriodSummary(in: database)
    }

    public var last7Days: [DailyUsageRecord] {
        UsageStore.recentRecords(in: database, days: 7)
    }

    public var last30Days: [DailyUsageRecord] {
        UsageStore.recentRecords(in: database, days: 30)
    }

    public var themePreference: ThemePreference {
        database.themePreference
    }

    public var quotaSettings: QuotaSettings {
        database.quotaSettings
    }

    public var usesSharedAppGroup: Bool {
        UsageStore.shared.usesSharedAppGroupContainer
    }

    public var lastBootDate: Date {
        let boot = NetworkInterfaceReader.readBootTime()
        return Date(timeIntervalSince1970: boot)
    }

    public var systemUptimeText: String {
        let seconds = Int(max(0, Date().timeIntervalSince(lastBootDate)))
        let days = seconds / 86_400
        let hours = (seconds % 86_400) / 3_600
        let mins = (seconds % 3_600) / 60
        if days > 0 {
            return "\(days) gün \(hours) sa \(mins) dk"
        } else if hours > 0 {
            return "\(hours) saat \(mins) dk"
        } else {
            return "\(max(1, mins)) dakika"
        }
    }

    // MARK: - Live Lifecycle

    public func startLiveMonitoring() {
        let initial = UsageStore.shared.pollAndRecord(forceFlush: false)
        database = initial.database
        liveSpeed = initial.speed
        QuotaNotificationManager.shared.evaluateAndNotifyIfNeeded(db: database)

        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.performLiveTick()
            }
        }
    }

    public func stopLiveMonitoring() {
        timer?.invalidate()
        timer = nil
        let finalPoll = UsageStore.shared.pollAndRecord(forceFlush: true)
        database = finalPoll.database
        liveSpeed = .zero
        WidgetCenter.shared.reloadAllTimelines()
    }

    public func manualRefresh() {
        let res = UsageStore.shared.pollAndRecord(forceFlush: true)
        database = res.database
        liveSpeed = res.speed
        QuotaNotificationManager.shared.evaluateAndNotifyIfNeeded(db: database)
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func performLiveTick() {
        let res = UsageStore.shared.pollAndRecord(forceFlush: false)
        database = res.database
        liveSpeed = res.speed

        tickCounter += 1
        if tickCounter % 10 == 0 {
            QuotaNotificationManager.shared.evaluateAndNotifyIfNeeded(db: database)
        }
    }

    private func setupNetworkPathObserver() {
        let observer = NetworkPathObserver()
        observer.onChange = { [weak self] kind in
            self?.connectionKind = kind
        }
        observer.start()
        self.pathObserver = observer
    }

    // MARK: - User Actions & Settings

    public func setTheme(_ preference: ThemePreference) {
        database = UsageStore.shared.updateThemePreference(preference)
    }

    public func updateQuota(_ block: (inout QuotaSettings) -> Void) {
        database = UsageStore.shared.updateQuotaSettings(block)
        if database.quotaSettings.notificationsEnabled &&
            (database.quotaSettings.monthlyWiFiLimitEnabled ||
             database.quotaSettings.dailyWiFiLimitEnabled ||
             database.quotaSettings.monthlyCellularLimitEnabled) {
            QuotaNotificationManager.shared.requestAuthorizationIfNeeded()
        }
        QuotaNotificationManager.shared.evaluateAndNotifyIfNeeded(db: database)
        WidgetCenter.shared.reloadAllTimelines()
    }

    public func resetTodayUsage() {
        database = UsageStore.shared.resetToday()
        liveSpeed = .zero
        WidgetCenter.shared.reloadAllTimelines()
    }

    public func resetAllUsage() {
        database = UsageStore.shared.resetAllHistory()
        liveSpeed = .zero
        WidgetCenter.shared.reloadAllTimelines()
    }

    public func generateCSVExportURL() -> URL? {
        let csv = UsageStore.shared.exportCSV()
        let fileName = "VeriTakip_Gecmis_\(DatePeriodHelper.dayKey(for: Date())).csv"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        do {
            try csv.data(using: .utf8)?.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }
}
