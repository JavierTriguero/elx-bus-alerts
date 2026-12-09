import Foundation

/// Lista de paradas (con caché en disco).
@MainActor
final class StopsStore: ObservableObject {
    @Published private(set) var stops: [BusStop] = []
    @Published private(set) var isLoading = false
    @Published private(set) var errorText: String?

    init() {
        stops = ElxBusAPI.cachedStops() ?? []
    }

    func load(force: Bool = false) async {
        if !stops.isEmpty && !force { return }
        isLoading = true
        defer { isLoading = false }
        do {
            stops = try await ElxBusAPI.stops()
            errorText = nil
        } catch {
            if stops.isEmpty { errorText = "No se pudieron cargar las paradas" }
        }
    }
}

/// Paradas favoritas, guardadas en UserDefaults.
@MainActor
final class FavoritesStore: ObservableObject {
    private let key = "favoriteStops"
    @Published private(set) var ids: [String] {
        didSet { UserDefaults.standard.set(ids, forKey: key) }
    }

    init() {
        ids = UserDefaults.standard.stringArray(forKey: key) ?? []
    }

    func contains(_ id: String) -> Bool { ids.contains(id) }

    func toggle(_ id: String) {
        if let i = ids.firstIndex(of: id) { ids.remove(at: i) } else { ids.append(id) }
    }
}
