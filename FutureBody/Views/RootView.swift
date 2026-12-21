import SwiftUI

struct RootView: View {
    private enum Destination { case today, log, team }
    @EnvironmentObject private var store: WorkoutStore
    @State private var selection = Destination.today

    var body: some View {
        TabView(selection: $selection) {
            NavigationStack {
                TodayView { selection = .log }
            }
            .tabItem { Label("今日", systemImage: "sun.max") }
            .tag(Destination.today)

            NavigationStack {
                ProgressViewScreen { selection = .today }
            }
            .tabItem { Label("記録", systemImage: "calendar") }
            .tag(Destination.log)

            if store.hasCloudConfiguration {
                NavigationStack {
                    TeamView()
                }
                .tabItem { Label("仲間", systemImage: "person.2") }
                .tag(Destination.team)
            }
        }
    }
}
