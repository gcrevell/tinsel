import SwiftUI
import TinselKit

/// The layout worked out from each side of the tree, to look over before it's written to the lights.
struct MapReview: View {
    @Environment(AppModel.self) private var model
    let target: Target
    let views: [MappingView]
    let layout: MappedLayout
    let close: () -> Void
    @State private var saving = false
    @State private var failure: String?

    var body: some View {
        let colors = colors
        NavigationStack {
            GeometryReader { geometry in
                VStack(spacing: 0) {
                    TimelineView(.animation(minimumInterval: 1 / 30)) { context in
                        InteractiveStage(points: layout.stage, colors: colors, spins: true, date: context.date)
                    }
                    .background(Color.stage)
                    .clipShape(.rect(cornerRadius: 22))
                    .overlay(alignment: .topLeading) {
                        Label("New layout", systemImage: "cube.transparent")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(.black.opacity(0.5), in: .capsule)
                            .padding(12)
                    }
                    .frame(height: geometry.size.height * 0.4)
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    List {
                        Section { summary }
                            .panelRow()
                        Section {
                            Button(saving ? "Saving…" : "Save to Lights", systemImage: "square.and.arrow.down") { saving = true }
                                .buttonStyle(PrimaryButtonStyle())
                                .disabled(saving)
                                .listRowInsets(EdgeInsets())
                                .listRowBackground(Color.clear)
                        } footer: {
                            if let failure {
                                Label(failure, systemImage: "exclamationmark.triangle.fill")
                                    .foregroundStyle(Color.stateWarning)
                                    .padding(.top, 6)
                            }
                        }
                    }
                    .themedListBackground()
                    .listSectionSpacing(.compact)
                }
            }
            .background(Color.surfacePage)
            .navigationTitle("Review Map")
            .navigationSubtitle("\(model.name(of: target)) · \(views.count) sides")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Discard", systemImage: "xmark", action: close)
                        .disabled(saving)
                }
            }
        }
        .task(id: saving) { if saving { await save() } }
    }

    private var summary: some View {
        let unseen = layout.seenFrom.count { $0 == nil }
        let note = switch unseen {
        case 0: "Every LED was seen from at least one side."
        case 1: "1 wasn't seen from any side, so Tinsel placed it between its neighbors."
        default: "\(unseen) weren't seen from any side, so Tinsel placed them between their neighbors."
        }
        return VStack(alignment: .leading, spacing: 4) {
            Text("\(layout.points.count - unseen) of \(layout.points.count) LEDs seen")
                .font(.title3.weight(.semibold).monospacedDigit())
            Text(note)
                .font(.subheadline)
                .foregroundStyle(Color.textSecondary)
        }
        .padding(.vertical, 4)
    }

    /// Each LED lit, and gray where no side saw it.
    private var colors: [UInt8] {
        layout.seenFrom.flatMap { $0 == nil ? [0x5E, 0x5E, 0x68] : [0xFF, 0xD9, 0xA8] }
    }

    private func save() async {
        failure = nil
        do {
            try await model.saveLayout(layout, for: target)
            close()
        } catch {
            (failure, saving) = (error.localizedDescription, false)
        }
    }
}
