import SwiftData
import SwiftUI

@main
struct FukushuApp: App {
    @State private var timerStore = StudyTimerStore()

    private let modelContainer: ModelContainer = {
        let schema = Schema([
            StudyItem.self,
            ReviewHistory.self,
            StudySession.self,
            StudyPlan.self,
            StudyPlanTask.self,
            StudyProgressLog.self,
            StudyMaterial.self
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("データベースを開けませんでした: \(error.localizedDescription)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            AppBootstrapView()
                .environment(timerStore)
                .preferredColorScheme(nil)
        }
        .modelContainer(modelContainer)
    }
}

private struct AppBootstrapView: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage("hasSeenFirstRunIntroduction") private var hasSeenFirstRunIntroduction = false

    var body: some View {
        Group {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-open-demo") {
                NavigationStack {
                    FukushuDemoView()
                }
            } else if shouldShowFirstRunIntroduction {
                FirstRunOnboardingView {
                    hasSeenFirstRunIntroduction = true
                }
            } else {
                RootView()
            }
            #else
            if shouldShowFirstRunIntroduction {
                FirstRunOnboardingView {
                    hasSeenFirstRunIntroduction = true
                }
            } else {
                RootView()
            }
            #endif
        }
            .task {
                #if DEBUG
                PreviewDataSeeder.seedIfRequested(in: modelContext)
                #endif
            }
    }

    private var shouldShowFirstRunIntroduction: Bool {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-seed-sample-data") || arguments.contains("-skip-onboarding") {
            return false
        }
        #endif
        return !hasSeenFirstRunIntroduction
    }
}
