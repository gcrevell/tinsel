import SwiftUI

struct ContentView: View {
    var body: some View {
        ContentUnavailableView("Tinsel", systemImage: "sparkles", description: Text("Lights will show here."))
    }
}

#Preview {
    ContentView()
}
