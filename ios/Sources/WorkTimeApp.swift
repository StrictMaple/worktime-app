import SwiftUI

@main
struct WorkTimeApp: App {
    @StateObject private var store = WorkStore()

    var body: some Scene {
        WindowGroup {
            MainTabs()
                .environmentObject(store)
                .preferredColorScheme(nil)
        }
    }
}

struct MainTabs: View {
    var body: some View {
        TabView {
            HomeScreen()
                .tabItem { Label("打卡", systemImage: "clock") }
            CalendarScreen()
                .tabItem { Label("月曆", systemImage: "calendar") }
        }
        .tint(.green)
    }
}
