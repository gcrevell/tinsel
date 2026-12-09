import SwiftUI
import TinselKit

/// The layout worked out from each scan of the tree, to look over before it's written to the lights.
struct MapReview: View {
    @Environment(AppModel.self) private var model
    let target: Target
    let views: [MappingView]
    let layout: MappedLayout
    let close: () -> Void
    let retake: (Int) -> Void
    let addScan: () -> Void
    let remove: (Int) async throws -> Void
    @State private var saving = false
    @State private var removing: Int?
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
                        Section("Scans") {
                            ForEach(views.indices, id: \.self, content: row)
                        }
                        .panelRow()
                        Section {
                            Button(saving ? "Saving…" : "Save to Lights", systemImage: "square.and.arrow.down") { saving = true }
                                .buttonStyle(PrimaryButtonStyle())
                                .disabled(saving || removing != nil)
                                .listRowInsets(EdgeInsets())
                                .listRowBackground(Color.clear)
                        } footer: {
                            Group {
                                if let failure {
                                    Label(failure, systemImage: "exclamationmark.triangle.fill")
                                        .foregroundStyle(Color.stateWarning)
                                } else {
                                    Label(keepsOldLayout, systemImage: "clock.arrow.circlepath")
                                }
                            }
                            .padding(.top, 6)
                        }
                    }
                    .themedListBackground()
                    .listSectionSpacing(.compact)
                }
            }
            .background(Color.surfacePage)
            .navigationTitle("Review Map")
            .navigationSubtitle("\(model.name(of: target)) · \(views.count) scans")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Discard", systemImage: "xmark", action: close)
                        .disabled(saving)
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Add Scan", systemImage: "plus", action: addScan)
                        .disabled(saving || removing != nil)
                }
            }
        }
        .task(id: saving) { if saving { await save() } }
        .task(id: removing) {
            guard let index = removing else { return }
            failure = nil
            do {
                try await remove(index)
            } catch {
                failure = error.localizedDescription
            }
            removing = nil
        }
    }

    private var summary: some View {
        let unseen = layout.seenFrom.count { $0 == nil }
        let note = switch unseen {
        case 0: "Every LED was seen by at least one scan."
        case 1: "1 wasn't seen by any scan, so Tinsel placed it between its neighbors. It's lit red on the tree."
        default: "\(unseen) weren't seen by any scan, so Tinsel placed them between their neighbors. They're lit red on the tree."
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

    private var keepsOldLayout: String {
        let names = model.members(of: target).map(\.name)
        let keeps = names.count == 1 ? "keeps its" : "keep their"
        return "\(names.formatted(.list(type: .and))) \(keeps) old layout too, so you can restore it from Map if this one looks wrong."
    }

    private func row(_ index: Int) -> some View {
        let view = views[index]
        let found = view.spots.count { $0 != nil }
        return HStack(spacing: 12) {
            Circle()
                .fill(view.side.color)
                .frame(width: 10, height: 10)
            VStack(alignment: .leading, spacing: 1) {
                Text("Scan \(index + 1)")
                Text("From the \(view.side.title.lowercased())")
                    .font(.caption)
                    .foregroundStyle(Color.textSecondary)
            }
            Spacer()
            ProgressView(value: Double(found), total: Double(max(view.spots.count, 1)))
                .tint(view.side.color)
                .frame(width: 90)
            Text("\(found) found")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(Color.textSecondary)
                .frame(minWidth: 78, alignment: .trailing)
            Menu {
                Button("Retake Scan \(index + 1)", systemImage: "camera") { retake(index) }
                Button("Remove Scan \(index + 1)", systemImage: "trash", role: .destructive) { removing = index }
                    .disabled(!views.enumerated().filter { $0.offset != index }.map(\.element).seeBothWays)
            } label: {
                Image(systemName: "ellipsis").frame(width: 24, height: 24)
            }
            .accessibilityLabel("Options for Scan \(index + 1)")
            .disabled(saving || removing != nil)
        }
    }

    /// Each LED in the color of the side of the scan that saw it most clearly, or gray where none did.
    private var colors: [UInt8] {
        layout.seenFrom.flatMap { side -> [UInt8] in
            let (hex, scale) = side.map { ($0.glow, 0.85) } ?? (0x5E5E68, 1)
            return [hex >> 16, hex >> 8, hex].map { UInt8(Double($0 & 0xFF) * scale) }
        }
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

extension Side {
    /// The side's color in a review: `glow` on the stage, and `color` in the list.
    var glow: UInt32 {
        switch self {
        case .front: 0x00DDF4
        case .right: 0xFF59E4
        case .back: 0xC3FF90
        case .left: 0xFFCB36
        }
    }

    var color: Color {
        switch self {
        case .front: .synCyan
        case .right: .synMagenta
        case .back: .synLime
        case .left: .synAmber
        }
    }
}
