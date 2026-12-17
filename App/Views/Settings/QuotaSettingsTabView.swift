import SwiftUI

public struct QuotaSettingsTabView: View {
    @ObservedObject var viewModel: UsageDashboardViewModel
    @Environment(\.colorScheme) private var colorScheme

    @State private var showResetTodayConfirm = false
    @State private var showResetAllConfirm = false
    @State private var showCalibrationSheet = false
    @State private var showCustomLimitSheet: CustomLimitTarget?

    private enum CustomLimitTarget: Identifiable {
        case monthlyWiFi
        case dailyWiFi
        case monthlyCellular

        var id: String {
            switch self {
            case .monthlyWiFi: return "monthlyWiFi"
            case .dailyWiFi: return "dailyWiFi"
            case .monthlyCellular: return "monthlyCellular"
            }
        }

        var title: String {
            switch self {
            case .monthlyWiFi: return "Aylık Wi-Fi Kotası (GB)"
            case .dailyWiFi: return "Günlük Wi-Fi Kotası (GB)"
            case .monthlyCellular: return "Aylık Hücresel Kota (GB)"
            }
        }
    }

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
                    wifiQuotaSection
                    cellularQuotaSection
                    notificationAndCycleSection
                    appearanceSection
                    calibrationAndDataSection
                    systemDiagnosticsSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .background(palette.pageBackground.ignoresSafeArea())
            .navigationTitle("Kota & Ayarlar")
            .alert("Bugünkü Veriyi Sıfırla", isPresented: $showResetTodayConfirm) {
                Button("İptal", role: .cancel) {}
                Button("Bugünü Sıfırla", role: .destructive) {
                    viewModel.resetTodayUsage()
                }
            } message: {
                Text("Sadece bugüne ait Wi-Fi ve Hücresel kullanım kayıtları sıfırlanacak. Geçmiş günler korunur.")
            }
            .alert("Tüm Geçmişi Sıfırla", isPresented: $showResetAllConfirm) {
                Button("İptal", role: .cancel) {}
                Button("Tümünü Sil", role: .destructive) {
                    viewModel.resetAllUsage()
                }
            } message: {
                Text("Kaydedilmiş tüm günlük ve aylık kullanım geçmişi kalıcı olarak sıfırlanacak.")
            }
            .sheet(isPresented: $showCalibrationSheet) {
                CalibrationEditorSheet(viewModel: viewModel)
            }
            .sheet(item: $showCustomLimitSheet) { target in
                CustomQuotaEditorSheet(
                    title: target.title,
                    initialValue: initialGB(for: target),
                    onSave: { newGB in
                        applyCustomGB(newGB, for: target)
                    }
                )
            }
        }
    }

    private func initialGB(for target: CustomLimitTarget) -> Double {
        switch target {
        case .monthlyWiFi: return viewModel.quotaSettings.monthlyWiFiLimitGB
        case .dailyWiFi: return viewModel.quotaSettings.dailyWiFiLimitGB
        case .monthlyCellular: return viewModel.quotaSettings.monthlyCellularLimitGB
        }
    }

    private func applyCustomGB(_ value: Double, for target: CustomLimitTarget) {
        let clamped = min(max(value, 0.1), 10_000.0)
        viewModel.updateQuota { q in
            switch target {
            case .monthlyWiFi: q.monthlyWiFiLimitGB = clamped
            case .dailyWiFi: q.dailyWiFiLimitGB = clamped
            case .monthlyCellular: q.monthlyCellularLimitGB = clamped
            }
        }
    }

    // MARK: - 1. Wi-Fi Quota Section

    private var wifiQuotaSection: some View {
        let settings = viewModel.quotaSettings

        return VStack(alignment: .leading, spacing: 14) {
            sectionTitle(icon: "wifi", title: "Wi-Fi Kota Hedefleri", color: ThemePalette.wifiBlue)

            Toggle(isOn: Binding(
                get: { settings.monthlyWiFiLimitEnabled },
                set: { val in viewModel.updateQuota { $0.monthlyWiFiLimitEnabled = val } }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Aylık Wi-Fi Kotası")
                        .font(.subheadline.weight(.semibold))
                    Text("Aktif: \(ByteFormatterHelper.formatGB(settings.monthlyWiFiLimitGB))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if settings.monthlyWiFiLimitEnabled {
                presetChipRow(
                    presets: [50, 100, 150, 250, 500, 1024],
                    selected: settings.monthlyWiFiLimitGB,
                    accent: ThemePalette.wifiBlue,
                    onSelect: { val in viewModel.updateQuota { $0.monthlyWiFiLimitGB = val } },
                    onCustomTap: { showCustomLimitSheet = .monthlyWiFi }
                )
            }

            Divider().opacity(0.4)

            Toggle(isOn: Binding(
                get: { settings.dailyWiFiLimitEnabled },
                set: { val in viewModel.updateQuota { $0.dailyWiFiLimitEnabled = val } }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Günlük Wi-Fi Hedefi")
                        .font(.subheadline.weight(.semibold))
                    Text("Aktif: \(ByteFormatterHelper.formatGB(settings.dailyWiFiLimitGB))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if settings.dailyWiFiLimitEnabled {
                presetChipRow(
                    presets: [2, 5, 10, 20, 50],
                    selected: settings.dailyWiFiLimitGB,
                    accent: ThemePalette.wifiBlue,
                    onSelect: { val in viewModel.updateQuota { $0.dailyWiFiLimitGB = val } },
                    onCustomTap: { showCustomLimitSheet = .dailyWiFi }
                )
            }
        }
        .padding(16)
        .background(cardBackground)
    }

    // MARK: - 2. Helper Cellular Quota Section

    private var cellularQuotaSection: some View {
        let settings = viewModel.quotaSettings

        return VStack(alignment: .leading, spacing: 14) {
            sectionTitle(
                icon: "antenna.radiowaves.left.and.right",
                title: "Yardımcı Hücresel Kota",
                color: ThemePalette.cellularGreen
            )

            Toggle(isOn: Binding(
                get: { settings.monthlyCellularLimitEnabled },
                set: { val in viewModel.updateQuota { $0.monthlyCellularLimitEnabled = val } }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Aylık Hücresel Paket Limiti")
                        .font(.subheadline.weight(.semibold))
                    Text("Aktif: \(ByteFormatterHelper.formatGB(settings.monthlyCellularLimitGB))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if settings.monthlyCellularLimitEnabled {
                presetChipRow(
                    presets: [5, 10, 20, 30, 50, 100],
                    selected: settings.monthlyCellularLimitGB,
                    accent: ThemePalette.cellularGreen,
                    onSelect: { val in viewModel.updateQuota { $0.monthlyCellularLimitGB = val } },
                    onCustomTap: { showCustomLimitSheet = .monthlyCellular }
                )
            }
        }
        .padding(16)
        .background(cardBackground)
    }

    private func presetChipRow(
        presets: [Double],
        selected: Double,
        accent: Color,
        onSelect: @escaping (Double) -> Void,
        onCustomTap: @escaping () -> Void
    ) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(presets, id: \.self) { value in
                    let isSelected = abs(selected - value) < 0.01
                    Button {
                        onSelect(value)
                    } label: {
                        Text(ByteFormatterHelper.formatGB(value))
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(
                                Capsule()
                                    .fill(isSelected ? accent : palette.secondaryCardBackground)
                            )
                            .foregroundStyle(isSelected ? Color.white : Color.primary)
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    onCustomTap()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "pencil")
                        Text("Özel Değer")
                    }
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        Capsule()
                            .strokeBorder(accent, lineWidth: 1)
                    )
                    .foregroundStyle(accent)
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - 3. Billing Period & Notifications

    private var notificationAndCycleSection: some View {
        let settings = viewModel.quotaSettings

        return VStack(alignment: .leading, spacing: 14) {
            sectionTitle(icon: "bell.badge.fill", title: "Dönem Günü & Uyarılar", color: ThemePalette.warningAmber)

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Aylık Dönem Başlangıcı")
                        .font(.subheadline.weight(.semibold))
                    Text("Fatura veya yenilenme gününüz")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Picker("Başlangıç Günü", selection: Binding(
                    get: { settings.billingCycleStartDay },
                    set: { day in viewModel.updateQuota { $0.billingCycleStartDay = day } }
                )) {
                    ForEach(1...28, id: \.self) { day in
                        Text("Her ayın \(day)'i").tag(day)
                    }
                }
                .pickerStyle(.menu)
            }

            Divider().opacity(0.4)

            Toggle(isOn: Binding(
                get: { settings.notificationsEnabled },
                set: { val in viewModel.updateQuota { $0.notificationsEnabled = val } }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Kota Uyarı Bildirimleri")
                        .font(.subheadline.weight(.semibold))
                    Text("Eşik geçildiğinde ve %100 dolduğunda bildir")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if settings.notificationsEnabled {
                HStack {
                    Text("Erken Uyarı Eşiği")
                        .font(.subheadline)
                    Spacer()
                    Picker("Uyarı Yüzdesi", selection: Binding(
                        get: { settings.warnAtPercent },
                        set: { pct in viewModel.updateQuota { $0.warnAtPercent = pct } }
                    )) {
                        Text("%75").tag(75)
                        Text("%80").tag(80)
                        Text("%90").tag(90)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 185)
                }
            }
        }
        .padding(16)
        .background(cardBackground)
    }

    // MARK: - 4. Theme & Appearance Section

    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle(icon: "paintbrush.fill", title: "Görünüm & Tema", color: ThemePalette.wifiCyan)

            ForEach(ThemePreference.allCases) { option in
                let isSelected = viewModel.themePreference == option
                Button {
                    viewModel.setTheme(option)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .foregroundStyle(isSelected ? ThemePalette.wifiBlue : .secondary)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(option.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                            Text(option.subtitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .background(cardBackground)
    }

    // MARK: - 5. Calibration, CSV Export & Reset

    private var calibrationAndDataSection: some View {
        let period = viewModel.periodSummary

        return VStack(alignment: .leading, spacing: 12) {
            sectionTitle(icon: "externaldrive.fill.badge.timemachine", title: "Kalibrasyon & Veri Yönetimi", color: .primary)

            Button {
                showCalibrationSheet = true
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Mevcut Dönem Başlangıç Verisi")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                        if period.wifiOffsetBytes > 0 || period.cellularOffsetBytes > 0 {
                            Text("Eklenen: Wi-Fi +\(ByteFormatterHelper.formatBytes(period.wifiOffsetBytes)), Hücresel +\(ByteFormatterHelper.formatBytes(period.cellularOffsetBytes))")
                                .font(.caption)
                                .foregroundStyle(ThemePalette.wifiBlue)
                        } else {
                            Text("Ay ortasında kurduysanız önceki harcamayı ekleyin")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)

            Divider().opacity(0.4)

            if let exportURL = viewModel.generateCSVExportURL() {
                ShareLink(item: exportURL) {
                    HStack {
                        Label("Kullanım Geçmişini CSV Olarak Paylaş", systemImage: "square.and.arrow.up")
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                    }
                    .foregroundStyle(ThemePalette.wifiBlue)
                    .padding(.vertical, 4)
                }
            }

            Divider().opacity(0.4)

            Button(role: .destructive) {
                showResetTodayConfirm = true
            } label: {
                HStack {
                    Label("Bugünkü Veriyi Sıfırla", systemImage: "arrow.counterclockwise")
                        .font(.subheadline.weight(.medium))
                    Spacer()
                }
                .padding(.vertical, 2)
            }

            Button(role: .destructive) {
                showResetAllConfirm = true
            } label: {
                HStack {
                    Label("Tüm Geçmişi Kalıcı Sıfırla", systemImage: "trash")
                        .font(.subheadline.weight(.medium))
                    Spacer()
                }
                .padding(.vertical, 2)
            }
        }
        .padding(16)
        .background(cardBackground)
    }

    // MARK: - 6. System & Hardware Diagnostics

    private var systemDiagnosticsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle(icon: "cpu", title: "Sistem & Sayaç Durumu", color: .secondary)

            diagnosticRow(label: "Telefon Açık Kalma Süresi", value: viewModel.systemUptimeText)
            diagnosticRow(label: "Yeniden Başlatma Koruması", value: "Aktif (kern.boottime)")
            diagnosticRow(
                label: "Widget Veri Senkronu",
                value: viewModel.usesSharedAppGroup ? "Ortak Konteyner Aktif" : "Doğrudan Donanım Modu"
            )
            diagnosticRow(
                label: "Takip Başlangıcı",
                value: DatePeriodHelper.shortDayMonth(viewModel.database.installDate)
            )
        }
        .padding(16)
        .background(cardBackground)
    }

    private func diagnosticRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.caption.monospacedDigit().weight(.medium))
        }
    }

    private func sectionTitle(icon: String, title: String, color: Color) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(color)
            Text(title)
                .font(.headline.weight(.bold))
        }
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

// MARK: - Custom Limit Input Sheet

private struct CustomQuotaEditorSheet: View {
    let title: String
    let onSave: (Double) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var textValue: String

    init(title: String, initialValue: Double, onSave: @escaping (Double) -> Void) {
        self.title = title
        self.onSave = onSave
        let formatted = initialValue.truncatingRemainder(dividingBy: 1) == 0
            ? String(Int(initialValue))
            : String(format: "%.1f", initialValue)
        _textValue = State(initialValue: formatted)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        TextField("Örn. 120", text: $textValue)
                            .keyboardType(.decimalPad)
                            .font(.title3.monospacedDigit().weight(.semibold))
                        Text("GB")
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text(title)
                } footer: {
                    Text("Virgül veya nokta kullanarak ondalıklı değer (örneğin 7,5 GB) girebilirsiniz.")
                }
            }
            .navigationTitle("Özel Kota")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("İptal") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet") {
                        let normalized = textValue.replacingOccurrences(of: ",", with: ".")
                        if let parsed = Double(normalized), parsed > 0 {
                            onSave(parsed)
                        }
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
        }
        .presentationDetents([.height(260)])
    }
}

