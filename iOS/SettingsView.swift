import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Heart data", selection: $model.dataSource) {
                        ForEach(DataSource.allCases) { source in
                            Text(source.title).tag(source)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Theme.card)

                    Text(model.monitor.status)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.secondary)
                        .listRowBackground(Theme.card)
                } header: {
                    Text("Heart data")
                } footer: {
                    Text("Demo data simulates readings so you can try everything without an Apple Watch.")
                }

                Section {
                    Toggle("Start a reset on stress spikes", isOn: $model.autoReset)
                        .tint(Theme.toggleOn)
                        .listRowBackground(Theme.card)
                    Toggle("Breath tone", isOn: $model.toneEnabled)
                        .tint(Theme.toggleOn)
                        .listRowBackground(Theme.card)
                } header: {
                    Text("Reset")
                } footer: {
                    Text("The breath tone rises as you breathe in and falls as you breathe out. Headphones work best.")
                }

                Section {
                    Button("Show the intro again") {
                        dismiss()
                        model.hasOnboarded = false
                    }
                    .foregroundStyle(Color.white)
                    .listRowBackground(Theme.card)
                } footer: {
                    Text("Resonance is a wellbeing tool, not a medical device. It doesn't diagnose or treat any condition. If anxiety is affecting your daily life, talk to a doctor or counsellor.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
