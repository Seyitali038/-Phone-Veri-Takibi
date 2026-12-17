import SwiftUI
import Charts

public struct OverviewTabView: View {
    @ObservedObject var viewModel: UsageDashboardViewModel
    @Environment(\.colorScheme) private var colorScheme

    private var palette: ThemePalette {
        ThemePalette(colorScheme: colorScheme, preference: viewModel.themePreference)
    }

    public init(viewModel: UsageDashboardViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    connectionStatusBanner
                    todayCard
                    monthlyPeriodCard
                    lastSevenDaysQuickCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .background(palette.pageBackground.ignoresSafeArea())
            .navigationTitle("Veri kullanımı")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        viewModel.manualRefresh()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 15, weight: .semibold))
                    }
                    .accessibilityLabel("Yenile")
                }
            }
            .refreshable {
                viewModel.manualRefresh()
            }
        }
    }

    // MARK: - Connection Status Pill

    private var connectionStatusBanner: some View {
        let activeBps = viewModel.connectionKind == .cellular
            ? viewModel.liveSpeed.cellularTotalBps
            : viewModel.liveSpeed.wifiTotalBps

        let badgeColor: Color = {
            switch viewModel.connectionKind {
            case .wifi:
                return ThemePalette.wifiBlue
            case .cellular:
                return ThemePalette.cellularGreen
            case .other:
                return .secondary
            case .offline:
                return ThemePalette.warningAmber
            }
        }()

        return HStack(spacing: 10) {
            HStack(spacing: 6) {
                Circle()
                    .fill(badgeColor)
                    .frame(width: 8, height: 8)
                Image(systemName: viewModel.connectionKind.systemImage)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(badgeColor)
                Text(viewModel.connectionKind.label)
                    .font(.subheadline.weight(.semibold))
            }

            Spacer()

            HStack(spacing: 5) {
                Image(systemName: "bolt.horizontal.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(activeBps >= 256 ? badgeColor : .secondary)
                Text(ByteFormatterHelper.formatSpeed(activeBps))
                    .font(.subheadline.monospacedDigit().weight(.medium))
                    .foregroundStyle(activeBps >= 256 ? .primary : .secondary)
                    .contentTransition(.numericText())
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(palette.cardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(palette.cardBorder, lineWidth: 1)
                )
        )
    }

    // MARK: - Today Card (Wi-Fi Primary, Cellular Secondary)

    private var todayCard: some View {
        let today = viewModel.todayRecord
        let settings = viewModel.quotaSettings

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Bugün")
                    .font(.headline.weight(.bold))
                Spacer()
                Text(DatePeriodHelper.shortDayMonth(Date()))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
            }

            // Primary Wi-Fi Hero Card
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            Image(systemName: "wifi")
                                .font(.system(size: 14, weight: .bold))
                            Text("Wi-Fi")
                                .font(.subheadline.weight(.bold))
                        }
                        .foregroundStyle(ThemePalette.wifiBlue)

                        Text(ByteFormatterHelper.formatBytes(today.wifiTotalBytes))
                            .font(.system(size: 30, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText())

                        Text(ByteFormatterHelper.formatSpeed(viewModel.liveSpeed.wifiTotalBps))
                            .font(.footnote.monospacedDigit().weight(.medium))
                            .foregroundStyle(.secondary)
                            .contentTransition(.numericText())
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 6) {
                        directionPill(
                            arrow: "arrow.down",
                            title: "İndirme",
                            bytes: today.wifiRxBytes,
                            speed: viewModel.liveSpeed.wifiDownloadBps,
                            accent: ThemePalette.wifiBlue
                        )
                        directionPill(
                            arrow: "arrow.up",
                            title: "Yükleme",
                            bytes: today.wifiTxBytes,
                            speed: viewModel.liveSpeed.wifiUploadBps,
                            accent: ThemePalette.wifiCyan
                        )
                    }
                }

                if settings.dailyWiFiLimitEnabled {
                    let limit = settings.dailyWiFiLimitBytes
                    let ratio = limit > 0 ? Double(today.wifiTotalBytes) / Double(limit) : 0
                    quotaProgressRow(
                        title: "Günlük Wi-Fi Hedefi",
                        usedBytes: today.wifiTotalBytes,
                        limitBytes: limit,
                        limitText: ByteFormatterHelper.formatGB(settings.dailyWiFiLimitGB),
                        ratio: ratio,
                        warnPercent: settings.warnAtPercent
                    )
                }
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(palette.wifiCardSurface)
            )

            // Secondary Helper Cellular Box
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Image(systemName: "antenna.radiowaves.left.and.right")
                            .font(.system(size: 12, weight: .semibold))
                        Text("Hücresel")
                            .font(.footnote.weight(.bold))
                    }
                    .foregroundStyle(ThemePalette.cellularGreen)

                    Text(ByteFormatterHelper.formatBytes(today.cellularTotalBytes))
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())

                    Text(ByteFormatterHelper.formatSpeed(viewModel.liveSpeed.cellularTotalBps))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.down")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(ThemePalette.cellularGreen)
                        Text(ByteFormatterHelper.formatBytes(today.cellularRxBytes))
                            .font(.caption.monospacedDigit().weight(.medium))
                    }
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.up")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(ThemePalette.cellularGreen.opacity(0.8))
                        Text(ByteFormatterHelper.formatBytes(today.cellularTxBytes))
                            .font(.caption.monospacedDigit().weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(palette.cellularCardSurface)
            )
        }
        .padding(16)
        .background(cardContainerBackground)
    }

    private func directionPill(arrow: String, title: String, bytes: UInt64, speed: Double, accent: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: arrow)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(accent)
            VStack(alignment: .trailing, spacing: 1) {
                Text(ByteFormatterHelper.formatBytes(bytes))
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .contentTransition(.numericText())
                if speed >= 256 {
                    Text(ByteFormatterHelper.formatSpeed(speed))
                        .font(.system(size: 10).monospacedDigit())
                        .foregroundStyle(accent)
                } else {
                    Text(title)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(palette.cardBackground.opacity(0.65))
        )
    }

    // MARK: - Monthly / Active Period Card

    private var monthlyPeriodCard: some View {
        let period = viewModel.periodSummary
        let settings = viewModel.quotaSettings

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Aylık kullanım")
                    .font(.headline.weight(.bold))
                Spacer()
                Text("\(DatePeriodHelper.periodRangeText(start: period.startDate, end: period.endDate))")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 12) {
                HStack {
                    Label {
                        Text("Wi-Fi")
                            .font(.body.weight(.semibold))
                    } icon: {
                        Image(systemName: "wifi")
                            .foregroundStyle(ThemePalette.wifiBlue)
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 2) {
                        Text(ByteFormatterHelper.formatBytes(period.wifiTotalBytes))
                            .font(.title3.monospacedDigit().weight(.bold))
                            .contentTransition(.numericText())
                        Text("↓ \(ByteFormatterHelper.formatBytes(period.wifiRxBytes))  •  ↑ \(ByteFormatterHelper.formatBytes(period.wifiTxBytes))")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }

                if settings.monthlyWiFiLimitEnabled {
                    let limit = settings.monthlyWiFiLimitBytes
                    let ratio = limit > 0 ? Double(period.wifiTotalBytes) / Double(limit) : 0
                    quotaProgressRow(
                        title: "Aylık Wi-Fi Kotası (\(period.daysRemaining) gün kaldı)",
                        usedBytes: period.wifiTotalBytes,
                        limitBytes: limit,
                        limitText: ByteFormatterHelper.formatGB(settings.monthlyWiFiLimitGB),
                        ratio: ratio,
                        warnPercent: settings.warnAtPercent
                    )
                }

                Divider()
                    .opacity(0.5)

                HStack {
                    Label {
                        Text("Hücresel")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                    } icon: {
                        Image(systemName: "antenna.radiowaves.left.and.right")
                            .font(.subheadline)
                            .foregroundStyle(ThemePalette.cellularGreen)
                    }

                    Spacer()

                    Text(ByteFormatterHelper.formatBytes(period.cellularTotalBytes))
                        .font(.body.monospacedDigit().weight(.semibold))
                        .contentTransition(.numericText())
                }

                if settings.monthlyCellularLimitEnabled {
                    let limit = settings.monthlyCellularLimitBytes
                    let ratio = limit > 0 ? Double(period.cellularTotalBytes) / Double(limit) : 0
                    quotaProgressRow(
                        title: "Aylık Hücresel Kota",
                        usedBytes: period.cellularTotalBytes,
                        limitBytes: limit,
                        limitText: ByteFormatterHelper.formatGB(settings.monthlyCellularLimitGB),
                        ratio: ratio,
                        warnPercent: settings.warnAtPercent
                    )
                }

                if !settings.monthlyWiFiLimitEnabled && !settings.dailyWiFiLimitEnabled {
                    Button {
                        viewModel.selectedTab = 2
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "gauge.with.dots.needle.33percent")
                                .font(.caption)
                            Text("Wi-Fi kota hedefi ve uyarı belirle")
                                .font(.caption.weight(.semibold))
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.bold))
                        }
                        .foregroundStyle(ThemePalette.wifiBlue)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(palette.secondaryCardBackground)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .background(cardContainerBackground)
    }

    private func quotaProgressRow(
        title: String,
        usedBytes: UInt64,
        limitBytes: UInt64,
        limitText: String,
        ratio: Double,
        warnPercent: Int
    ) -> some View {
        let clamped = min(max(ratio, 0), 1.0)
        let pct = Int((ratio * 100.0).rounded())
        let barColor = ThemePalette.quotaColor(ratio: ratio, warnAtPercent: warnPercent)
        let remainingText: String = {
            if limitBytes > usedBytes {
                return "Kalan: \(ByteFormatterHelper.formatBytes(limitBytes - usedBytes))"
            } else {
                return "Aşılan: \(ByteFormatterHelper.formatBytes(usedBytes - limitBytes))"
            }
        }()

        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("%\(pct) • \(remainingText) / \(limitText)")
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(ratio >= 1.0 ? ThemePalette.dangerRed : .primary)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.primary.opacity(0.10))
                    Capsule()
                        .fill(barColor)
                        .frame(width: max(6, geo.size.width * clamped))
                }
            }
            .frame(height: 8)
        }
        .padding(.top, 2)
    }

    // MARK: - Last 7 Days Quick Card

    private var lastSevenDaysQuickCard: some View {
        let days = viewModel.last7Days
        let maxBytes = max(days.map { $0.combinedTotalBytes }.max() ?? 0, 1024)
        let unitInfo = ByteFormatterHelper.bestChartUnit(forMaxBytes: maxBytes)
        let sevenDayWiFiTotal = days.reduce(UInt64(0)) { $0 &+ $1.wifiTotalBytes }

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Son 7 gün")
                        .font(.headline.weight(.bold))
                    Text("Toplam Wi-Fi: \(ByteFormatterHelper.formatBytes(sevenDayWiFiTotal))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button {
                    viewModel.selectedTab = 1
                } label: {
                    HStack(spacing: 4) {
                        Text("Detaylı Analiz")
                            .font(.subheadline.weight(.semibold))
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                    }
                    .foregroundStyle(ThemePalette.wifiBlue)
                }
            }

            Chart {
                ForEach(days) { item in
                    BarMark(
                        x: .value("Gün", DatePeriodHelper.dayNumber(item.date)),
                        y: .value("Wi-Fi", Double(item.wifiTotalBytes) / unitInfo.divisor)
                    )
                    .foregroundStyle(by: .value("Tür", "Wi-Fi"))
                    .cornerRadius(5)

                    if item.cellularTotalBytes > 0 {
                        BarMark(
                            x: .value("Gün", DatePeriodHelper.dayNumber(item.date)),
                            y: .value("Hücresel", Double(item.cellularTotalBytes) / unitInfo.divisor)
                        )
                        .foregroundStyle(by: .value("Tür", "Hücresel"))
                        .cornerRadius(5)
                    }
                }
            }
            .chartForegroundStyleScale([
                "Wi-Fi": ThemePalette.wifiBlue,
                "Hücresel": ThemePalette.cellularGreen
            ])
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
            .frame(height: 155)
        }
        .padding(16)
        .background(cardContainerBackground)
    }

    private var cardContainerBackground: some View {
        RoundedRectangle(cornerRadius: 20, style: .continuous)
            .fill(palette.cardBackground)
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(palette.cardBorder, lineWidth: 1)
            )
    }
}