// MARK: - Period Calibration Sheet

private struct CalibrationEditorSheet: View {
    @ObservedObject var viewModel: UsageDashboardViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var wifiGBText: String = ""
    @State private var cellularGBText: String = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Text("Wi-Fi Başlangıç")
                        Spacer()
                        TextField("0", text: $wifiGBText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                        Text("GB")
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("Hücresel Başlangıç")
                        Spacer()
                        TextField("0", text: $cellularGBText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                        Text("GB")
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Mevcut Dönem İçin Ek Veri")
                } footer: {
                    Text("Uygulamayı dönem ortasında kurduysanız bu dönem şimdiye kadar harcadığınız miktarı girebilirsiniz. Yeni dönem başladığında otomatik sıfırlanır.")
                }
            }
            .navigationTitle("Dönem Kalibrasyonu")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                let gb = 1_073_741_824.0
                let w = Double(viewModel.quotaSettings.manualWiFiOffsetBytes) / gb
                let c = Double(viewModel.quotaSettings.manualCellularOffsetBytes) / gb
                wifiGBText = w > 0.01 ? String(format: "%.2f", w) : ""
                cellularGBText = c > 0.01 ? String(format: "%.2f", c) : ""
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("İptal") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet") {
                        let gb = 1_073_741_824.0
                        let wVal = Double(wifiGBText.replacingOccurrences(of: ",", with: ".")) ?? 0
                        let cVal = Double(cellularGBText.replacingOccurrences(of: ",", with: ".")) ?? 0
                        viewModel.updateQuota { q in
                            q.manualWiFiOffsetBytes = UInt64(max(0, wVal) * gb)
                            q.manualCellularOffsetBytes = UInt64(max(0, cVal) * gb)
                        }
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
        }
        .presentationDetents([.height(320)])
    }
}
