import SwiftUI

public struct MainTabView: View {
    @ObservedObject var viewModel: UsageDashboardViewModel

    private var preferredScheme: ColorScheme? {
        switch viewModel.themePreference {
        case .system:
            return nil
        case .light:
            return .light
        case .dark, .oledBlack:
            return .dark
        }
    }

    public init(viewModel: UsageDashboardViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        TabView(selection: $viewModel.selectedTab) {
            OverviewTabView(viewModel: viewModel)
                .tabItem {
                    Label("Özet", systemImage: "wifi")
                }
                .tag(0)

            AnalyticsTabView(viewModel: viewModel)
                .tabItem {
                    Label("Analiz", systemImage: "chart.bar.xaxis")
                }
                .tag(1)

            QuotaSettingsTabView(viewModel: viewModel)
                .tabItem {
                    Label("Kota & Ayarlar", systemImage: "slider.horizontal.3")
                }
                .tag(2)
        }
        .tint(ThemePalette.wifiBlue)
        .preferredColorScheme(preferredScheme)
    }
}
