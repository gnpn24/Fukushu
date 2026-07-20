import SwiftData
import SwiftUI

private enum RecordFilter: String, CaseIterable, Identifiable {
    case all = "すべて"
    case due = "復習待ち"
    case completed = "完了"

    var id: String { rawValue }
}

struct RecordsView: View {
    @Query(sort: \StudyItem.createdAt, order: .reverse) private var items: [StudyItem]

    @State private var searchText = ""
    @State private var filter: RecordFilter = .all
    @State private var selectedStudyTag: String?

    private var studyTagOptions: [StudyTagOption] {
        StudyTagOption.recent(items: items)
    }

    private var filteredItems: [StudyItem] {
        items.filter { item in
            let matchesFilter: Bool
            switch filter {
            case .all:
                matchesFilter = !item.isArchived
            case .due:
                matchesFilter = !item.isArchived && (item.nextReviewAt ?? .distantFuture) <= .now
            case .completed:
                matchesFilter = item.nextReviewAt == nil || item.isArchived
            }

            guard matchesFilter else { return false }
            if let selectedStudyTag,
               item.studyTagName?.localizedCaseInsensitiveCompare(selectedStudyTag) != .orderedSame {
                return false
            }
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !query.isEmpty else { return true }
            return [
                item.title,
                item.memo,
                item.word,
                item.meaning,
                item.bookTitle,
                item.originalText,
                item.sourceURL,
                item.studyTagName
            ]
            .compactMap { $0 }
            .contains { $0.localizedCaseInsensitiveContains(query) }
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.fukushuBackground.ignoresSafeArea()

                VStack(spacing: 12) {
                    VStack(spacing: 12) {
                        TopLevelHeader(title: "記録")
                        searchField

                        if !studyTagOptions.isEmpty {
                            studyTagFilter
                        }

                        if !items.isEmpty {
                            Picker("表示", selection: $filter) {
                                ForEach(RecordFilter.allCases) { option in
                                    Text(option.rawValue).tag(option)
                                }
                            }
                            .pickerStyle(.segmented)
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 8)

                    if items.isEmpty {
                        EmptyMessage(
                            icon: "books.vertical",
                            title: "記録はまだありません",
                            message: "きれいに整理しなくても大丈夫。\n勉強したことを、そのまま入れてみましょう。"
                        )
                        .padding(.horizontal, 28)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else if filteredItems.isEmpty {
                        EmptyMessage(
                            icon: "magnifyingglass",
                            title: "見つかりませんでした",
                            message: "検索する言葉や表示条件を変えてみてください。"
                        )
                        .padding(.horizontal, 28)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        List(filteredItems) { item in
                            NavigationLink {
                                StudyItemDetailView(item: item)
                            } label: {
                                StudyItemRow(item: item, showsDisclosureIndicator: false)
                                    .padding(.vertical, 6)
                            }
                            .listRowBackground(Color.fukushuSurface)
                            .listRowSeparatorTint(Color.secondary.opacity(0.14))
                        }
                        .scrollContentBackground(.hidden)
                        .listStyle(.plain)
                    }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var studyTagFilter: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button {
                    selectedStudyTag = nil
                } label: {
                    Text("全タグ")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(selectedStudyTag == nil ? .white : Color.fukushuSecondary)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(
                            selectedStudyTag == nil ? Color.fukushuAccent : Color.fukushuSurface,
                            in: Capsule()
                        )
                }
                .buttonStyle(.plain)

                ForEach(studyTagOptions) { option in
                    Button {
                        selectedStudyTag = option.name
                    } label: {
                        StudyTagBadge(name: option.name, color: option.color)
                            .overlay {
                                if selectedStudyTag?.localizedCaseInsensitiveCompare(option.name) == .orderedSame {
                                    Capsule()
                                        .stroke(option.color.color.opacity(0.75), lineWidth: 1.5)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.body.weight(.semibold))
                .foregroundStyle(Color.fukushuSecondary)

            TextField("タイトル・メモ・タグを検索", text: $searchText)
                .foregroundStyle(Color.fukushuInk)
                .submitLabel(.search)

            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Color.fukushuSecondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("検索を消去")
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 48)
        .background(
            Color.secondary.opacity(0.10),
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
    }
}

struct StudyItemDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \ReviewHistory.reviewedAt, order: .reverse) private var histories: [ReviewHistory]
    @Query(sort: \StudySession.startedAt, order: .reverse) private var sessions: [StudySession]
    @Query(sort: \StudyPlanTask.createdAt, order: .reverse) private var planTasks: [StudyPlanTask]
    @Query(sort: \StudyPlan.createdAt, order: .reverse) private var plans: [StudyPlan]

    let item: StudyItem

    @State private var showingEdit = false
    @State private var showingDeleteConfirmation = false

    private var itemHistories: [ReviewHistory] {
        histories.filter { $0.studyItemID == item.id }
    }

    private var itemSessions: [StudySession] {
        sessions.filter { $0.studyItemID == item.id }
    }

    private var totalSeconds: Int {
        itemSessions.reduce(0) { $0 + $1.durationSeconds }
    }

    private var linkedTask: StudyPlanTask? {
        guard let taskID = item.studyPlanTaskID else { return nil }
        return planTasks.first { $0.id == taskID }
    }

    private var linkedPlan: StudyPlan? {
        guard let linkedTask else { return nil }
        return plans.first { $0.id == linkedTask.planID }
    }

    var body: some View {
        ZStack {
            Color.fukushuBackground.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    headerCard
                    if let linkedTask {
                        linkedPlanCard(task: linkedTask)
                    }
                    StudyContentView(item: item)
                        .cardSurface()

                    if !itemHistories.isEmpty {
                        reviewHistorySection
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 30)
            }
        }
        .navigationTitle("記録の詳細")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        showingEdit = true
                    } label: {
                        Label("編集", systemImage: "pencil")
                    }

                    Button {
                        item.isArchived.toggle()
                        try? modelContext.save()
                    } label: {
                        Label(item.isArchived ? "アーカイブを戻す" : "アーカイブ", systemImage: "archivebox")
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
            EditStudyItemView(item: item)
        }
        .confirmationDialog(
            "この記録を削除しますか？",
            isPresented: $showingDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("削除", role: .destructive) { deleteItem() }
            Button("キャンセル", role: .cancel) {}
        } message: {
            Text("復習履歴と、この記録に紐づく勉強時間も削除されます。")
        }
    }

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                SourceBadge(sourceType: item.sourceType)
                if let tagName = item.studyTagName {
                    StudyTagBadge(name: tagName, color: item.studyTagColor)
                }
            }

            Text(item.displayTitle)
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundStyle(Color.fukushuInk)
                .fixedSize(horizontal: false, vertical: true)

            Divider()

            HStack(spacing: 0) {
                detailMetric(title: "勉強した日", value: JapaneseDateText.short(item.studiedAt))
                Divider().frame(height: 38)
                detailMetric(title: "勉強時間", value: DurationText.compact(totalSeconds))
                Divider().frame(height: 38)
                detailMetric(title: "復習", value: "\(itemHistories.count)回")
            }

            HStack(spacing: 8) {
                Image(systemName: item.nextReviewAt == nil ? "checkmark.circle.fill" : "calendar.badge.clock")
                    .foregroundStyle(item.nextReviewAt == nil ? Color.fukushuMint : Color.fukushuAccent)
                Text(reviewStatus)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.fukushuInk)
            }
        }
        .cardSurface(padding: 20)
    }

    private var reviewHistorySection: some View {
        VStack(alignment: .leading, spacing: 13) {
            SectionHeading(title: "復習の履歴")
            VStack(spacing: 0) {
                ForEach(Array(itemHistories.prefix(8).enumerated()), id: \.element.id) { index, history in
                    HStack(spacing: 12) {
                        Image(systemName: history.result.icon)
                            .foregroundStyle(resultColor(history.result))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(history.result.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.fukushuInk)
                            Text(history.reviewedAt.formatted(date: .abbreviated, time: .omitted))
                                .font(.caption)
                                .foregroundStyle(Color.fukushuSecondary)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 12)

                    if index < min(itemHistories.count, 8) - 1 {
                        Divider().padding(.leading, 34)
                    }
                }
            }
            .cardSurface(padding: 16)
        }
    }

    @ViewBuilder
    private func linkedPlanCard(task: StudyPlanTask) -> some View {
        if let linkedPlan {
            NavigationLink {
                StudyPlanDetailView(plan: linkedPlan)
            } label: {
                linkedPlanCardContent(task: task, plan: linkedPlan)
            }
            .buttonStyle(.plain)
        } else {
            linkedPlanCardContent(task: task, plan: nil)
        }
    }

    private func linkedPlanCardContent(task: StudyPlanTask, plan: StudyPlan?) -> some View {
        HStack(spacing: 13) {
            Image(systemName: "link.circle.fill")
                .font(.title3)
                .foregroundStyle(Color.fukushuAccent)
                .frame(width: 42, height: 42)
                .background(Color.fukushuAccentSoft, in: Circle())
            VStack(alignment: .leading, spacing: 4) {
                Text("この予定から覚えることに追加")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.fukushuAccent)
                Text(task.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.fukushuInk)
                    .lineLimit(2)
                if let plan {
                    Text(plan.title)
                        .font(.caption)
                        .foregroundStyle(Color.fukushuSecondary)
                }
            }
            Spacer(minLength: 0)
            if plan != nil {
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color.secondary.opacity(0.4))
            }
        }
        .cardSurface(padding: 16)
    }

    private func detailMetric(title: String, value: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Color.fukushuInk)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(title)
                .font(.caption2)
                .foregroundStyle(Color.fukushuSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var reviewStatus: String {
        if item.isArchived { return "アーカイブ済み" }
        guard let next = item.nextReviewAt else { return "復習スケジュールを完了しました" }
        if next <= .now { return "復習するタイミングです" }
        return "次の復習は\(JapaneseDateText.short(next))"
    }

    private func resultColor(_ result: ReviewResult) -> Color {
        switch result {
        case .remembered: .fukushuMint
        case .unsure: .fukushuOrange
        case .forgotten: .fukushuAccent
        }
    }

    private func deleteItem() {
        itemHistories.forEach(modelContext.delete)
        itemSessions.forEach(modelContext.delete)
        modelContext.delete(item)
        try? modelContext.save()
        dismiss()
    }
}

