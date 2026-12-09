import SwiftUI

struct AlertsView: View {
    @EnvironmentObject private var alerts: AlertManager

    var body: some View {
        NavigationStack {
            List {
                ForEach(alerts.alerts) { alert in
                    HStack(spacing: 12) {
                        LineBadge(label: alert.lineLabel, colorHex: alert.colorHex)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(alert.stopName.capitalized).font(.headline).lineLimit(1)
                            Text("→ \(alert.destination.capitalized)").font(.subheadline).lineLimit(1)
                            Text(alert.notified ? "Aviso enviado" : "Aviso a \(alert.thresholdMinutes) min")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        CountdownText(to: alert.arrivalDate)
                    }
                }
                .onDelete { offsets in
                    let toRemove = offsets.map { alerts.alerts[$0] }
                    toRemove.forEach { alerts.remove($0) }
                }
            }
            .overlay {
                if alerts.alerts.isEmpty {
                    ContentUnavailableView("Sin avisos", systemImage: "bell.slash",
                                           description: Text("Entra en una parada y toca un bus para que te avise."))
                }
            }
            .navigationTitle("Avisos")
            .refreshable { await alerts.refreshAll() }
        }
    }
}

/// Minutos que faltan, actualizándose solo.
struct CountdownText: View {
    let to: Date

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let seconds = max(0, Int(to.timeIntervalSince(context.date)))
            Text(seconds < 60 ? "Llegando" : "\(seconds / 60) min")
                .font(.title3.monospacedDigit().bold())
        }
    }
}
