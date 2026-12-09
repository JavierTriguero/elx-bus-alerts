import Foundation

/// Cliente de los datos en tiempo real de los urbanos de Elche.
///
/// Usa la API de ElxBus (elxbus.com), un proyecto independiente que expone
/// los tiempos de la app oficial "Movilidad Elx". No es una API oficial:
/// si deja de funcionar, solo hay que cambiar este fichero.
enum ElxBusAPI {
    static let baseURL = URL(string: "https://elxbus.com/api/")!

    enum APIError: LocalizedError {
        case badResponse
        var errorDescription: String? { "El servidor de tiempos no ha respondido bien." }
    }

    // MARK: Endpoints

    /// Todas las paradas, ordenadas por número. Guarda una copia en caché.
    static func stops() async throws -> [BusStop] {
        let response: StopsResponse = try await post("getBusStops", body: [:])
        var seen = Set<String>()
        let stops = response.data
            .flatMap(\.stops)
            .filter { seen.insert($0.id).inserted }
            .sorted { (Int($0.id) ?? 0) < (Int($1.id) ?? 0) }
        saveCache(stops)
        return stops
    }

    /// Próximos buses de una parada, del más cercano al más lejano.
    static func estimations(stopId: String) async throws -> [Estimation] {
        let response: EstimationsResponse = try await post("getStopEstimations", body: ["id": stopId])
        return (response.data?.estimations ?? []).sorted { $0.minutes < $1.minutes }
    }

    /// Paradas desde la caché si tiene menos de 7 días; si no, las descarga.
    static func stopsCachedOrFetch() async throws -> [BusStop] {
        if let cached = cachedStops(maxAge: 7 * 24 * 3600) { return cached }
        return try await stops()
    }

    // MARK: Caché de paradas

    private static var cacheURL: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("stops.json")
    }

    static func cachedStops(maxAge: TimeInterval? = nil) -> [BusStop]? {
        guard let data = try? Data(contentsOf: cacheURL) else { return nil }
        if let maxAge,
           let attrs = try? FileManager.default.attributesOfItem(atPath: cacheURL.path),
           let modified = attrs[.modificationDate] as? Date,
           Date().timeIntervalSince(modified) > maxAge {
            return nil
        }
        return try? JSONDecoder().decode([BusStop].self, from: data)
    }

    private static func saveCache(_ stops: [BusStop]) {
        guard let data = try? JSONEncoder().encode(stops) else { return }
        try? data.write(to: cacheURL, options: .atomic)
    }

    // MARK: HTTP

    private static func post<T: Decodable>(_ path: String, body: [String: String]) async throws -> T {
        var request = URLRequest(url: baseURL.appendingPathComponent(path))
        request.httpMethod = "POST"
        request.timeoutInterval = 15
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw APIError.badResponse
        }
        return try JSONDecoder().decode(T.self, from: data)
    }
}
