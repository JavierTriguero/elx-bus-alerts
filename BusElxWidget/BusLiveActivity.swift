import ActivityKit
import SwiftUI
import WidgetKit

/// Cuenta atrás del aviso en la pantalla de bloqueo y en la Dynamic Island.
/// El contador avanza solo en el dispositivo; la app lo corrige cuando refresca.
struct BusLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: BusActivityAttributes.self) { context in
            LockScreenView(context: context)
                .padding()
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    LineBadge(label: context.attributes.lineLabel, colorHex: context.attributes.lineColorHex)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Countdown(state: context.state)
                        .font(.title2.monospacedDigit().bold())
                        .frame(maxWidth: 80)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text("\(context.attributes.destination.capitalized) · \(context.attributes.stopName.capitalized)")
                        .font(.caption)
                        .lineLimit(1)
                }
            } compactLeading: {
                LineBadge(label: context.attributes.lineLabel, colorHex: context.attributes.lineColorHex, compact: true)
            } compactTrailing: {
                Countdown(state: context.state)
                    .font(.caption.monospacedDigit().bold())
                    .frame(maxWidth: 44)
            } minimal: {
                Text(context.attributes.lineLabel).font(.caption.bold())
            }
        }
    }
}

private struct Countdown: View {
    let state: BusActivityAttributes.ContentState

    var body: some View {
        Text(timerInterval: state.updatedAt...max(state.updatedAt, state.arrivalDate),
             countsDown: true, showsHours: false)
            .multilineTextAlignment(.trailing)
    }
}

private struct LockScreenView: View {
    let context: ActivityViewContext<BusActivityAttributes>

    var body: some View {
        HStack(spacing: 12) {
            LineBadge(label: context.attributes.lineLabel, colorHex: context.attributes.lineColorHex)
            VStack(alignment: .leading, spacing: 2) {
                Text(context.attributes.destination.capitalized)
                    .font(.headline)
                    .lineLimit(1)
                Text(context.attributes.stopName.capitalized)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Countdown(state: context.state)
                    .font(.title.monospacedDigit().bold())
                    .frame(maxWidth: 110, alignment: .trailing)
                Text("hacia las \(context.state.arrivalDate.formatted(date: .omitted, time: .shortened))")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
