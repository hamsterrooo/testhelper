import SwiftUI

struct ContentView: View {
    @ObservedObject private var spike = Spike.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                Text(spike.state)
                    .font(.system(size: 11, design: .monospaced))
                Button("Ping msg") { spike.ping(via: "msg") }
                Button("Ping userInfo") { spike.ping(via: "info") }
                Button("Ping ctx") { spike.ping(via: "ctx") }
                Button("Odswiez stan") { spike.refresh() }
                Button("Wyczysc log") { spike.clear() }
                ForEach(Array(spike.lines.reversed().enumerated()), id: \.offset) { _, line in
                    Text(line)
                        .font(.system(size: 10, design: .monospaced))
                }
            }
            .padding(8)
        }
    }
}
