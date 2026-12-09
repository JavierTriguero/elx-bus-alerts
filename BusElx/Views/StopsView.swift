import SwiftUI

struct StopsView: View {
    @EnvironmentObject private var store: StopsStore
    @EnvironmentObject private var favorites: FavoritesStore
    @State private var query = ""

    private var filtered: [BusStop] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return store.stops }
        return store.stops.filter {
            $0.name.localizedCaseInsensitiveContains(q) || $0.label.hasPrefix(q) || $0.id == q
        }
    }

    private var favoriteStops: [BusStop] {
        favorites.ids.compactMap { id in store.stops.first { $0.id == id } }
    }

    var body: some View {
        NavigationStack {
            List {
                if query.isEmpty && !favoriteStops.isEmpty {
                    Section("Favoritas") {
                        ForEach(favoriteStops) { StopRow(stop: $0) }
                    }
                }
                Section(query.isEmpty ? "Todas las paradas" : "Resultados") {
                    ForEach(filtered) { StopRow(stop: $0) }
                }
            }
            .navigationTitle("Bus Elche")
            .navigationDestination(for: BusStop.self) { StopDetailView(stop: $0) }
            .searchable(text: $query, prompt: "Nombre o número de parada")
            .overlay {
                if store.stops.isEmpty {
                    if store.isLoading {
                        ProgressView("Cargando paradas…")
                    } else if let error = store.errorText {
                        ContentUnavailableView(error, systemImage: "wifi.slash",
                                               description: Text("Desliza hacia abajo para reintentar."))
                    }
                }
            }
            .refreshable { await store.load(force: true) }
            .task { await store.load() }
        }
    }
}

private struct StopRow: View {
    let stop: BusStop
    @EnvironmentObject private var favorites: FavoritesStore

    var body: some View {
        NavigationLink(value: stop) {
            HStack(spacing: 10) {
                Text(stop.label)
                    .font(.caption.monospacedDigit().bold())
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(.blue.opacity(0.15), in: Capsule())
                Text(stop.name.capitalized)
                Spacer()
                if favorites.contains(stop.id) {
                    Image(systemName: "star.fill").foregroundStyle(.yellow)
                }
            }
        }
    }
}
