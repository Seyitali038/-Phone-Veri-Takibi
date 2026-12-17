import SwiftUI
import BackgroundTasks
import WidgetKit

@main
@MainActor
struct VeriTakipApp: App {
    @StateObject private var viewModel = UsageDashboardViewModel()
    @Environment(\.scenePhase) private var scenePhase

    nonisolated private static let backgroundRefreshTaskID = "com.seyitali.veritakip.refresh"

    init() {
        Self.registerBackgroundRefresh()
    }

    var body: some Scene {
        WindowGroup {
            MainTabView(viewModel: viewModel)
                .onAppear {
                    viewModel.startLiveMonitoring()
                }
                .onChange(of: scenePhase) { _, newPhase in
                    switch newPhase {
                    case .active:
                        viewModel.startLiveMonitoring()
                    case .inactive:
                        UsageStore.shared.flushToDisk()
                    case .background:
                        viewModel.stopLiveMonitoring()
                        Self.scheduleNextBackgroundRefresh()
                    @unknown default:
                        break
                    }
                }
        }
    }

    nonisolated private static func registerBackgroundRefresh() {
        BGTaskScheduler.shared.register(
            forTaskWithIdentifier: backgroundRefreshTaskID,
            using: nil
        ) { task in
            guard let refreshTask = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            handleBackgroundRefresh(task: refreshTask)
        }
    }

    nonisolated private static func handleBackgroundRefresh(task: BGAppRefreshTask) {
        scheduleNextBackgroundRefresh()

        task.expirationHandler = {
            UsageStore.shared.flushToDisk()
        }

        let poll = UsageStore.shared.pollAndRecord(forceFlush: true)
        QuotaNotificationManager.shared.evaluateAndNotifyIfNeeded(db: poll.database)
        WidgetCenter.shared.reloadAllTimelines()
        task.setTaskCompleted(success: true)
    }

    nonisolated private static func scheduleNextBackgroundRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: backgroundRefreshTaskID)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 20 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }
}
