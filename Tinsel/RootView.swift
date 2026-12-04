import SwiftUI
import TinselKit

struct RootView: View {
    @Environment(AppModel.self) private var model
    @State private var studio = Studio()

    var body: some View {
        @Bindable var model = model
        TabView {
            Tab("Lights", systemImage: "lightbulb.2.fill") {
                LightsSplitView()
            }
            Tab("Studio", systemImage: "wand.and.sparkles") {
                NavigationStack { StudioView() }
            }
            Tab("Map", systemImage: "cube.transparent") {
                NavigationStack { MapList() }
            }
        }
        .environment(studio)
        .tint(.accentPrimary)
        .alert("Something Went Wrong", isPresented: Binding(get: { model.problem != nil }, set: { if !$0 { model.problem = nil } })) {
            Button("OK") {}
        } message: {
            Text(model.problem ?? "")
        }
    }
}

struct LightsSplitView: View {
    @State private var selection: Target?
    @State private var columns = NavigationSplitViewVisibility.all
    @State private var landscape = false

    var body: some View {
        NavigationSplitView(columnVisibility: $columns) {
            LightsList(selection: $selection)
                .navigationSplitViewColumnWidth(min: 320, ideal: 360, max: 420)
        } detail: {
            if let selection {
                ControlView(target: selection)
                    .id(selection)
            } else if !landscape && columns == .all {
                Color.surfacePage.ignoresSafeArea()
            } else {
                ContentUnavailableView(
                    "Choose a Light", systemImage: "lightbulb.2",
                    description: Text("Pick a light or group to see it in 3D and control it."))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.surfacePage)
            }
        }
        .navigationSplitViewStyle(.balanced)
        .onChange(of: selection) { showListUnlessChosen() }
        .onGeometryChange(for: Bool.self) { $0.size.width > $0.size.height } action: {
            landscape = $0
            showListUnlessChosen()
        }
    }

    /// Shows the list until a light is chosen, then leaves it to the system, which puts it beside the light
    /// when there's room and hides it when there isn't. Closing the list hides it until it's reset here,
    /// even when there's room for it after rotating.
    private func showListUnlessChosen() {
        columns = selection == nil ? .all : .automatic
    }
}
