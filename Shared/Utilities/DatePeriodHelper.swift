import Foundation

public enum DatePeriodHelper {
    public static let trLocale = Locale(identifier: "tr_TR")

    private static var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.locale = trLocale
        cal.timeZone = .current
        cal.firstWeekday = 2 // Pazartesi
        return cal
    }

    public static func dayKey(for date: Date) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let y = comps.year ?? 2026
        let m = comps.month ?? 1
        let d = comps.day ?? 1
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    public static func date(fromDayKey key: String) -> Date? {
        let parts = key.split(separator: "-")
        guard parts.count == 3,
              let y = Int(parts[0]),
              let m = Int(parts[1]),
              let d = Int(parts[2]) else {
            return nil
        }
        var comps = DateComponents()
        comps.year = y
        comps.month = m
        comps.day = d
        return calendar.date(from: comps)
    }

    public static func startOfDay(for date: Date) -> Date {
        calendar.startOfDay(for: date)
    }

    public static func addDays(_ days: Int, to date: Date) -> Date {
        calendar.date(byAdding: .day, value: days, to: date) ?? date
    }

    /// Computes active billing/tracking period [startDate, endDate] inclusive of days.
    public static func currentBillingPeriod(referenceDate: Date = Date(), startDay: Int) -> (start: Date, end: Date, periodKey: String, elapsedDays: Int, totalDays: Int) {
        let clampedDay = min(max(startDay, 1), 28)
        let cal = calendar
        let todayStart = cal.startOfDay(for: referenceDate)
        let comps = cal.dateComponents([.year, .month, .day], from: todayStart)
        let currentDay = comps.day ?? 1

        var startComps = DateComponents()
        startComps.year = comps.year
        startComps.month = comps.month
        startComps.day = clampedDay

        var periodStart = cal.date(from: startComps) ?? todayStart
        if currentDay < clampedDay {
            periodStart = cal.date(byAdding: .month, value: -1, to: periodStart) ?? periodStart
        }

        let nextPeriodStart = cal.date(byAdding: .month, value: 1, to: periodStart) ?? periodStart
        let periodEnd = cal.date(byAdding: .day, value: -1, to: nextPeriodStart) ?? todayStart

        let totalDays = max(1, (cal.dateComponents([.day], from: periodStart, to: nextPeriodStart).day ?? 30))
        let elapsed = max(1, min(totalDays, (cal.dateComponents([.day], from: periodStart, to: todayStart).day ?? 0) + 1))

        return (
            start: periodStart,
            end: periodEnd,
            periodKey: dayKey(for: periodStart),
            elapsedDays: elapsed,
            totalDays: totalDays
        )
    }

    public static func shortDayMonth(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = trLocale
        formatter.dateFormat = "d MMM"
        return formatter.string(from: date)
    }

    public static func fullDayMonthWeekday(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = trLocale
        formatter.dateFormat = "d MMMM, EEEE"
        return formatter.string(from: date)
    }

    public static func dayNumber(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = trLocale
        formatter.dateFormat = "d"
        return formatter.string(from: date)
    }

    public static func periodRangeText(start: Date, end: Date) -> String {
        "\(shortDayMonth(start)) – \(shortDayMonth(end))"
    }
}
