import SwiftUI

@main
struct NothingBudsApp: App {
    @StateObject private var buds = BudsConnection()

    var body: some Scene {
        MenuBarExtra("Buds", systemImage: "earbuds") {
            ContentView()
                .environmentObject(buds)
                .frame(width: 340)
        }
        .menuBarExtraStyle(.window)
    }
}
