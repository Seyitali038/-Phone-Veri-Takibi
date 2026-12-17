import SwiftUI
import Charts

public enum AnalyticsRangeOption: String, CaseIterable, Identifiable {
    case sevenDays = "Son 7 Gün"
    case thirtyDays = "Son 30 Gün"

    public var id: String { rawValue }
    public var dayCount: Int {
        switch self {
        case .sevenDays: return 7
        case .thirtyDays: return 30
        }
    }
}

public enum AnalyticsSeriesMode: String, CaseIterable, Identifiable {
    case wifiAndCellular = "Wi-Fi + Hücresel"
    case wifiOnly = "Sadece Wi-Fi"
    case wifiDirection = "İndirme / Yükleme"

    public var id: String { rawValue }
}

private struct ChartBarPoint: Identifiable {
    let id: String
    let date: Date
    let series: String
    let value: Double
}

public struct AnalyticsTabView: View {
    @ObservedObject var viewModel: UsageDashboardViewModel
    @Environment(\.colorScheme) private var colorScheme

    @State private var selectedRange: AnalyticsRangeOption = .sevenDays
    @State private var seriesMode: AnalyticsSeriesMode = .wifiAndCellular
    @State private var selectedRawDate: Date?

    private var palette: ThemePalette {
        ThemePalette(colorScheme: colorScheme, preference: viewModel.themePreference)
    }

    private var records: [DailyUsageRecord] {
        selectedRange == .sevenDays ? viewModel.last7Days : viewModel.last30Days
    }

    private var selectedRecord: DailyUsageRecord? {
        guard let raw = selectedRawDate else { return nil }
        return records.min {
            abs($0.date.timeIntervalSince(raw)) < abs($1.date.timeIntervalSince(raw))
        }
    }

