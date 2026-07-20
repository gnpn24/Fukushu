import SwiftData
import SwiftUI

struct TodayStudyPlanSection: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \StudyProgressLog.createdAt, order: .reverse) private var progressLogs: [StudyProgressLog]

    let plans: [StudyPlan]
    let tasks: [StudyPlanTask]
    let onCreate: () -> Void

    @State private var selectedTask: StudyPlanTask?

    private var activePlans: [StudyPlan] {
        let today = Calendar.current.startOfDay(for: .now)
        return plans.filter {
            !$0.isArchived && Calendar.current.startOfDay(for: $0.examDate) >= today
        }
    }

    private var activePlanIDs: Set<UUID> {
        Set(activePlans.map(\.id))
    }

    private var todayTasks: [StudyPlanTask] {
        tasks
            .filter {
                guard activePlanIDs.contains($0.planID), let plan = plan(for: $0) else { return false }
                return StudyPlanScheduler.isTaskAvailable($0, for: plan)
            }
            .sorted {
                if $0.isCompleted != $1.isCompleted { return !$0.isCompleted }
                return $0.sortOrder < $1.sortOrder
            }
    }

    private var nextTask: (task: StudyPlanTask, plan: StudyPlan)? {
        tasks
            .compactMap { task in
                guard activePlanIDs.contains(task.planID),
                      !task.isCompleted,
                      task.scheduledDate > .now,
                      let plan = plan(for: task) else { return nil }
                return (task, plan)
            }
            .min { $0.task.scheduledDate < $1.task.scheduledDate }
    }

    private var allActiveTasksCompleted: Bool {
        let activeTasks = tasks.filter { activePlanIDs.contains($0.planID) }
        return !activeTasks.isEmpty && activeTasks.allSatisfy(\.isCompleted)
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(activePlans.contains { $0.scheduleUnit == .week } ? "今日・今週の予定" : "今日の予定")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Color.fukushuInk)
                Spacer()
                NavigationLink {
                    StudyPlansView()
                } label: {
                    Text(activePlans.isEmpty ? "計画を見る" : "すべて見る")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.fukushuAccent)
                }
            }

            if activePlans.isEmpty {
                Button(action: onCreate) {
                    HStack(spacing: 14) {
                        Image(systemName: "calendar.badge.plus")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(Color.fukushuAccent)
                            .frame(width: 46, height: 46)
                            .background(Color.fukushuAccentSoft, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                        VStack(alignment: .leading, spacing: 4) {
                            Text("試験までの計画を作る")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(Color.fukushuInk)
                            Text("日付ごとでも週ごとでも、無理なく提案")
                                .font(.caption)
                                .foregroundStyle(Color.fukushuSecondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Color.secondary.opacity(0.45))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .cardSurface(padding: 16)
            } else if todayTasks.isEmpty {
                HStack(spacing: 13) {
                    Image(systemName: allActiveTasksCompleted ? "checkmark.circle.fill" : "cup.and.saucer.fill")
                        .font(.headline)
                        .foregroundStyle(allActiveTasksCompleted ? Color.fukushuMint : Color.fukushuAccent)
                        .frame(width: 40, height: 40)
                        .background(
                            (allActiveTasksCompleted ? Color.fukushuMintSoft : Color.fukushuAccentSoft),
                            in: Circle()
                        )
                    VStack(alignment: .leading, spacing: 4) {
                        Text(allActiveTasksCompleted ? "計画した分は、すべて完了です" : "今は余白です")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(Color.fukushuInk)
                        Text(emptyScheduleDetail)
                            .font(.caption)
                            .foregroundStyle(Color.fukushuSecondary)
                    }
                    Spacer()
                }
                .cardSurface(padding: 16)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(todayTasks.prefix(3).enumerated()), id: \.element.id) { index, task in
                        StudyPlanTaskRow(
                            task: task,
                            planTitle: plan(for: task)?.title,
                            progressAmount: progressAmount(for: task),
                            onToggle: { toggle(task) },
                            onOpen: { selectedTask = task }
                        )
                        .padding(.vertical, 11)

                        if index < min(todayTasks.count, 3) - 1 {
                            Divider().padding(.leading, 50)
                        }
                    }

                    if todayTasks.count > 3 {
                        Divider()
                        Text("ほか \(todayTasks.count - 3)件も、できる分だけで大丈夫")
                            .font(.caption)
                            .foregroundStyle(Color.fukushuSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 12)
                    }
                }
                .cardSurface(padding: 16)
            }
        }
        .sheet(item: $selectedTask) { task in
            if let plan = plan(for: task) {
                StudyPlanTaskProgressView(task: task, plan: plan)
            }
        }
    }

    private var emptyScheduleDetail: String {
        if allActiveTasksCompleted { return "試験日まで、落ち着いて見直せます。" }
        if let nextTask {
            let dateText = JapaneseDateText.schedule(
                nextTask.task.scheduledDate,
                unit: nextTask.plan.scheduleUnit
            )
            let suffix = nextTask.plan.scheduleUnit == .week ? "の週" : ""
            return "次は\(dateText)\(suffix)。休む時間も計画のうちです。"
        }
        return "予定がずれても、次に開いたときに組み直します。"
    }

    private func plan(for task: StudyPlanTask) -> StudyPlan? {
        activePlans.first { $0.id == task.planID }
    }

    private func toggle(_ task: StudyPlanTask) {
        withAnimation(.easeInOut(duration: 0.2)) {
            task.completedAt = task.isCompleted ? nil : .now
            try? modelContext.save()
        }
    }

    private func progressAmount(for task: StudyPlanTask) -> Int {
        progressLogs
            .filter { $0.planTaskID == task.id }
            .reduce(0) { $0 + $1.amount }
    }
}

