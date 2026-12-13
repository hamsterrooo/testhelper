import SwiftUI

@main
struct SpikeApp: App {
    // Sesja musi byc aktywowana juz przy starcie, tez gdy system budzi aplikacje w tle.
    init() { _ = Spike.shared }

    var body: some Scene {
        WindowGroup { ContentView() }
    }
}
