import SwiftUI

struct StopDetailView: View {
    let stop: BusStop
    @EnvironmentObject private var favorites: FavoritesStore
    @State private var estimations: [Estimation] = []
    @State private var loading = true
    @State private var errorText: String?
    @State private var lastUpdate: Date?
    @State private var alertTarget: Estimation?

    var body: some View {
        List {
            if let errorText {
                Label(errorText, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
            }
            Section {
                if estimations.isEmpty && !loading {
                    Text("No hay buses con tiempo estimado ahora mismo.")
                        .foregroundStyle(.secondary)
                }
                ForEach(estimations) { estimation in
                    Button { alertTarget = estimation } label: {
                        EstimationRow(estimation: estimation)
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                Text("Próximos buses")
            } footer: {
                if let lastUpdate {
                    Text("Actualizado a las \(lastUpdate.formatted(date: .omitted, time: .standard)). Toca un bus para que te avise.")
                }
            }
        }
        .navigationTitle(stop.name.capitalized)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { favorites.toggle(stop.id) } label: {
                    Image(systemName: favorites.contains(stop.id) ? "star.fill" : "star")
                }
            }
        }
        .overlay { if loading && estimations.isEmpty { ProgressView() } }
        .refreshable { await load() }
        .task {
            while !Task.isCancelled {
                await load()
                try? await Task.sleep(for: .seconds(20))
            }
        }
        .sheet(item: $alertTarget) { estimation in
            AlertSetupSheet(stop: stop, estimation: estimation)
                .presentationDetents([.medium, .large])
        }
    }

    private func load() async {
        do {
            estimations = try await ElxBusAPI.estimations(stopId: stop.id)
            errorText = nil
            lastUpdate = Date()
        } catch is CancellationError {
        } catch let error as URLError where error.code == .cancelled {
        } catch {
            errorText = "No se pudieron cargar los tiempos."
        }
        loading = false
    }
}

private struct EstimationRow: View {
    let estimation: Estimation

    var body: some View {
        HStack(spacing: 12) {
            LineBadge(label: estimation.lineLabel, colorHex: estimation.color)
            VStack(alignment: .leading, spacing: 2) {
                Text(estimation.destination.capitalized)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                if let occupancy = estimation.occupancy, let pct = occupancy.percentage {
                    Label("\(occupancy.description ?? "Ocupación") · \(pct)%", systemImage: "person.2.fill")
                        .font(.caption)
                        .foregroundStyle(RGB(hex: occupancy.color)?.color ?? .secondary)
                }
            }
            Spacer()
            Text(estimation.minutes <= 0 ? "Llegando" : "\(estimation.minutes) min")
                .font(.title3.monospacedDigit().bold())
            Image(systemName: "bell.badge")
                .foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
    }
}