struct StudyPlansView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \StudyPlan.examDate) private var plans: [StudyPlan]
    @Query(sort: \StudyPlanTask.scheduledDate) private var tasks: [StudyPlanTask]
    @Query(sort: \StudyProgressLog.createdAt, order: .reverse) private var progressLogs: [StudyProgressLog]

    @State private var showingNewPlan = false
    @State private var showingFirstPlan = false

    init() {
        #if DEBUG
        _showingFirstPlan = State(
            initialValue: ProcessInfo.processInfo.arguments.contains("-open-plan-detail")
        )
        #endif
    }

    private var activePlans: [StudyPlan] {
        let today = Calendar.current.startOfDay(for: .now)
        return plans.filter {
            !$0.isArchived && Calendar.current.startOfDay(for: $0.examDate) >= today
        }
    }

    private var finishedPlans: [StudyPlan] {
        let today = Calendar.current.startOfDay(for: .now)
        return plans.filter {
            $0.isArchived || Calendar.current.startOfDay(for: $0.examDate) < today
        }
    }

    var body: some View {
        ZStack {
            Color.fukushuBackground.ignoresSafeArea()

            if plans.isEmpty {
                VStack(spacing: 22) {
                    EmptyMessage(
                        icon: "calendar.badge.plus",
                        title: "最初の学習計画を作ろう",
                        message: "試験名と日付を入れるだけでも大丈夫。\n日付ごと・週ごとの予定を自動で作ります。"
                    )
                    Button {
                        showingNewPlan = true
                    } label: {
                        Label("計画を作る", systemImage: "plus")
                    }
                    .buttonStyle(FilledActionButtonStyle())
                }
                .padding(.horizontal, 28)
            } else {
                ScrollView {
                    LazyVStack(spacing: 22) {
                        if !activePlans.isEmpty {
                            planSection(title: "取り組んでいる計画", plans: activePlans)
                        }

                        if !finishedPlans.isEmpty {
                            planSection(title: "これまでの計画", plans: finishedPlans)
                        }

                        Text("計画どおりにできない日があっても大丈夫。残りの予定は、次に開いた日に無理なく組み直します。")
                            .font(.caption)
                            .foregroundStyle(Color.fukushuSecondary)
                            .lineSpacing(3)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 32)
                }
            }
        }
        .navigationTitle("学習計画")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showingNewPlan = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("学習計画を追加")
            }
        }
        .sheet(isPresented: $showingNewPlan) {
            NewStudyPlanView()
        }
        .navigationDestination(isPresented: $showingFirstPlan) {
            if let plan = activePlans.first ?? finishedPlans.first {
                StudyPlanDetailView(plan: plan)
            }
        }
        .task {
            StudyPlanScheduler.rebalanceIfNeeded(
                plans: plans,
                tasks: tasks,
                in: modelContext
            )
        }
    }

    private func planSection(title: String, plans: [StudyPlan]) -> some View {
        VStack(spacing: 12) {
            SectionHeading(title: title)
            ForEach(plans) { plan in
                NavigationLink {
                    StudyPlanDetailView(plan: plan)
                } label: {
                    StudyPlanCard(
                        plan: plan,
                        tasks: tasks.filter { $0.planID == plan.id },
                        progressLogs: progressLogs
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private struct StudyPlanCard: View {
    let plan: StudyPlan
    let tasks: [StudyPlanTask]
    let progressLogs: [StudyProgressLog]

    private var completedCount: Int { tasks.filter(\.isCompleted).count }
    private var planColor: StudyTagColor { .suggested(for: plan.title) }

    private var progress: Double {
        guard !tasks.isEmpty else { return 0 }
        let value = tasks.reduce(0.0) { total, task in
            if task.isCompleted { return total + 1 }
            guard let target = task.targetAmount, target > 0 else { return total }
            let amount = progressLogs
                .filter { $0.planTaskID == task.id }
                .reduce(0) { $0 + $1.amount }
            return total + min(1, Double(amount) / Double(target))
        }
        return value / Double(tasks.count)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack(alignment: .top, spacing: 13) {
                Image(systemName: plan.kind.icon)
                    .font(.headline)
                    .foregroundStyle(planColor.color)
                    .frame(width: 42, height: 42)
                    .background(planColor.color.opacity(0.11), in: RoundedRectangle(cornerRadius: 13, style: .continuous))

                VStack(alignment: .leading, spacing: 5) {
                    Text(plan.title)
                        .font(.headline)
                        .foregroundStyle(Color.fukushuInk)
                        .lineLimit(2)
                    Text(planStatusText)
                        .font(.caption)
                        .foregroundStyle(Color.fukushuSecondary)
                }

                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color.secondary.opacity(0.45))
            }

            ProgressView(value: progress)
                .tint(planColor.color)

            HStack {
                Label("\(completedCount)/\(tasks.count)件", systemImage: "checkmark.circle")
                Spacer()
                Label(
                    "\(plan.scheduleUnit.shortTitle)・週\(plan.daysPerWeek)日・\(plan.dailyMinutes)分",
                    systemImage: plan.scheduleUnit.icon
                )
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(Color.fukushuSecondary)
        }
        .cardSurface(padding: 18)
    }

    private var planStatusText: String {
        if plan.isArchived { return "終了した計画" }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let examDay = calendar.startOfDay(for: plan.examDate)
        let days = calendar.dateComponents([.day], from: today, to: examDay).day ?? 0
        if days < 0 { return "\(JapaneseDateText.short(plan.examDate))に終了" }
        if days == 0 { return "今日は試験日です" }
        return "試験まであと\(days)日・\(JapaneseDateText.short(plan.examDate))"
    }
}

struct StudyPlanDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \StudyPlanTask.scheduledDate) private var allTasks: [StudyPlanTask]
    @Query(sort: \StudyProgressLog.createdAt, order: .reverse) private var progressLogs: [StudyProgressLog]
    @Query(sort: \StudyItem.createdAt, order: .reverse) private var studyItems: [StudyItem]

    let plan: StudyPlan

    @State private var showingEdit = false
    @State private var showingAddTask = false
    @State private var showingDeleteConfirmation = false
    @State private var showingRebalancedMessage = false
    @State private var selectedTask: StudyPlanTask?

    private var tasks: [StudyPlanTask] {
        allTasks.filter { $0.planID == plan.id }
    }

    private var completedCount: Int { tasks.filter(\.isCompleted).count }
    private var planColor: StudyTagColor { .suggested(for: plan.title) }
    private var progressLogCount: Int {
        let taskIDs = Set(tasks.map(\.id))
        return progressLogs.filter { taskIDs.contains($0.planTaskID) }.count
    }
    private var overallProgress: Double {
        guard !tasks.isEmpty else { return 0 }
        let value = tasks.reduce(0.0) { total, task in
            if task.isCompleted { return total + 1 }
            guard let target = task.targetAmount, target > 0 else { return total }
            let amount = progressAmount(for: task)
            return total + min(1, Double(amount) / Double(target))
        }
        return value / Double(tasks.count)
    }

    private var remainingGroups: [(date: Date, tasks: [StudyPlanTask])] {
        let remaining = tasks
            .filter { !$0.isCompleted }
            .sorted {
                if $0.scheduledDate != $1.scheduledDate { return $0.scheduledDate < $1.scheduledDate }
                return $0.sortOrder < $1.sortOrder
            }
        let grouped = Dictionary(grouping: remaining) {
            Calendar.current.startOfDay(for: $0.scheduledDate)
        }
        return grouped.keys.sorted().map { ($0, grouped[$0] ?? []) }
    }

    private var completedTasks: [StudyPlanTask] {
        tasks
            .filter(\.isCompleted)
            .sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
    }

    var body: some View {
        ZStack {
            Color.fukushuBackground.ignoresSafeArea()

            ScrollView {
                LazyVStack(spacing: 22) {
                    hero
                    paceCard

                    if tasks.isEmpty {
                        EmptyMessage(
                            icon: "list.bullet.clipboard",
                            title: "やることはまだありません",
                            message: "1つ追加すると、試験日までの予定に入ります。"
                        )
                        .cardSurface()
                    } else if remainingGroups.isEmpty {
                        completedMessage
                    } else {
                        remainingSection
                    }

                    if !completedTasks.isEmpty {
                        completedSection
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 32)
            }
        }
        .navigationTitle("計画の詳細")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        showingEdit = true
                    } label: {
                        Label("計画を調整", systemImage: "slider.horizontal.3")
                    }

                    if !isPastExam {
                        Button {
                            showingAddTask = true
                        } label: {
                            Label("やることを追加", systemImage: "plus")
                        }

                        Button {
                            replanFromToday()
                        } label: {
                            Label(
                                plan.scheduleUnit == .week ? "今週から組み直す" : "今日から組み直す",
                                systemImage: "arrow.triangle.2.circlepath"
                            )
                        }
                    }

                    Button {
                        plan.isArchived.toggle()
                        try? modelContext.save()
                    } label: {
                        Label(plan.isArchived ? "計画を再開" : "計画を終了", systemImage: "archivebox")
                    }

                    Button(role: .destructive) {
                        showingDeleteConfirmation = true
                    } label: {
                        Label("削除", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .sheet(isPresented: $showingEdit) {
            EditStudyPlanView(plan: plan, tasks: tasks)
        }
        .sheet(isPresented: $showingAddTask) {
            AddStudyPlanTasksView(plan: plan, existingTasks: tasks)
        }
        .sheet(item: $selectedTask) { task in
            StudyPlanTaskProgressView(task: task, plan: plan)
        }
        .confirmationDialog(
            "この計画を削除しますか？",
            isPresented: $showingDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("削除", role: .destructive) { deletePlan() }
            Button("キャンセル", role: .cancel) {}
        } message: {
            Text("計画と予定だけを削除します。これまでの勉強記録や復習履歴は残ります。")
        }
        .overlay(alignment: .top) {
            if showingRebalancedMessage {
                Label(
                    plan.scheduleUnit == .week ? "今週からの予定に組み直しました" : "今日からの予定に組み直しました",
                    systemImage: "checkmark.circle.fill"
                )
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 11)
                    .background(Color.fukushuMint, in: Capsule())
                    .shadow(color: Color.black.opacity(0.12), radius: 12, y: 5)
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .task {
            StudyPlanScheduler.rebalanceIfNeeded(
                plans: [plan],
                tasks: tasks,
                in: modelContext
            )
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-open-progress"),
               selectedTask == nil,
               let firstTask = tasks.sorted(by: { $0.sortOrder < $1.sortOrder }).first {
                try? await Task.sleep(for: .milliseconds(450))
                selectedTask = firstTask
            }
            #endif
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 17) {
            Label("\(plan.kind.title)・\(plan.scheduleUnit.title)", systemImage: plan.kind.icon)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.84))

            Text(plan.title)
                .font(.system(size: 29, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)

            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(examCountdown)
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text("試験日 \(JapaneseDateText.short(plan.examDate))")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.76))
                }
                Spacer()
                Text("\(completedCount) / \(tasks.count) 完了")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .background(.white.opacity(0.16), in: Capsule())
            }

            ProgressView(value: overallProgress)
                .tint(.white)
        }
        .padding(22)
        .background(
            LinearGradient(
                colors: [planColor.color, Color.fukushuAccent],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 28, style: .continuous)
        )
        .shadow(color: planColor.color.opacity(0.2), radius: 18, y: 8)
    }

    private var paceCard: some View {
        HStack(spacing: 0) {
            paceMetric(icon: "calendar", value: "週\(plan.daysPerWeek)日", title: "学習ペース")
            Divider().frame(height: 42)
            paceMetric(icon: "clock", value: "\(plan.dailyMinutes)分", title: "1日の目安")
            Divider().frame(height: 42)
            paceMetric(icon: "chart.bar.fill", value: "\(progressLogCount)回", title: "進んだ記録")
        }
        .cardSurface(padding: 16)
    }

    private var remainingSection: some View {
        VStack(spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("これからの予定")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Color.fukushuInk)
                Spacer()
                if !isPastExam {
                    Button("追加") { showingAddTask = true }
                        .font(.subheadline.weight(.semibold))
                }
            }

            ForEach(remainingGroups, id: \.date) { group in
                VStack(alignment: .leading, spacing: 8) {
                    Text(scheduleDateText(group.date))
                        .font(.caption.weight(.bold))
                        .foregroundStyle(
                            StudyPlanScheduler.scheduleAnchor(
                                for: group.date,
                                scheduleUnit: plan.scheduleUnit
                            ) == StudyPlanScheduler.scheduleAnchor(
                                for: .now,
                                scheduleUnit: plan.scheduleUnit
                            )
                                ? Color.fukushuAccent
                                : Color.fukushuSecondary
                        )
                        .padding(.leading, 4)

                    VStack(spacing: 0) {
                        ForEach(Array(group.tasks.enumerated()), id: \.element.id) { index, task in
                            StudyPlanTaskRow(
                                task: task,
                                progressAmount: progressAmount(for: task),
                                onToggle: { toggle(task) },
                                onOpen: { selectedTask = task }
                            )
                                .padding(.vertical, 11)
                            if index < group.tasks.count - 1 {
                                Divider().padding(.leading, 50)
                            }
                        }
                    }
                    .cardSurface(padding: 16)
                }
            }
        }
    }

    private var completedMessage: some View {
        VStack(spacing: 11) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 44))
                .foregroundStyle(Color.fukushuMint)
            Text("計画した分を、すべて進められました")
                .font(.headline)
                .foregroundStyle(Color.fukushuInk)
                .multilineTextAlignment(.center)
            Text("試験日まで、気になるところだけ見直せば大丈夫です。")
                .font(.subheadline)
                .foregroundStyle(Color.fukushuSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .cardSurface()
    }

    private var completedSection: some View {
        VStack(spacing: 12) {
            SectionHeading(title: "できたこと", subtitle: "\(completedTasks.count)件")
            VStack(spacing: 0) {
                ForEach(Array(completedTasks.prefix(8).enumerated()), id: \.element.id) { index, task in
                    StudyPlanTaskRow(
                        task: task,
                        progressAmount: progressAmount(for: task),
                        onToggle: { toggle(task) },
                        onOpen: { selectedTask = task }
                    )
                        .padding(.vertical, 11)
                    if index < min(completedTasks.count, 8) - 1 {
                        Divider().padding(.leading, 50)
                    }
                }
            }
            .cardSurface(padding: 16)
        }
    }

    private func paceMetric(icon: String, value: String, title: String) -> some View {
        VStack(spacing: 5) {
            Image(systemName: icon)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.fukushuAccent)
            Text(value)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Color.fukushuInk)
            Text(title)
                .font(.caption2)
                .foregroundStyle(Color.fukushuSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var isPastExam: Bool {
        Calendar.current.startOfDay(for: plan.examDate) <= Calendar.current.startOfDay(for: .now)
    }

    private var examCountdown: String {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let examDay = calendar.startOfDay(for: plan.examDate)
        let days = calendar.dateComponents([.day], from: today, to: examDay).day ?? 0
        if days < 0 { return "試験日を迎えました" }
        if days == 0 { return "今日は試験日です" }
        return "試験まであと\(days)日"
    }

    private func scheduleDateText(_ date: Date) -> String {
        let calendar = Calendar.current
        if plan.scheduleUnit == .week {
            let weekStart = StudyPlanScheduler.startOfWeek(for: date, calendar: calendar)
            let currentWeek = StudyPlanScheduler.startOfWeek(for: .now, calendar: calendar)
            let nextWeek = calendar.date(byAdding: .day, value: 7, to: currentWeek)
            let range = JapaneseDateText.schedule(weekStart, unit: .week)
            if weekStart == currentWeek { return "今週・できる分だけ（\(range)）" }
            if weekStart == nextWeek { return "来週（\(range)）" }
            return "\(range)の週"
        }
        if calendar.isDateInToday(date) { return "今日・できる分だけ" }
        if calendar.isDateInTomorrow(date) { return "明日" }
        return JapaneseDateText.monthDayWeekday(date)
    }

    private func toggle(_ task: StudyPlanTask) {
        withAnimation(.easeInOut(duration: 0.2)) {
            task.completedAt = task.isCompleted ? nil : .now
            try? modelContext.save()
        }
    }

    private func replanFromToday() {
        StudyPlanScheduler.rebalance(plan: plan, tasks: tasks, in: modelContext)
        withAnimation { showingRebalancedMessage = true }
        Task {
            try? await Task.sleep(for: .seconds(2.2))
            withAnimation { showingRebalancedMessage = false }
        }
    }

    private func deletePlan() {
        let taskIDs = Set(tasks.map(\.id))
        progressLogs
            .filter { taskIDs.contains($0.planTaskID) }
            .forEach(modelContext.delete)
        for item in studyItems where item.studyPlanTaskID.map(taskIDs.contains) == true {
            item.studyPlanTaskID = nil
            item.progressLogID = nil
        }
        tasks.forEach(modelContext.delete)
        modelContext.delete(plan)
        try? modelContext.save()
        dismiss()
    }

    private func progressAmount(for task: StudyPlanTask) -> Int {
        progressLogs
            .filter { $0.planTaskID == task.id }
            .reduce(0) { $0 + $1.amount }
    }
}

