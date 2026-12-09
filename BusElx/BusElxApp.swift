import SwiftUI
import UserNotifications

@main
struct BusElxApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var stops = StopsStore()
    @StateObject private var favorites = FavoritesStore()
    @StateObject private var alerts = AlertManager.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(stops)
                .environmentObject(favorites)
                .environmentObject(alerts)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { alerts.scheduleBackgroundRefresh() }
        }
        // iOS despierta la app de vez en cuando para recalcular los avisos.
        .backgroundTask(.appRefresh(AlertManager.refreshTaskId)) {
            await AlertManager.shared.refreshAll()
            await AlertManager.shared.scheduleBackgroundRefresh()
        }
    }
}

/// Muestra las notificaciones también con la app abierta.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }
}
