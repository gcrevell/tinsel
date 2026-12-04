import SwiftUI
import TinselKit

struct AddLightSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var address = ""
    @State private var adding = false
    @State private var problem: String?
    @FocusState private var typing: Bool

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
                            .focused($typing)
                            .onSubmit { Task { await add() } }
                    }
                } footer: {
                    Text("The Twinkly app shows it under the light's settings, and so does your router's list of devices.")
                }
                .panelRow()
                if adding {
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
            }
            .themedListBackground()
            .disabled(adding)
            .navigationTitle("Add Light")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add", systemImage: "checkmark") { Task { await add() } }
                        .buttonStyle(.glassProminent)
                        .disabled(address.trimmingCharacters(in: .whitespaces).isEmpty || adding)
                }
            }
            .onAppear { typing = true }
        }
        .tint(.accentPrimary)
    }

    private func add() async {
        guard !adding else { return }
        adding = true
        problem = nil
        do {
            _ = try await model.addLight(host: address)
            dismiss()
        } catch {
            problem = error.localizedDescription
        }
        adding = false
    }
}