struct StudyPlanTaskRow: View {
    let task: StudyPlanTask
    var planTitle: String? = nil
    var progressAmount: Int = 0
    let onToggle: () -> Void
    var onOpen: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onToggle) {
                Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(task.isCompleted ? Color.fukushuMint : Color.fukushuAccent.opacity(0.7))
                    .frame(width: 34, height: 34)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(task.isCompleted ? "未完了に戻す" : "完了にする")

            Button {
                onOpen?()
            } label: {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(task.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(task.isCompleted ? Color.fukushuSecondary : Color.fukushuInk)
                            .strikethrough(task.isCompleted, color: Color.fukushuSecondary)
                            .lineLimit(2)

                        HStack(spacing: 7) {
                            if let planTitle {
                                StudyTagBadge(name: planTitle, color: .suggested(for: planTitle))
                            }
                            Label(task.phase.title, systemImage: task.phase.icon)
                            Text("目安\(task.plannedMinutes)分")
                        }
                        .font(.caption)
                        .foregroundStyle(Color.fukushuSecondary)

                        if progressAmount > 0, let unit = task.progressUnit {
                            HStack(spacing: 8) {
                                Label(progressText(unit: unit), systemImage: "chart.bar.fill")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Color.fukushuAccent)
                                if let target = task.targetAmount {
                                    ProgressView(
                                        value: Double(min(progressAmount, target)),
                                        total: Double(max(1, target))
                                    )
                                    .tint(progressAmount >= target ? Color.fukushuMint : Color.fukushuAccent)
                                    .frame(maxWidth: 76)
                                }
                            }
                        }
                    }
                    Spacer(minLength: 0)
                    if onOpen != nil {
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Color.secondary.opacity(0.38))
                    }
                }
            }
            .buttonStyle(.plain)
            .disabled(onOpen == nil)
        }
        .contentShape(Rectangle())
    }

    private func progressText(unit: StudyProgressUnit) -> String {
        if let target = task.targetAmount {
            return "\(progressAmount)/\(target)\(unit.title)"
        }
        return "\(progressAmount)\(unit.title)進んだ"
    }
}