    public init(viewModel: UsageDashboardViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    rangeSelectorHeader
                    interactiveChartCard
                    forecastAndInsightsCard
                    wifiDirectionRatioCard
                    dailyHistoryListCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .background(palette.pageBackground.ignoresSafeArea())
            .navigationTitle("Analiz & Geçmiş")
            .onChange(of: selectedRange) { _, _ in
                selectedRawDate = nil
            }
        }
    }

    // MARK: - Controls

    private var rangeSelectorHeader: some View {
        VStack(spacing: 10) {
            Picker("Aralık", selection: $selectedRange) {
                ForEach(AnalyticsRangeOption.allCases) { option in
                    Text(option.rawValue).tag(option)
                }
            }
            .pickerStyle(.segmented)

            Picker("Görünüm", selection: $seriesMode) {
                ForEach(AnalyticsSeriesMode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)
        }
    }

    // MARK: - Interactive Swift Chart Card

    private var interactiveChartCard: some View {
        let activeRecords = records
        let maxDayBytes: UInt64 = {
            switch seriesMode {
            case .wifiAndCellular:
                return activeRecords.map { $0.combinedTotalBytes }.max() ?? 1024
            case .wifiOnly, .wifiDirection:
                return activeRecords.map { $0.wifiTotalBytes }.max() ?? 1024
            }
        }()
        let unitInfo = ByteFormatterHelper.bestChartUnit(forMaxBytes: max(maxDayBytes, 1024))
        let points = buildChartPoints(records: activeRecords, divisor: unitInfo.divisor)
        let styleScale = currentStyleScale

        let totalWiFiInWindow = activeRecords.reduce(UInt64(0)) { $0 &+ $1.wifiTotalBytes }
        let totalCellInWindow = activeRecords.reduce(UInt64(0)) { $0 &+ $1.cellularTotalBytes }

        return VStack(alignment: .leading, spacing: 14) {
            if let sel = selectedRecord {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(DatePeriodHelper.fullDayMonthWeekday(sel.date))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        HStack(spacing: 12) {
                            Text("Wi-Fi: \(ByteFormatterHelper.formatBytes(sel.wifiTotalBytes))")
                                .font(.subheadline.monospacedDigit().weight(.bold))
                                .foregroundStyle(ThemePalette.wifiBlue)
                            Text("Hücresel: \(ByteFormatterHelper.formatBytes(sel.cellularTotalBytes))")
                                .font(.footnote.monospacedDigit().weight(.semibold))
                                .foregroundStyle(ThemePalette.cellularGreen)
                        }
                        Text("↓ \(ByteFormatterHelper.formatBytes(sel.wifiRxBytes))  •  ↑ \(ByteFormatterHelper.formatBytes(sel.wifiTxBytes))")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        selectedRawDate = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(palette.secondaryCardBackground)
                )
            } else {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("\(selectedRange.rawValue) Toplamı")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                        Text(ByteFormatterHelper.formatBytes(totalWiFiInWindow))
                            .font(.title2.monospacedDigit().weight(.bold))
                            .foregroundStyle(ThemePalette.wifiBlue)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 3) {
                        Text("Yardımcı Hücresel")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text(ByteFormatterHelper.formatBytes(totalCellInWindow))
                            .font(.subheadline.monospacedDigit().weight(.semibold))
                            .foregroundStyle(ThemePalette.cellularGreen)
                    }
                }
            }

            Chart {
                ForEach(points) { pt in
                    BarMark(
                        x: .value("Tarih", pt.date, unit: .day),
                        y: .value("Kullanım", pt.value)
                    )
                    .foregroundStyle(by: .value("Kategori", pt.series))
                    .cornerRadius(selectedRange == .sevenDays ? 5 : 2)
                }

                if let sel = selectedRecord {
                    RuleMark(x: .value("Seçili", sel.date, unit: .day))
                        .foregroundStyle(Color.primary.opacity(0.35))
                        .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                }
            }
            .chartForegroundStyleScale(domain: styleScale.domain, range: styleScale.colors)
            .chartXSelection(value: $selectedRawDate)
            .chartXAxis {
                AxisMarks(values: .stride(by: .day, count: selectedRange == .sevenDays ? 1 : 5)) { value in
                    AxisGridLine()
                    AxisValueLabel {
                        if let d = value.as(Date.self) {
                            Text(selectedRange == .sevenDays ? DatePeriodHelper.dayNumber(d) : DatePeriodHelper.shortDayMonth(d))
                                .font(.caption2)
                        }
                    }
                }
            }
            .chartYAxis {
                AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { value in
                    AxisGridLine()
                    AxisValueLabel {
                        if let num = value.as(Double.self) {
                            Text("\(ByteFormatterHelper.formatNumber(num, maxDecimals: num < 1 ? 2 : 1)) \(unitInfo.unitLabel)")
                                .font(.caption2)
                        }
                    }
                }
            }
            .frame(height: 220)

            Text("Detaylarını görmek için grafikteki herhangi bir güne dokunun veya parmağınızı kaydırın.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .background(cardBackground)
    }

    private var currentStyleScale: (domain: [String], colors: [Color]) {
        switch seriesMode {
        case .wifiAndCellular:
            return (["Wi-Fi", "Hücresel"], [ThemePalette.wifiBlue, ThemePalette.cellularGreen])
        case .wifiOnly:
            return (["Wi-Fi"], [ThemePalette.wifiBlue])
        case .wifiDirection:
            return (["İndirme (↓)", "Yükleme (↑)"], [ThemePalette.wifiBlue, ThemePalette.wifiCyan])
        }
    }

    private func buildChartPoints(records: [DailyUsageRecord], divisor: Double) -> [ChartBarPoint] {
        var list: [ChartBarPoint] = []
        for rec in records {
            let dayDate = DatePeriodHelper.startOfDay(for: rec.date)
            switch seriesMode {
            case .wifiAndCellular:
                list.append(ChartBarPoint(
                    id: "\(rec.dayKey)-wifi",
                    date: dayDate,
                    series: "Wi-Fi",
                    value: Double(rec.wifiTotalBytes) / divisor
                ))
                list.append(ChartBarPoint(
                    id: "\(rec.dayKey)-cell",
                    date: dayDate,
                    series: "Hücresel",
                    value: Double(rec.cellularTotalBytes) / divisor
                ))
            case .wifiOnly:
                list.append(ChartBarPoint(
                    id: "\(rec.dayKey)-wifi",
                    date: dayDate,
                    series: "Wi-Fi",
                    value: Double(rec.wifiTotalBytes) / divisor
                ))
            case .wifiDirection:
                list.append(ChartBarPoint(
                    id: "\(rec.dayKey)-rx",
                    date: dayDate,
                    series: "İndirme (↓)",
                    value: Double(rec.wifiRxBytes) / divisor
                ))
                list.append(ChartBarPoint(
                    id: "\(rec.dayKey)-tx",
                    date: dayDate,
                    series: "Yükleme (↑)",
                    value: Double(rec.wifiTxBytes) / divisor
                ))
            }
        }
        return list
    }

    // MARK: - Forecast & Peak Insights Card

    private var forecastAndInsightsCard: some View {
        let period = viewModel.periodSummary
        let settings = viewModel.quotaSettings
        let peakRecord = records.max(by: { $0.wifiTotalBytes < $1.wifiTotalBytes })

        return VStack(alignment: .leading, spacing: 14) {
            Text("Tüketim Öngörüsü & İstatistikler")
                .font(.headline.weight(.bold))

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                statMetricTile(
                    icon: "calendar.day.timeline.left",
                    title: "Günlük Ortalama",
                    value: ByteFormatterHelper.formatBytes(period.dailyAverageWiFiBytes),
                    subtitle: "Aktif dönemde (\(period.daysElapsed) gün)",
                    accent: ThemePalette.wifiBlue
                )

                statMetricTile(
                    icon: "sparkles.tv",
                    title: "Ay Sonu Tahmini",
                    value: ByteFormatterHelper.formatBytes(period.projectedEndOfPeriodWiFiBytes),
                    subtitle: forecastComparisonSubtitle(period: period, settings: settings),
                    accent: forecastAccentColor(period: period, settings: settings)
                )

                statMetricTile(
                    icon: "flame.fill",
                    title: "En Yoğun Gün",
                    value: ByteFormatterHelper.formatBytes(peakRecord?.wifiTotalBytes ?? 0),
                    subtitle: (peakRecord?.wifiTotalBytes ?? 0) > 0
                        ? DatePeriodHelper.shortDayMonth(peakRecord?.date ?? Date())
                        : "Henüz veri yok",
                    accent: ThemePalette.warningAmber
                )

                statMetricTile(
                    icon: "hourglass",
                    title: "Dönem Sonuna",
                    value: "\(period.daysRemaining) Gün",
                    subtitle: DatePeriodHelper.shortDayMonth(period.endDate),
                    accent: .secondary
                )
            }
        }
        .padding(16)
        .background(cardBackground)
    }

    private func forecastComparisonSubtitle(period: PeriodUsageSummary, settings: QuotaSettings) -> String {
        guard settings.monthlyWiFiLimitEnabled else {
            return "\(period.totalDaysInPeriod) günlük mevcut hızla"
        }
        let limit = settings.monthlyWiFiLimitBytes
        let projected = period.projectedEndOfPeriodWiFiBytes
        if projected <= limit {
            return "Kotanın altında kalıyor"
        } else {
            let excess = projected - limit
            return "Kotayı ~\(ByteFormatterHelper.formatBytes(excess)) aşabilir"
        }
    }

    private func forecastAccentColor(period: PeriodUsageSummary, settings: QuotaSettings) -> Color {
        guard settings.monthlyWiFiLimitEnabled else {
            return ThemePalette.wifiCyan
        }
        return period.projectedEndOfPeriodWiFiBytes <= settings.monthlyWiFiLimitBytes
            ? ThemePalette.cellularGreen
            : ThemePalette.warningAmber
    }

    private func statMetricTile(icon: String, title: String, value: String, subtitle: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(accent)
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Text(value)
                .font(.headline.monospacedDigit().weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(palette.secondaryCardBackground)
        )
    }

    // MARK: - Wi-Fi Download / Upload Ratio Card

    private var wifiDirectionRatioCard: some View {
        let totalRx = records.reduce(UInt64(0)) { $0 &+ $1.wifiRxBytes }
        let totalTx = records.reduce(UInt64(0)) { $0 &+ $1.wifiTxBytes }
        let sum = totalRx &+ totalTx
        let rxRatio = sum > 0 ? Double(totalRx) / Double(sum) : 0.5
        let rxPct = sum > 0 ? Int((rxRatio * 100.0).rounded()) : 0
        let txPct = sum > 0 ? max(0, 100 - rxPct) : 0

        return VStack(alignment: .leading, spacing: 10) {
            Text("Wi-Fi İndirme / Yükleme Dağılımı (\(selectedRange.rawValue))")
                .font(.subheadline.weight(.bold))

            GeometryReader { geo in
                HStack(spacing: 3) {
                    Capsule()
                        .fill(ThemePalette.wifiBlue)
                        .frame(width: max(8, geo.size.width * rxRatio))
                    Capsule()
                        .fill(ThemePalette.wifiCyan)
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 10)

            HStack {
                Label("İndirme: \(ByteFormatterHelper.formatBytes(totalRx)) (%\(rxPct))", systemImage: "arrow.down.circle.fill")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(ThemePalette.wifiBlue)
                Spacer()
                Label("Yükleme: \(ByteFormatterHelper.formatBytes(totalTx)) (%\(txPct))", systemImage: "arrow.up.circle.fill")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(ThemePalette.wifiCyan)
            }
        }
        .padding(16)
        .background(cardBackground)
    }

    // MARK: - Daily Breakdown List

    private var dailyHistoryListCard: some View {
        let reversedDays = Array(records.reversed())

        return VStack(alignment: .leading, spacing: 12) {
            Text("Günlük Kayıtlar")
                .font(.headline.weight(.bold))

            ForEach(Array(reversedDays.enumerated()), id: \.element.id) { index, day in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(DatePeriodHelper.fullDayMonthWeekday(day.date))
                            .font(.subheadline.weight(.medium))
                        Text("↓ \(ByteFormatterHelper.formatBytes(day.wifiRxBytes)) • ↑ \(ByteFormatterHelper.formatBytes(day.wifiTxBytes))")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 2) {
                        Text(ByteFormatterHelper.formatBytes(day.wifiTotalBytes))
                            .font(.subheadline.monospacedDigit().weight(.bold))
                            .foregroundStyle(day.wifiTotalBytes > 0 ? ThemePalette.wifiBlue : .secondary)
                        if day.cellularTotalBytes > 0 {
                            Text("Hücresel: \(ByteFormatterHelper.formatBytes(day.cellularTotalBytes))")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(ThemePalette.cellularGreen)
                        }
                    }
                }
                .padding(.vertical, 4)

                if index < reversedDays.count - 1 {
                    Divider().opacity(0.4)
                }
            }
        }
        .padding(16)
        .background(cardBackground)
    }

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 20, style: .continuous)
            .fill(palette.cardBackground)
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(palette.cardBorder, lineWidth: 1)
            )
    }
}
