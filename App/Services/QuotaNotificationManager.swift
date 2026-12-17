import Foundation
import UserNotifications

public final class QuotaNotificationManager {
    public static let shared = QuotaNotificationManager()

    private init() {}

    public func requestAuthorizationIfNeeded() {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            guard settings.authorizationStatus == .notDetermined else { return }
            center.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
        }
    }

    public func evaluateAndNotifyIfNeeded(db: PersistedUsageDatabase, now: Date = Date()) {
        let settings = db.quotaSettings
        guard settings.notificationsEnabled else { return }

        let today = UsageStore.todayRecord(in: db, now: now)
        let period = UsageStore.activePeriodSummary(in: db, now: now)
        let warnRatio = Double(settings.warnAtPercent) / 100.0

        // 1. Monthly Wi-Fi Quota
        if settings.monthlyWiFiLimitEnabled {
            let limit = settings.monthlyWiFiLimitBytes
            let used = period.wifiTotalBytes
            checkThreshold(
                used: used,
                limit: limit,
                warnRatio: warnRatio,
                warnPercent: settings.warnAtPercent,
                scopeTag: "wifi-monthly-\(period.periodKey)",
                titlePrefix: "Aylık Wi-Fi Kotası",
                limitLabel: ByteFormatterHelper.formatGB(settings.monthlyWiFiLimitGB),
                sentKeys: db.sentNotificationKeys
            )
        }

        // 2. Daily Wi-Fi Quota
        if settings.dailyWiFiLimitEnabled {
            let limit = settings.dailyWiFiLimitBytes
            let used = today.wifiTotalBytes
            checkThreshold(
                used: used,
                limit: limit,
                warnRatio: warnRatio,
                warnPercent: settings.warnAtPercent,
                scopeTag: "wifi-daily-\(today.dayKey)",
                titlePrefix: "Günlük Wi-Fi Kotası",
                limitLabel: ByteFormatterHelper.formatGB(settings.dailyWiFiLimitGB),
                sentKeys: db.sentNotificationKeys
            )
        }

        // 3. Monthly Cellular Quota
        if settings.monthlyCellularLimitEnabled {
            let limit = settings.monthlyCellularLimitBytes
            let used = period.cellularTotalBytes
            checkThreshold(
                used: used,
                limit: limit,
                warnRatio: warnRatio,
                warnPercent: settings.warnAtPercent,
                scopeTag: "cell-monthly-\(period.periodKey)",
                titlePrefix: "Aylık Hücresel Kota",
                limitLabel: ByteFormatterHelper.formatGB(settings.monthlyCellularLimitGB),
                sentKeys: db.sentNotificationKeys
            )
        }
    }

    private func checkThreshold(
        used: UInt64,
        limit: UInt64,
        warnRatio: Double,
        warnPercent: Int,
        scopeTag: String,
        titlePrefix: String,
        limitLabel: String,
        sentKeys: [String]
    ) {
        guard limit > 0 else { return }
        let ratio = Double(used) / Double(limit)
        let usedLabel = ByteFormatterHelper.formatBytes(used)

        let fullKey = "\(scopeTag)-100"
        let warnKey = "\(scopeTag)-\(warnPercent)"

        if ratio >= 1.0 && !sentKeys.contains(fullKey) {
            UsageStore.shared.markNotificationSent(fullKey)
            UsageStore.shared.markNotificationSent(warnKey)
            scheduleLocalNotification(
                identifier: fullKey,
                title: "\(titlePrefix) Doldu (%100)",
                body: "Belirlediğiniz \(limitLabel) sınırına ulaştınız. Mevcut kullanım: \(usedLabel)."
            )
        } else if ratio >= warnRatio && !sentKeys.contains(warnKey) {
            UsageStore.shared.markNotificationSent(warnKey)
            let currentPct = Int(min(99, ratio * 100.0))
            scheduleLocalNotification(
                identifier: warnKey,
                title: "\(titlePrefix) Uyarısı (%\(currentPct))",
                body: "\(limitLabel) hedefinizin %\(warnPercent) eşiği geçildi. Mevcut kullanım: \(usedLabel)."
            )
        }
    }

    private func scheduleLocalNotification(identifier: String, title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: identifier,
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }
}
