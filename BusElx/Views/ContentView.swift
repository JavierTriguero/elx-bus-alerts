import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var alerts: AlertManager
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView {
            StopsView()
                .tabItem { Label("Paradas", systemImage: "bus.fill") }
            AlertsView()
                .tabItem { Label("Avisos", systemImage: "bell.fill") }
                .badge(alerts.alerts.count)
        }
        // Con la app abierta, recalcula los avisos cada 30 s.
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            while !Task.isCancelled {
                await alerts.refreshAll()
                try? await Task.sleep(for: .seconds(30))
            }
        }
    }
}
