import SwiftUI

@main
struct OMLXStatusApp: App {
    var body: some Scene {
        MenuBarExtra("OMLX Status", systemImage: "bolt.horizontal") {
            Text("OMLX Status")
        }
        .menuBarExtraStyle(.window)
    }
}