struct NewStudyPlanView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var kind: StudyPlanKind = .qualification
    @State private var title = ""
    @State private var examDate = Calendar.current.date(byAdding: .day, value: 30, to: .now) ?? .now
    @State private var scheduleUnit: StudyPlanScheduleUnit = .day
    @State private var dailyMinutes = 30
    @State private var daysPerWeek = 4
    @State private var focusText = ""
    @State private var showingAIImport = false

    private let minuteOptions = [10, 15, 20, 30, 45, 60, 90]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Button {
                        showingAIImport = true
                    } label: {
                        HStack(spacing: 13) {
                            Image(systemName: "wand.and.stars")
                                .font(.headline)
                                .foregroundStyle(Color.fukushuAccent)
                                .frame(width: 40, height: 40)
                                .background(Color.fukushuAccentSoft, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            VStack(alignment: .leading, spacing: 3) {
                                Text("AIと計画を作る")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(Color.fukushuInk)
                                Text("3つ答えるだけ。教材は写真でもOK")
                                    .font(.caption)
                                    .foregroundStyle(Color.fukushuSecondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Color.secondary.opacity(0.45))
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                } footer: {
                    Text("目標・ペース・好みをざっくり伝えると、日付ごと・週ごとの合う方をAIが選びます。")
                }

                Section {
                    Picker("種類", selection: $kind) {
                        ForEach(StudyPlanKind.allCases) { option in
                            Text(option.shortTitle).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)

                    TextField(titlePlaceholder, text: $title)
                        .textInputAutocapitalization(.never)

                    DatePicker(
                        "試験日・目標日",
                        selection: $examDate,
                        in: minimumExamDate...,
                        displayedComponents: .date
                    )
                } header: {
                    Text("目標")
                } footer: {
                    Text("まずは試験名と日付だけでも作れます。あとから調整できます。")
                }

                Section {
                    Picker("予定の単位", selection: $scheduleUnit) {
                        ForEach(StudyPlanScheduleUnit.allCases) { unit in
                            Text(unit.shortTitle).tag(unit)
                        }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("予定の決め方")
                } footer: {
                    Text(scheduleUnitDescription)
                }

                Section("無理のないペース") {
                    Picker("勉強する頻度", selection: $daysPerWeek) {
                        ForEach(1...7, id: \.self) { days in
                            Text(days == 7 ? "毎日" : "週\(days)日").tag(days)
                        }
                    }

                    Picker("1日の目安", selection: $dailyMinutes) {
                        ForEach(minuteOptions, id: \.self) { minutes in
                            Text("\(minutes)分").tag(minutes)
                        }
                    }
                }

                Section {
                    TextEditor(text: $focusText)
                        .frame(minHeight: 130)
                        .overlay(alignment: .topLeading) {
                            if focusText.isEmpty {
                                Text(focusPlaceholder)
                                    .foregroundStyle(Color.secondary.opacity(0.55))
                                    .padding(.top, 8)
                                    .padding(.leading, 5)
                                    .allowsHitTesting(false)
                            }
                        }
                } header: {
                    Text("やること（任意）")
                } footer: {
                    Text("1行につき1つ入力すると、順番に分けて予定を作ります。空欄でも大丈夫です。")
                }

                Section("この計画の目安") {
                    Label("試験まで\(daysUntilExam)日", systemImage: "calendar")
                    Label(estimatedScheduleText, systemImage: "checkmark.circle")
                    Label("予定がずれたら自動で再調整", systemImage: "arrow.triangle.2.circlepath")
                        .foregroundStyle(Color.fukushuMint)
                }
            }
            .navigationTitle("学習計画を作る")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("作成") { save() }
                        .fontWeight(.semibold)
                        .disabled(trimmedTitle.isEmpty)
                }
            }
        }
        .sheet(isPresented: $showingAIImport) {
            AIStudyPlanImportView(onCreated: { dismiss() })
        }
    }

    private var minimumExamDate: Date {
        Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: .now)) ?? .now
    }

    private var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var daysUntilExam: Int {
        Calendar.current.dateComponents(
            [.day],
            from: Calendar.current.startOfDay(for: .now),
            to: Calendar.current.startOfDay(for: examDate)
        ).day ?? 0
    }

    private var estimatedScheduleCount: Int {
        StudyPlanScheduler.scheduleDates(
            from: .now,
            until: examDate,
            daysPerWeek: daysPerWeek,
            scheduleUnit: scheduleUnit
        ).count
    }

    private var estimatedScheduleText: String {
        switch scheduleUnit {
        case .day: "約\(estimatedScheduleCount)回の学習日"
        case .week: "約\(estimatedScheduleCount)週間の計画"
        }
    }

    private var scheduleUnitDescription: String {
        switch scheduleUnit {
        case .day:
            "取り組む日を決め、その日に表示します。生活リズムが決まっている人に向いています。"
        case .week:
            "月〜日の間はいつでも表示します。予定が変わりやすくても、自分のペースで進められます。"
        }
    }

    private var titlePlaceholder: String {
        switch kind {
        case .qualification: "例：簿記3級、英語検定"
        case .schoolExam: "例：2学期期末テスト"
        case .other: "例：英会話の発表"
        }
    }

    private var focusPlaceholder: String {
        switch kind {
        case .qualification:
            "例：\n参考書 第1章\n参考書 第2章\n過去問 1回分"
        case .schoolExam:
            "例：\n数学 ワークP.20〜35\n英語 Unit 4\n理科 化学反応式"
        case .other:
            "例：\n基礎を確認\n練習問題\n仕上げの見直し"
        }
    }

    private func save() {
        let plan = StudyPlan(
            title: trimmedTitle,
            kind: kind,
            examDate: Calendar.current.startOfDay(for: examDate),
            scheduleUnit: scheduleUnit,
            dailyMinutes: dailyMinutes,
            daysPerWeek: daysPerWeek
        )
        modelContext.insert(plan)

        let areas = StudyPlanScheduler.focusAreas(from: focusText, fallbackTitle: trimmedTitle)
        let drafts = StudyPlanScheduler.makeDrafts(
            planTitle: trimmedTitle,
            focusAreas: areas,
            startDate: .now,
            examDate: examDate,
            daysPerWeek: daysPerWeek,
            dailyMinutes: dailyMinutes,
            scheduleUnit: scheduleUnit
        )
        for draft in drafts {
            modelContext.insert(
                StudyPlanTask(
                    planID: plan.id,
                    title: draft.title,
                    scheduledDate: draft.scheduledDate,
                    plannedMinutes: draft.plannedMinutes,
                    phase: draft.phase,
                    sortOrder: draft.sortOrder,
                    progressUnit: draft.progressUnit,
                    targetAmount: draft.targetAmount
                )
            )
        }
        try? modelContext.save()
        dismiss()
    }
}

