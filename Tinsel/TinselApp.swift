import SwiftUI
import TinselKit

@main
struct TinselApp: App {
    @State private var model = TinselApp.makeModel(arguments: CommandLine.arguments)

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .task { await model.refresh() }
        }
    }

    private static func makeModel(arguments: [String]) -> AppModel {
        guard arguments.contains("-demo") else {
            return AppModel(file: LibraryFile(url: .applicationSupportDirectory.appending(path: "library.json")))
        }
        let unplugged = zip(arguments, arguments.dropFirst()).filter { $0.0 == "-unplug" }.map(\.1)
        return .demo(unplugged: Set(unplugged), addingLights: !arguments.contains("-no-lights"))
    }
}
