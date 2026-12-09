import SwiftUI

struct AlertSetupSheet: View {
    let stop: BusStop
    let estimation: Estimation

    @EnvironmentObject private var alerts: AlertManager
    @Environment(\.dismiss) private var dismiss
    @AppStorage("defaultThreshold") private var threshold = 5
    @AppStorage("useLiveActivity") private var useLiveActivity = true
    @State private var matchDestination = true
    @State private var saving = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 12) {
                        LineBadge(label: estimation.lineLabel, colorHex: estimation.color)
                        VStack(alignment: .leading) {
                            Text(estimation.destination.capitalized).font(.headline)
                            Text("\(stop.name.capitalized) · llega en \(estimation.minutes) min")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section("Avisarme") {
                    Stepper("Cuando falten \(threshold) min", value: $threshold, in: 1...30)
                    Toggle("Solo buses hacia \(estimation.destination.capitalized)", isOn: $matchDestination)
                    Toggle("Cuenta atrás en pantalla de bloqueo", isOn: $useLiveActivity)
                }

                if threshold >= estimation.minutes {
                    Section {
                        Text("Este bus llega antes de ese margen: te avisaré nada más activarlo.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Nuevo aviso")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Activar") {
                        saving = true
                        Task {
                            await alerts.addAlert(stop: stop, estimation: estimation,
                                                  thresholdMinutes: threshold,
                                                  matchDestination: matchDestination,
                                                  useLiveActivity: useLiveActivity)
                            dismiss()
                        }
                    }
                    .disabled(saving)
                }
            }
        }
    }
}
