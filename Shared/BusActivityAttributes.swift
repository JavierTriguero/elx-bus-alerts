import ActivityKit
import Foundation

/// Datos de la Live Activity (cuenta atrás en pantalla de bloqueo y Dynamic Island).
struct BusActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var arrivalDate: Date
        var updatedAt: Date
    }

    var stopId: String
    var stopName: String
    var lineLabel: String
    var destination: String
    var lineColorHex: String?
}
