import WidgetKit
import SwiftUI
import UIKit

struct VeriTakipWidgetEntry: TimelineEntry {
    let date: Date
    let todayWiFiBytes: UInt64
    let todayWiFiRxBytes: UInt64
    let todayWiFiTxBytes: UInt64
    let todayCellularBytes: UInt64
    let monthlyWiFiBytes: UInt64
    let monthlyCellularBytes: UInt64
    let monthlyQuotaBytes: UInt64?
    let last7DaysWiFi: [UInt64]
}

struct VeriTakipTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> VeriTakipWidgetEntry {
        VeriTakipWidgetEntry(
            date: Date(),
            todayWiFiBytes: 1_480_000_000,
            todayWiFiRxBytes: 1_320_000_000,
            todayWiFiTxBytes: 160_000_000,
            todayCellularBytes: 145_000_000,
            monthlyWiFiBytes: 42_600_000_000,
            monthlyCellularBytes: 3_100_000_000,
            monthlyQuotaBytes: 150_000_000_000,
            last7DaysWiFi: [900, 1400, 2100, 1100, 1750, 2400, 1480]
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (VeriTakipWidgetEntry) -> Void) {
        completion(loadCurrentEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<VeriTakipWidgetEntry>) -> Void) {
        let now = Date()
        let entry = loadCurrentEntry(now: now)

        let twentyMinutesLater = now.addingTimeInterval(20 * 60)
        let nextMidnight = DatePeriodHelper.addDays(1, to: DatePeriodHelper.startOfDay(for: now))
            .addingTimeInterval(3)
        let nextRefresh = min(twentyMinutesLater, nextMidnight)

        let timeline = Timeline(entries: [entry], policy: .after(nextRefresh))
        completion(timeline)
    }

    private func loadCurrentEntry(now: Date = Date()) -> VeriTakipWidgetEntry {
        let poll = UsageStore.shared.pollAndRecord(now: now, forceFlush: true)
        let db = poll.database
        let today = UsageStore.todayRecord(in: db, now: now)
        let period = UsageStore.activePeriodSummary(in: db, now: now)
        let sevenDays = UsageStore.recentRecords(in: db, days: 7, endingAt: now)

        let quotaBytes: UInt64? = db.quotaSettings.monthlyWiFiLimitEnabled
            ? db.quotaSettings.monthlyWiFiLimitBytes
            : nil

        return VeriTakipWidgetEntry(
            date: now,
            todayWiFiBytes: today.wifiTotalBytes,
            todayWiFiRxBytes: today.wifiRxBytes,
            todayWiFiTxBytes: today.wifiTxBytes,
            todayCellularBytes: today.cellularTotalBytes,
            monthlyWiFiBytes: period.wifiTotalBytes,
            monthlyCellularBytes: period.cellularTotalBytes,
            monthlyQuotaBytes: quotaBytes,
            last7DaysWiFi: sevenDays.map { $0.wifiTotalBytes }
        )
    }
}

struct VeriTakipWidgetEntryView: View {
    var entry: VeriTakipWidgetEntry
    @Environment(\.widgetFamily) private var family

    private let wifiBlue = Color(red: 0.04, green: 0.52, blue: 1.00)
    private let cellGreen = Color(red: 0.19, green: 0.82, blue: 0.35)

    var body: some View {
        switch family {
        case .systemSmall:
            smallWidgetView
        case .systemMedium:
            mediumWidgetView
        case .accessoryRectangular:
            lockScreenWidgetView
        default:
            smallWidgetView
        }
    }

    // MARK: - Small Home Screen Widget

