import Foundation
import UserNotifications
import ActivityKit
import BackgroundTasks

/// Un aviso: "avísame cuando al bus X le falten N minutos para llegar a la parada Y".
struct BusAlert: Codable, Identifiable, Hashable {
    var id = UUID()
    var stopId: String
    var stopName: String
    var lineLabel: String
    var destination: String
    /// Si es true, solo cuentan los buses de esa línea que van a ese destino.
    var matchDestination: Bool
    var colorHex: String?
    var thresholdMinutes: Int
    var arrivalDate: Date
    var activityId: String?
    /// Cuándo está programada la notificación (para saber si ya ha saltado).
    var notificationDate: Date?
    var notified = false
}

/// Gestiona avisos: notificación local, Live Activity y refresco de tiempos.
///
/// iOS no deja consultar la API cada pocos segundos en segundo plano, así que:
/// 1. Con la estimación del servidor se calcula la hora de llegada y se programa
///    una notificación local para (llegada − margen). Salta aunque la app esté cerrada.
/// 2. La Live Activity cuenta atrás hasta esa hora sin necesitar red.
/// 3. Con la app abierta (cada 30 s) o cuando iOS la despierta en segundo plano,
///    se vuelve a pedir la estimación y se reajustan la notificación y la cuenta atrás.
@MainActor
final class AlertManager: ObservableObject {
    static let shared = AlertManager()
    static let refreshTaskId = "com.javiertriguero.buselx.refresh"

    @Published private(set) var alerts: [BusAlert] = [] {
        didSet { save() }
    }

    private let storageKey = "busAlerts"

    private init() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let saved = try? JSONDecoder().decode([BusAlert].self, from: data) {
            alerts = saved
        }
    }

    // MARK: API pública

    func addAlert(stop: BusStop, estimation: Estimation, thresholdMinutes: Int,
                  matchDestination: Bool, useLiveActivity: Bool) async {
        _ = try? await UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound, .badge])

        var alert = BusAlert(
            stopId: stop.id,
            stopName: stop.name,
            lineLabel: estimation.lineLabel,
            destination: estimation.destination,
            matchDestination: matchDestination,
            colorHex: estimation.color,
            thresholdMinutes: thresholdMinutes,
            arrivalDate: Date().addingTimeInterval(TimeInterval(estimation.minutes * 60))
        )
        if useLiveActivity { alert.activityId = startActivity(for: alert) }
        alerts.append(alert)
        scheduleNotification(for: alert.id)
        scheduleBackgroundRefresh()
    }

    func remove(_ alert: BusAlert) {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [alert.id.uuidString])
        endActivity(id: alert.activityId)
        alerts.removeAll { $0.id == alert.id }
    }

    /// Vuelve a pedir los tiempos de cada aviso y reajusta todo.
    func refreshAll() async {
        for alert in alerts {
            let now = Date()

            // El bus ya debería haber pasado.
            if alert.arrivalDate.addingTimeInterval(90) < now {
                remove(alert)
                continue
            }

            guard let list = try? await ElxBusAPI.estimations(stopId: alert.stopId) else { continue }
            let match = list.first {
                $0.lineLabel == alert.lineLabel && (!alert.matchDestination || $0.destination == alert.destination)
            }
            let remaining = alert.arrivalDate.timeIntervalSince(now)

            guard let match else {
                // Ya no aparece y estaba llegando: ha pasado.
                if remaining < 120 { remove(alert) }
                continue
            }

            let newArrival = now.addingTimeInterval(TimeInterval(match.minutes * 60))
            // Estaba llegando y ahora la estimación salta mucho: es el bus siguiente.
            if remaining < 120 && newArrival.timeIntervalSince(alert.arrivalDate) > 300 {
                remove(alert)
                continue
            }

            guard var current = alerts.first(where: { $0.id == alert.id }) else { continue }
            current.arrivalDate = newArrival
            replace(current)
            scheduleNotification(for: current.id)
            updateActivity(for: current)
        }
    }

    func scheduleBackgroundRefresh() {
        guard !alerts.isEmpty else {
            BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.refreshTaskId)
            return
        }
        let request = BGAppRefreshTaskRequest(identifier: Self.refreshTaskId)
        request.earliestBeginDate = Date().addingTimeInterval(5 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }

    // MARK: Notificaciones

    private func scheduleNotification(for id: UUID) {
        guard var alert = alerts.first(where: { $0.id == id }) else { return }
        let now = Date()

        // Si la que teníamos programada ya ha saltado, no volvemos a avisar.
        if let scheduled = alert.notificationDate, scheduled <= now { alert.notified = true }
        if alert.notified { replace(alert); return }

        let fireDate = alert.arrivalDate.addingTimeInterval(TimeInterval(-alert.thresholdMinutes * 60))
        let interval = max(1, fireDate.timeIntervalSince(now))
        let minutesLeft = Int((alert.arrivalDate.timeIntervalSince(now) - interval) / 60)

        let content = UNMutableNotificationContent()
        content.title = "🚌 Línea \(alert.lineLabel) → \(alert.destination.capitalized)"
        content.body = minutesLeft <= 1
            ? "Está llegando a \(alert.stopName)."
            : "Llega a \(alert.stopName) en unos \(minutesLeft) min."
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: alert.id.uuidString, // mismo id → sustituye a la anterior
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        )
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)

        alert.notificationDate = now.addingTimeInterval(interval)
        replace(alert)
    }

    // MARK: Live Activity

    private func startActivity(for alert: BusAlert) -> String? {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return nil }
        let attributes = BusActivityAttributes(
            stopId: alert.stopId,
            stopName: alert.stopName,
            lineLabel: alert.lineLabel,
            destination: alert.destination,
            lineColorHex: alert.colorHex
        )
        let content = ActivityContent(
            state: BusActivityAttributes.ContentState(arrivalDate: alert.arrivalDate, updatedAt: Date()),
            staleDate: alert.arrivalDate.addingTimeInterval(120)
        )
        return try? Activity.request(attributes: attributes, content: content, pushType: nil).id
    }

    private func updateActivity(for alert: BusAlert) {
        guard let activity = Activity<BusActivityAttributes>.activities.first(where: { $0.id == alert.activityId })
        else { return }
        let content = ActivityContent(
            state: BusActivityAttributes.ContentState(arrivalDate: alert.arrivalDate, updatedAt: Date()),
            staleDate: alert.arrivalDate.addingTimeInterval(120)
        )
        Task { await activity.update(content) }
    }

    private func endActivity(id: String?) {
        guard let id,
              let activity = Activity<BusActivityAttributes>.activities.first(where: { $0.id == id })
        else { return }
        Task { await activity.end(nil, dismissalPolicy: .immediate) }
    }

    // MARK: Persistencia

    private func replace(_ alert: BusAlert) {
        if let i = alerts.firstIndex(where: { $0.id == alert.id }) { alerts[i] = alert }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(alerts) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }
}