private struct EditStudyPlanView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let plan: StudyPlan
    let tasks: [StudyPlanTask]

    @State private var title: String
    @State private var kind: StudyPlanKind
    @State private var examDate: Date
    @State private var scheduleUnit: StudyPlanScheduleUnit
    @State private var dailyMinutes: Int
    @State private var daysPerWeek: Int

    private let minuteOptions = [10, 15, 20, 30, 45, 60, 90]

    init(plan: StudyPlan, tasks: [StudyPlanTask]) {
        self.plan = plan
        self.tasks = tasks
        _title = State(initialValue: plan.title)
        _kind = State(initialValue: plan.kind)
        _examDate = State(initialValue: plan.examDate)
        _scheduleUnit = State(initialValue: plan.scheduleUnit)
        _dailyMinutes = State(initialValue: plan.dailyMinutes)
        _daysPerWeek = State(initialValue: plan.daysPerWeek)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("目標") {
                    Picker("種類", selection: $kind) {
                        ForEach(StudyPlanKind.allCases) { option in
                            Text(option.title).tag(option)
                        }
                    }
                    TextField("試験名・目標", text: $title)
                    DatePicker(
                        "試験日・目標日",
                        selection: $examDate,
                        in: Calendar.current.startOfDay(for: .now)...,
                        displayedComponents: .date
                    )
                }

                Section("ペース") {
                    Picker("予定の単位", selection: $scheduleUnit) {
                        ForEach(StudyPlanScheduleUnit.allCases) { unit in
                            Text(unit.title).tag(unit)
                        }
                    }
                    Picker("勉強する頻度", selection: $daysPerWeek) {
                        ForEach(1...7, id: \.self) { days in
                            Text(days == 7 ? "毎日" : "週\(days)日").tag(days)
                        }
                    }
                    Picker("1日の目安", selection: $dailyMinutes) {
                        ForEach(minuteOptions, id: \.self) { minutes in
                            Text("\(minutes)分").tag(minutes)
                        }
                    }
                }

                Section {
                    Label(
                        scheduleUnit == .week
                            ? "未完了の予定だけを、今週から週ごとに組み直します。"
                            : "未完了の予定だけを、今日から日付ごとに組み直します。",
                        systemImage: "arrow.triangle.2.circlepath"
                    )
                        .font(.subheadline)
                        .foregroundStyle(Color.fukushuSecondary)
                }
            }
            .navigationTitle("計画を調整")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .fontWeight(.semibold)
                        .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private func save() {
        plan.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        plan.kind = kind
        plan.examDate = Calendar.current.startOfDay(for: examDate)
        plan.scheduleUnit = scheduleUnit
        plan.dailyMinutes = dailyMinutes
        plan.daysPerWeek = daysPerWeek
        StudyPlanScheduler.rebalance(plan: plan, tasks: tasks, in: modelContext)
        try? modelContext.save()
        dismiss()
    }
}