private struct EditStudyItemView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \StudyItem.createdAt, order: .reverse) private var existingItems: [StudyItem]
    @Query(sort: \StudyPlan.createdAt, order: .reverse) private var studyPlans: [StudyPlan]

    let item: StudyItem

    @State private var title: String
    @State private var memo: String
    @State private var checkpoints: String
    @State private var studiedAt: Date
    @State private var studyTagName: String
    @State private var studyTagColor: StudyTagColor

    init(item: StudyItem) {
        self.item = item
        _title = State(initialValue: item.title)
        _memo = State(initialValue: item.memo ?? "")
        _checkpoints = State(initialValue: item.checkpoints ?? "")
        _studiedAt = State(initialValue: item.studiedAt)
        _studyTagName = State(initialValue: item.studyTagName ?? "")
        _studyTagColor = State(initialValue: item.studyTagColor)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("内容") {
                    TextField("タイトル", text: $title)
                    TextField("メモ", text: $memo, axis: .vertical)
                        .lineLimit(3...8)
                    TextField("確認ポイント", text: $checkpoints, axis: .vertical)
                        .lineLimit(2...6)
                }
                Section("日付") {
                    DatePicker("勉強した日", selection: $studiedAt, in: ...Date.now, displayedComponents: .date)
                }
                Section {
                    StudyTagInput(
                        name: $studyTagName,
                        color: $studyTagColor,
                        options: Array(StudyTagOption.recent(items: existingItems, plans: studyPlans).prefix(6))
                    )
                } header: {
                    Text("学習タグ（任意）")
                } footer: {
                    Text("並行している勉強を、色で見分けられます。")
                }
            }
            .navigationTitle("記録を編集")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        item.title = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "勉強の記録" : title
                        item.memo = memo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : memo
                        item.checkpoints = checkpoints.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : checkpoints
                        item.studiedAt = studiedAt
                        let cleanTag = studyTagName.trimmingCharacters(in: .whitespacesAndNewlines)
                        item.studyTagName = cleanTag.isEmpty ? nil : String(cleanTag.prefix(24))
                        item.studyTagColorRaw = cleanTag.isEmpty ? nil : studyTagColor.rawValue
                        try? modelContext.save()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }
}
