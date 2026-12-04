import SwiftUI
import TinselKit

@main
struct TinselApp: App {
    @State private var model = CommandLine.arguments.contains("-demo")
        ? AppModel.demo()
        : AppModel(file: LibraryFile(url: .applicationSupportDirectory.appending(path: "library.json")))

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(model)
                .task { await model.refresh() }
        }
    }
}