private struct AddStudyPlanTasksView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let plan: StudyPlan
    let existingTasks: [StudyPlanTask]

    @State private var text = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextEditor(text: $text)
                        .frame(minHeight: 150)
                        .overlay(alignment: .topLeading) {
                            if text.isEmpty {
                                Text("例：\n苦手な章をもう一度\n模擬試験 第2回")
                                    .foregroundStyle(Color.secondary.opacity(0.55))
                                    .padding(.top, 8)
                                    .padding(.leading, 5)
                                    .allowsHitTesting(false)
                            }
                        }
                } header: {
                    Text("追加すること")
                } footer: {
                    Text(
                        plan.scheduleUnit == .week
                            ? "1行につき1つ追加します。残りの予定と一緒に、今週から組み直します。"
                            : "1行につき1つ追加します。残りの予定と一緒に、今日から組み直します。"
                    )
                }
            }
            .navigationTitle("やることを追加")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("追加") { save() }
                        .fontWeight(.semibold)
                        .disabled(lines.isEmpty)
                }
            }
        }
    }

    private var lines: [String] {
        text
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private func save() {
        let startOrder = (existingTasks.map(\.sortOrder).max() ?? -1) + 1
        let newTasks = lines.enumerated().map { offset, title in
            let progressGoal = StudyProgressEstimator.infer(from: title)
            return StudyPlanTask(
                planID: plan.id,
                title: title,
                scheduledDate: StudyPlanScheduler.scheduleAnchor(
                    for: .now,
                    scheduleUnit: plan.scheduleUnit
                ),
                plannedMinutes: plan.dailyMinutes,
                phase: .learn,
                sortOrder: startOrder + offset,
                progressUnit: progressGoal?.unit,
                targetAmount: progressGoal?.targetAmount
            )
        }
        newTasks.forEach(modelContext.insert)
        StudyPlanScheduler.rebalance(
            plan: plan,
            tasks: existingTasks + newTasks,
            in: modelContext
        )
        try? modelContext.save()
        dismiss()
    }
}