    private var smallWidgetView: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Image(systemName: "wifi")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(wifiBlue)
                Text("Bugün Wi-Fi")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(wifiBlue)
                Spacer()
            }

            Text(ByteFormatterHelper.formatBytes(entry.todayWiFiBytes))
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            Text("↓ \(ByteFormatterHelper.formatBytes(entry.todayWiFiRxBytes))")
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Spacer(minLength: 2)

            if let quota = entry.monthlyQuotaBytes, quota > 0 {
                let ratio = min(max(Double(entry.monthlyWiFiBytes) / Double(quota), 0), 1.0)
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text("Bu Ay")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("%\(Int((ratio * 100).rounded()))")
                            .font(.system(size: 10, weight: .bold).monospacedDigit())
                            .foregroundStyle(wifiBlue)
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.primary.opacity(0.12))
                            Capsule()
                                .fill(wifiBlue)
                                .frame(width: max(4, geo.size.width * ratio))
                        }
                    }
                    .frame(height: 5)
                }
            } else {
                HStack {
                    Text("Aylık:")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(ByteFormatterHelper.formatBytes(entry.monthlyWiFiBytes))
                        .font(.caption2.monospacedDigit().weight(.semibold))
                }
            }
        }
        .containerBackground(for: .widget) {
            Color(UIColor.secondarySystemBackground)
        }
    }

    // MARK: - Medium Home Screen Widget

    private var mediumWidgetView: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 5) {
                    Image(systemName: "wifi")
                        .font(.caption.weight(.bold))
                    Text("Wi-Fi Kullanımı")
                        .font(.caption.weight(.bold))
                }
                .foregroundStyle(wifiBlue)

                Text(ByteFormatterHelper.formatBytes(entry.todayWiFiBytes))
                    .font(.system(size: 25, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                Text("Bugün  •  ↓ \(ByteFormatterHelper.formatBytes(entry.todayWiFiRxBytes))")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Spacer(minLength: 2)

                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Bu Ay Wi-Fi")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                        Text(ByteFormatterHelper.formatBytes(entry.monthlyWiFiBytes))
                            .font(.caption.monospacedDigit().weight(.bold))
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 1) {
                        Text("Hücresel")
                            .font(.system(size: 10))
                            .foregroundStyle(cellGreen)
                        Text(ByteFormatterHelper.formatBytes(entry.todayCellularBytes))
                            .font(.caption.monospacedDigit().weight(.semibold))
                    }
                }
            }

            Divider().opacity(0.4)

            // Mini 7-day bar visualization
            VStack(alignment: .leading, spacing: 8) {
                Text("Son 7 Gün")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)

                let maxVal = max(entry.last7DaysWiFi.max() ?? 1, 1)
                HStack(alignment: .bottom, spacing: 6) {
                    ForEach(Array(entry.last7DaysWiFi.enumerated()), id: \.offset) { idx, val in
                        let heightRatio = max(0.08, Double(val) / Double(maxVal))
                        let isToday = idx == entry.last7DaysWiFi.count - 1
                        VStack(spacing: 3) {
                            Spacer(minLength: 0)
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(isToday ? wifiBlue : wifiBlue.opacity(0.40))
                                .frame(width: 10, height: CGFloat(heightRatio * 68.0))
                        }
                    }
                }
                .frame(maxHeight: .infinity)
            }
            .frame(width: 112)
        }
        .containerBackground(for: .widget) {
            Color(UIColor.secondarySystemBackground)
        }
    }

    // MARK: - Lock Screen Widget

    private var lockScreenWidgetView: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: "wifi")
                    .font(.caption2.weight(.bold))
                Text("Veri Takip • Bugün")
                    .font(.caption2.weight(.semibold))
            }
            Text("Wi-Fi: \(ByteFormatterHelper.formatBytes(entry.todayWiFiBytes))")
                .font(.headline.monospacedDigit().weight(.bold))
            Text("Aylık: \(ByteFormatterHelper.formatBytes(entry.monthlyWiFiBytes))")
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .containerBackground(for: .widget) {
            Color.clear
        }
    }
}

@main
struct VeriTakipWidget: Widget {
    let kind: String = "VeriTakipWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: VeriTakipTimelineProvider()) { entry in
            VeriTakipWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Veri Takip")
        .description("Bugünkü ve aylık Wi-Fi veri kullanımınızı ana ekrandan takip edin.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}
