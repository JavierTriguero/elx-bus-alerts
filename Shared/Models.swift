import Foundation

/// Parada de autobús urbano de Elche.
struct BusStop: Identifiable, Codable, Hashable {
    let id: String
    let label: String
    let name: String
    let lat: Double
    let lon: Double
}

struct Occupancy: Codable, Hashable {
    let percentage: Int?
    let level: Int?
    let description: String?
    let color: String?
}

/// Estimación de llegada de un bus a una parada.
struct Estimation: Identifiable, Codable, Hashable {
    var id = UUID()
    let lineLabel: String
    let destination: String
    /// Texto tal cual lo da el servidor, p. ej. "6 min".
    let arrivalTime: String
    let color: String?
    let occupancy: Occupancy?

    enum CodingKeys: String, CodingKey {
        case lineLabel, destination, arrivalTime, color, occupancy
    }

    /// Minutos que faltan (0 si el texto no trae número, p. ej. "Llegando").
    var minutes: Int {
        let digits = arrivalTime.prefix { !$0.isLetter }.filter(\.isNumber)
        return Int(digits) ?? 0
    }
}

// MARK: - Respuestas del servidor

struct StopsResponse: Decodable {
    struct Operator: Decodable { let stops: [BusStop] }
    let data: [Operator]
}

struct EstimationsResponse: Decodable {
    struct Payload: Decodable {
        let name: String?
        let estimations: [Estimation]?
    }
    let data: Payload?
}
