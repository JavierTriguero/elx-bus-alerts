import AppIntents
import SwiftUI
import WidgetKit

// MARK: - Configuración (elegir parada al editar el widget)

struct StopEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Parada"
    static var defaultQuery = StopQuery()

    var id: String
    var name: String

    init(_ stop: BusStop) {
        id = stop.id
        name = stop.name
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(id) · \(name.capitalized)")
    }
}

struct StopQuery: EntityStringQuery {
    func entities(for identifiers: [StopEntity.ID]) async throws -> [StopEntity] {
        try await ElxBusAPI.stopsCachedOrFetch()
            .filter { identifiers.contains($0.id) }
            .map(StopEntity.init)
    }

    func entities(matching string: String) async throws -> [StopEntity] {
        try await ElxBusAPI.stopsCachedOrFetch()
            .filter { $0.name.localizedCaseInsensitiveContains(string) || $0.label.hasPrefix(string) || $0.id == string }
            .prefix(50)
            .map(StopEntity.init)
    }

    func suggestedEntities() async throws -> [StopEntity] {
        try await ElxBusAPI.stopsCachedOrFetch().prefix(100).map(StopEntity.init)
    }
}

struct SelectStopIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Elegir parada"
    static var description = IntentDescription("Muestra los próximos buses de una parada.")

    @Parameter(title: "Parada")
    var stop: StopEntity?

    @Parameter(title: "Solo la línea (opcional)")
    var line: String?
}

// MARK: - Timeline

struct BusEntry: TimelineEntry {
    struct Arrival: Hashable {
        let line: String
        let destination: String
        let colorHex: String?
        let date: Date
    }

    let date: Date
    let stopName: String?
    let arrivals: [Arrival]
    var failed = false

    static let sample = BusEntry(
        date: .now,
        stopName: "CENTRO-DR.CARO",
        arrivals: [
            .init(line: "G", destination: "HOSPITAL VINALOPO", colorHex: "#A37948", date: .now.addingTimeInterval(120)),
            .init(line: "C", destination: "CARRUS", colorHex: "#110CF5", date: .now.addingTimeInterval(360)),
            .init(line: "R1", destination: "LA GALIA - BONAVISTA", colorHex: "#EAF944", date: .now.addingTimeInterval(480)),
        ]
    )
}

struct NextBusProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> BusEntry { .sample }

    func snapshot(for configuration: SelectStopIntent, in context: Context) async -> BusEntry {
        context.isPreview ? .sample : await entry(for: configuration)
    }

    func timeline(for configuration: SelectStopIntent, in context: Context) async -> Timeline<BusEntry> {
        // iOS decide cuándo refresca de verdad (suele ser cada 15+ min);
        // mientras, la cuenta atrás de cada bus avanza sola.
        Timeline(entries: [await entry(for: configuration)],
                 policy: .after(Date().addingTimeInterval(5 * 60)))
    }

    private func entry(for configuration: SelectStopIntent) async -> BusEntry {
        guard let stop = configuration.stop else {
            return BusEntry(date: .now, stopName: nil, arrivals: [])
        }
        do {
            var list = try await ElxBusAPI.estimations(stopId: stop.id)
            if let line = configuration.line?.trimmingCharacters(in: .whitespaces), !line.isEmpty {
                list = list.filter { $0.lineLabel.caseInsensitiveCompare(line) == .orderedSame }
            }
            let now = Date()
            let arrivals = list.prefix(4).map {
                BusEntry.Arrival(line: $0.lineLabel, destination: $0.destination, colorHex: $0.color,
                                 date: now.addingTimeInterval(TimeInterval($0.minutes * 60)))
            }
            return BusEntry(date: now, stopName: stop.name, arrivals: arrivals)
        } catch {
            return BusEntry(date: .now, stopName: stop.name, arrivals: [], failed: true)
        }
    }
}

// MARK: - Vista

struct NextBusWidgetView: View {
    let entry: BusEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(entry.stopName?.capitalized ?? "Elige una parada", systemImage: "bus.fill")
                .font(.caption.bold())
                .lineLimit(1)

            if entry.stopName == nil {
                Text("Mantén pulsado el widget y toca «Editar widget».")
                    .font(.caption2).foregroundStyle(.secondary)
            } else if entry.failed {
                Text("Sin conexión").font(.caption2).foregroundStyle(.secondary)
            } else if entry.arrivals.isEmpty {
                Text("Sin buses ahora mismo").font(.caption2).foregroundStyle(.secondary)
            }

            ForEach(entry.arrivals.prefix(family == .systemSmall ? 3 : 4), id: \.self) { arrival in
                HStack(spacing: 6) {
                    LineBadge(label: arrival.line, colorHex: arrival.colorHex, compact: true)
                    if family != .systemSmall {
                        Text(arrival.destination.capitalized).font(.caption).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    Text(timerInterval: entry.date...max(entry.date, arrival.date), countsDown: true, showsHours: false)
                        .font(.caption.monospacedDigit().bold())
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 48, alignment: .trailing)
                }
            }

            Spacer(minLength: 0)

            Text("Act. \(entry.date.formatted(date: .omitted, time: .shortened))")
                .font(.system(size: 9))
                .foregroundStyle(.tertiary)
        }
        .containerBackground(.fill.tertiary, for: .widget)
    }
}

struct NextBusWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "NextBusWidget", intent: SelectStopIntent.self,
                               provider: NextBusProvider()) { entry in
            NextBusWidgetView(entry: entry)
        }
        .configurationDisplayName("Próximo bus")
        .description("Cuánto falta para los próximos buses de tu parada.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
