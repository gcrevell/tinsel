import SwiftUI
import TinselKit

struct AddLightSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var address = ""
    @State private var adding: Task<Void, Never>?
    @State private var problem: String?
    @State private var found: [DiscoveredLight]?
    @State private var couldntLook: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent("IP Address") {
                        TextField("10.0.0.21", text: $address)
                            .font(.body.monospaced())
                            .keyboardType(.numbersAndPunctuation)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .multilineTextAlignment(.trailing)
                            .onSubmit(add)
                    }
                } footer: {
                    Text("The Twinkly app shows it under the light's settings, and so does your router's list of devices.")
                }
                .panelRow()
                if adding != nil {
                    Section {
                        Label {
                            Text("Looking for a light at \(address)…")
                        } icon: {
                            ProgressView()
                        }
                    }
                    .panelRow()
                } else if let problem {
                    Section {
                        Label(problem, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(Color.stateError)
                    }
                    .panelRow()
                }
                foundLights
            }
            .themedListBackground()
            .disabled(adding != nil)
            .navigationTitle("Add Light")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add", systemImage: "checkmark", action: add)
                        .buttonStyle(.glassProminent)
                        .disabled(address.trimmingCharacters(in: .whitespaces).isEmpty || adding != nil)
                }
            }
            .onDisappear { adding?.cancel() }
        }
        .tint(.accentPrimary)
    }

    private var foundLights: some View {
        Section {
            if let found {
                ForEach(found, id: \.address) { light in
                    Button { address = light.address } label: {
                        HStack(spacing: 12) {
                            IconTile(systemImage: "lightbulb.led.wide.fill", tint: .stateInfo)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(light.name).foregroundStyle(Color.textPrimary)
                                Text(light.address)
                                    .font(.subheadline.monospacedDigit())
                                    .foregroundStyle(Color.textSecondary)
                            }
                            Spacer()
                            if address == light.address {
                                Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Color.accentPrimary)
                            }
                        }
                    }
                    .accessibilityAddTraits(address == light.address ? .isSelected : [])
                }
            } else {
                Label { Text("Looking for lights…") } icon: { ProgressView() }
            }
        } header: {
            Text("Found on This Network")
        } footer: {
            if let couldntLook {
                Text("Tinsel couldn't look for lights. \(couldntLook)")
            } else if found?.isEmpty == true {
                Text("No other lights answered. Check that they're switched on and on the same Wi-Fi as this device.")
            }
        }
        .panelRow()
        .task {
            do {
                found = try await model.lightsToAdd()
            } catch {
                found = []
                couldntLook = error.localizedDescription
            }
        }
    }

    private func add() {
        guard adding == nil else { return }
        problem = nil
        adding = Task {
            do {
                try await model.addLight(host: address)
                dismiss()
            } catch {
                problem = error.localizedDescription
            }
            adding = nil
        }
    }
}
