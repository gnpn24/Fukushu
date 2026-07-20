import SwiftUI

private enum AppTab: Hashable {
    case today
    case records
    case add
    case timer
    case profile
}

struct RootView: View {
    @State private var selectedTab: AppTab = .today
    @State private var lastContentTab: AppTab = .today
    @State private var showingNewItem = false

    init() {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        let initialTab: AppTab
        if arguments.contains("-open-records") {
            initialTab = .records
        } else if arguments.contains("-open-timer") {
            initialTab = .timer
        } else if arguments.contains("-open-profile") {
            initialTab = .profile
        } else {
            initialTab = .today
        }
        _selectedTab = State(initialValue: initialTab)
        _lastContentTab = State(initialValue: initialTab)
        _showingNewItem = State(initialValue: arguments.contains("-open-add"))
        #endif
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            TodayView(onAdd: { showingNewItem = true })
                .tabItem { Label("今日", systemImage: "sun.max.fill") }
                .tag(AppTab.today)

            RecordsView()
                .tabItem { Label("記録", systemImage: "books.vertical.fill") }
                .tag(AppTab.records)

            Color.clear
                .tabItem { Label("追加", systemImage: "plus.circle.fill") }
                .tag(AppTab.add)

            StudyTimerView()
                .tabItem { Label("タイマー", systemImage: "timer") }
                .tag(AppTab.timer)

            ProfileView()
                .tabItem { Label("マイページ", systemImage: "person.crop.circle.fill") }
                .tag(AppTab.profile)
        }
        .tint(Color.fukushuAccent)
        .onChange(of: selectedTab) { _, newValue in
            if newValue == .add {
                showingNewItem = true
                selectedTab = lastContentTab
            } else {
                lastContentTab = newValue
            }
        }
        .sheet(isPresented: $showingNewItem) {
            NewStudyItemView()
        }
    }
}
