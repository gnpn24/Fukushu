import SwiftData
import SwiftUI

struct TodayView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \StudyItem.createdAt, order: .reverse) private var items: [StudyItem]
    @Query(sort: \StudySession.startedAt, order: .reverse) private var sessions: [StudySession]
    @Query(sort: \ReviewHistory.reviewedAt, order: .reverse) private var histories: [ReviewHistory]
    @Query(sort: \StudyPlan.examDate) private var plans: [StudyPlan]
    @Query(sort: \StudyPlanTask.scheduledDate) private var planTasks: [StudyPlanTask]

    let onAdd: () -> Void

    @State private var showingReview = false
    @State private var showingNewPlan = false
    @State private var showingAIPlanImport = false
    @State private var showingPlans = false

    init(onAdd: @escaping () -> Void) {
        self.onAdd = onAdd
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        _showingReview = State(initialValue: arguments.contains("-open-review"))
        _showingNewPlan = State(initialValue: arguments.contains("-open-new-plan"))
        _showingAIPlanImport = State(initialValue: arguments.contains("-open-ai-plan"))
        _showingPlans = State(
            initialValue: arguments.contains("-open-plans") || arguments.contains("-open-plan-detail")
        )
        #endif
    }

    private var dueItems: [StudyItem] {
        items
            .filter { !$0.isArchived && ($0.nextReviewAt ?? .distantFuture) <= .now }
            .sorted { ($0.nextReviewAt ?? .distantPast) < ($1.nextReviewAt ?? .distantPast) }
    }

    private var recentItems: [StudyItem] {
        Array(items.filter { !$0.isArchived }.prefix(3))
    }

    private var todaySeconds: Int {
        StudyAnalytics.todayDuration(sessions: sessions)
    }

    private var weekSeconds: Int {
        StudyAnalytics.weekDuration(sessions: sessions)
    }

    private var weekStudyDays: Int {
        guard let interval = Calendar.current.dateInterval(of: .weekOfYear, for: .now) else { return 0 }
        return StudyAnalytics.studyDays(items: items, sessions: sessions, in: interval)
    }

    private var reviewsToday: Int {
        histories.filter { Calendar.current.isDateInToday($0.reviewedAt) }.count
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.fukushuBackground.ignoresSafeArea()

                ScrollView {
                    LazyVStack(spacing: 22) {
                        header
                        reviewHero
                        TodayStudyPlanSection(
                            plans: plans,
                            tasks: planTasks,
                            onCreate: { showingNewPlan = true }
                        )

                        if items.isEmpty {
                            gettingStartedSection
                        } else {
                            progressSection
                        }

                        if !recentItems.isEmpty {
                            recentSection
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 30)
                }
                .navigationDestination(isPresented: $showingPlans) {
                    StudyPlansView()
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .fullScreenCover(isPresented: $showingReview) {
            ReviewFlowView(items: dueItems)
        }
        .sheet(isPresented: $showingNewPlan) {
            NewStudyPlanView()
        }
        .sheet(isPresented: $showingAIPlanImport) {
            AIStudyPlanImportView()
        }
        .task {
            StudyPlanScheduler.rebalanceIfNeeded(
                plans: plans,
                tasks: planTasks,
                in: modelContext
            )
        }
    }

    private var gettingStartedSection: some View {
        VStack(spacing: 12) {
            SectionHeading(title: "こんな記録で大丈夫")
            VStack(spacing: 0) {
                gettingStartedRow(icon: "character.book.closed", color: .fukushuAccent, title: "acquire", detail: "獲得する")
                Divider().padding(.leading, 50)
                gettingStartedRow(icon: "book.closed", color: .fukushuMint, title: "使っている参考書", detail: "P.12〜20・30分")
                Divider().padding(.leading, 50)
                gettingStartedRow(icon: "photo", color: .fukushuOrange, title: "ノートの写真", detail: "写真だけでもOK")
            }
            .cardSurface(padding: 16)

            Text("明日になったら、最初の復習をお知らせします。")
                .font(.caption)
                .foregroundStyle(Color.fukushuSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func gettingStartedRow(icon: String, color: Color, title: String, detail: String) -> some View {
        HStack(spacing: 13) {
            Image(systemName: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(color)
                .frame(width: 36, height: 36)
                .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.fukushuInk)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(Color.fukushuSecondary)
            }
            Spacer()
        }
        .padding(.vertical, 11)
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 5) {
                Text(greeting)
                    .font(.largeTitle.weight(.bold))
                    .foregroundStyle(Color.fukushuInk)
                Text(JapaneseDateText.monthDayWeekday(.now))
                    .font(.subheadline)
                    .foregroundStyle(Color.fukushuSecondary)
            }
            Spacer()
            Button(action: onAdd) {
                Image(systemName: "plus")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Color.fukushuAccent, in: Circle())
                    .shadow(color: Color.fukushuAccent.opacity(0.25), radius: 10, y: 5)
            }
            .accessibilityLabel("勉強を記録")
        }
    }

    private var reviewHero: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("今日の復習")
                        .font(.headline)
                        .foregroundStyle(.white.opacity(0.82))

                    if dueItems.isEmpty {
                        Text(items.isEmpty ? "まずは1つ、入れてみよう" : "今日はここまでで大丈夫")
                            .font(.title2.weight(.bold))
                            .foregroundStyle(.white)
                    } else {
                        HStack(alignment: .firstTextBaseline, spacing: 7) {
                            Text("あと \(dueItems.count)件")
                                .font(.system(size: 34, weight: .bold, design: .rounded))
                            Text("だけ")
                                .font(.headline)
                        }
                        .foregroundStyle(.white)
                    }
                }

                Spacer()

                Image(systemName: dueItems.isEmpty ? "checkmark" : "book.pages.fill")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 54, height: 54)
                    .background(.white.opacity(0.17), in: Circle())
            }

            if dueItems.isEmpty {
                Text(items.isEmpty ? "きれいに書かなくても大丈夫。覚えておきたいことを、そのまま残せます。" : completionMessage)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.86))
                    .lineSpacing(3)
            } else if let first = dueItems.first {
                HStack(spacing: 9) {
                    Image(systemName: first.sourceType.icon)
                    Text(first.displayTitle)
                        .lineLimit(1)
                    if let tagName = first.studyTagName {
                        StudyTagBadge(name: tagName, color: first.studyTagColor)
                    }
                    if dueItems.count > 1 {
                        Text("ほか")
                            .foregroundStyle(.white.opacity(0.68))
                    }
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
            }

            Button {
                if dueItems.isEmpty {
                    onAdd()
                } else {
                    showingReview = true
                }
            } label: {
                Label(
                    dueItems.isEmpty ? (items.isEmpty ? "最初の記録を追加" : "勉強を記録") : "復習を始める",
                    systemImage: dueItems.isEmpty ? "plus" : "play.fill"
                )
                .font(.headline)
                .foregroundStyle(Color.fukushuAccent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
        .padding(22)
        .background(
            LinearGradient(
                colors: [Color.fukushuAccent, Color(hex: 0x6B62DE)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 28, style: .continuous)
        )
        .shadow(color: Color.fukushuAccent.opacity(0.22), radius: 18, y: 9)
    }

    private var progressSection: some View {
        VStack(spacing: 13) {
            SectionHeading(title: "今日の積み上げ")

            HStack(spacing: 12) {
                MetricCard(
                    title: "今日の勉強",
                    value: DurationText.compact(todaySeconds),
                    icon: "clock.fill",
                    tint: .fukushuMint
                )
                MetricCard(
                    title: "今日の復習",
                    value: "\(reviewsToday)件",
                    icon: "arrow.clockwise",
                    tint: .fukushuOrange
                )
            }

            HStack(spacing: 12) {
                Image(systemName: "sparkles")
                    .foregroundStyle(Color.fukushuAccent)
                Text(supportiveMessage)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.fukushuInk)
                Spacer()
            }
            .cardSurface(padding: 16)
        }
    }

    private var recentSection: some View {
        VStack(spacing: 12) {
            SectionHeading(title: "最近の記録", subtitle: "今週 \(DurationText.compact(weekSeconds))")
            VStack(spacing: 0) {
                ForEach(Array(recentItems.enumerated()), id: \.element.id) { index, item in
                    NavigationLink {
                        StudyItemDetailView(item: item)
                    } label: {
                        StudyItemRow(item: item)
                            .padding(.vertical, 13)
                    }
                    .buttonStyle(.plain)

                    if index < recentItems.count - 1 {
                        Divider().padding(.leading, 56)
                    }
                }
            }
            .cardSurface(padding: 16)
        }
    }

    private var greeting: String {
        switch Calendar.current.component(.hour, from: .now) {
        case 5..<11: "おはようございます"
        case 11..<18: "こんにちは"
        default: "おつかれさまです"
        }
    }

    private var completionMessage: String {
        if reviewsToday > 0 { return "今日の復習、おつかれさまでした 🎉" }
        return "復習はありません。自分のペースで続けましょう。"
    }

    private var supportiveMessage: String {
        if todaySeconds > 0 {
            return "今日は\(DurationText.compact(todaySeconds))も勉強できました。"
        }
        if reviewsToday > 0 {
            return "今日は\(reviewsToday)件、思い出す時間を作れました。"
        }
        if weekStudyDays > 0 {
            return "今週は\(weekStudyDays)日、勉強に向き合えています。"
        }
        return "1分だけでも、立派な積み上げです。"
    }
}
