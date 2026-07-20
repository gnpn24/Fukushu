import SwiftData
import SwiftUI
import UIKit

struct StudyPlanTaskProgressView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \StudyProgressLog.createdAt, order: .reverse) private var allLogs: [StudyProgressLog]
    @Query(sort: \StudyItem.createdAt, order: .reverse) private var allItems: [StudyItem]

    let task: StudyPlanTask
    let plan: StudyPlan

    @State private var selectedUnit: StudyProgressUnit
    @State private var amountText = ""
    @State private var targetText: String
    @State private var savedMessage: String?
    @State private var showingSingleAdd = false
    @State private var showingAIAdd = false

    init(task: StudyPlanTask, plan: StudyPlan) {
        self.task = task
        self.plan = plan
        let inferred = StudyProgressEstimator.infer(from: task.title)
        _selectedUnit = State(initialValue: task.progressUnit ?? inferred?.unit ?? .page)
        _targetText = State(initialValue: task.targetAmount.map(String.init) ?? "")
    }

    private var logs: [StudyProgressLog] {
        allLogs.filter { $0.planTaskID == task.id }
    }

    private var linkedItems: [StudyItem] {
        allItems.filter { $0.studyPlanTaskID == task.id }
    }

    private var totalAmount: Int {
        logs.reduce(0) { $0 + $1.amount }
    }

    private var enteredAmount: Int {
        min(max(Int(amountText) ?? 0, 0), 10_000)
    }

    private var enteredTarget: Int? {
        guard !targetText.isEmpty else { return nil }
        let value = min(max(Int(targetText) ?? 0, 0), 100_000)
        return value > 0 ? value : nil
    }

    private var unit: StudyProgressUnit {
        logs.isEmpty ? selectedUnit : (task.progressUnit ?? selectedUnit)
    }

    private var targetAmount: Int? {
        task.targetAmount ?? enteredTarget
    }

    private var latestLogID: UUID? {
        logs.first?.id
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.fukushuBackground.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 18) {
                        taskHeader
                        progressCard
                        addProgressCard
                        memoryCard
                        if !logs.isEmpty { historyCard }
                        completionButton
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 34)
                }
            }
            .navigationTitle("途中経過")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("閉じる") { dismiss() }
                }
            }
        }
        .sheet(isPresented: $showingSingleAdd) {
            LinkedMemoryItemView(
                task: task,
                plan: plan,
                progressLogID: latestLogID
            )
        }
        .sheet(isPresented: $showingAIAdd) {
            AIMemoryImportView(
                task: task,
                plan: plan,
                progressLogID: latestLogID
            )
        }
    }

    private var taskHeader: some View {
        VStack(alignment: .leading, spacing: 9) {
            StudyTagBadge(name: plan.title, color: .suggested(for: plan.title))
            Text(task.title)
                .font(.title3.weight(.bold))
                .foregroundStyle(Color.fukushuInk)
                .fixedSize(horizontal: false, vertical: true)
            Text("全部終わらなくても大丈夫。今日進んだ分だけ残せます。")
                .font(.subheadline)
                .foregroundStyle(Color.fukushuSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    private var progressCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Label("ここまで", systemImage: "chart.bar.fill")
                    .font(.headline)
                    .foregroundStyle(Color.fukushuInk)
                Spacer()
                if totalAmount > 0 {
                    Text(progressHeadline)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(Color.fukushuAccent)
                }
            }

            if totalAmount == 0 {
                Text("まだ0でも大丈夫。少し進んだ日に、ここへ足していきます。")
                    .font(.subheadline)
                    .foregroundStyle(Color.fukushuSecondary)
            } else if let target = targetAmount {
                ProgressView(value: Double(min(totalAmount, target)), total: Double(max(1, target)))
                    .tint(totalAmount >= target ? Color.fukushuMint : Color.fukushuAccent)
                Text(totalAmount >= target
                     ? "予定した分まで進みました。よくできました。"
                     : "あと\(max(0, target - totalAmount))\(unit.title)。できる分だけでOKです。")
                    .font(.caption)
                    .foregroundStyle(Color.fukushuSecondary)
            } else {
                Text("\(totalAmount)\(unit.title)も進められました。")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.fukushuMint)
            }

            if let savedMessage {
                Label(savedMessage, systemImage: "checkmark.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.fukushuMint)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .cardSurface()
    }

    private var addProgressCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("今日はどれくらい進んだ？")
                .font(.headline)
                .foregroundStyle(Color.fukushuInk)

            if logs.isEmpty {
                HStack(spacing: 8) {
                    ForEach(StudyProgressUnit.allCases) { option in
                        Button {
                            selectedUnit = option
                            amountText = ""
                        } label: {
                            Text(option.title)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(selectedUnit == option ? .white : Color.fukushuInk)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                                .background(
                                    selectedUnit == option ? Color.fukushuAccent : Color.fukushuBackground,
                                    in: Capsule()
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            HStack(spacing: 9) {
                ForEach(unit.quickAmounts, id: \.self) { amount in
                    Button {
                        amountText = String(amount)
                    } label: {
                        Text("+\(amount)\(unit.shortTitle)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(amountText == String(amount) ? .white : Color.fukushuInk)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(
                                amountText == String(amount) ? Color.fukushuAccent : Color.fukushuBackground,
                                in: RoundedRectangle(cornerRadius: 13, style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack {
                TextField("自由入力", text: $amountText)
                    .keyboardType(.numberPad)
                Text(unit.title)
                    .foregroundStyle(Color.fukushuSecondary)
            }
            .padding(.horizontal, 14)
            .frame(height: 48)
            .background(Color.fukushuBackground, in: RoundedRectangle(cornerRadius: 13, style: .continuous))

            if task.targetAmount == nil && logs.isEmpty {
                HStack {
                    TextField("全部の量（分かれば）", text: $targetText)
                        .keyboardType(.numberPad)
                    Text(unit.title)
                        .foregroundStyle(Color.fukushuSecondary)
                }
                .padding(.horizontal, 14)
                .frame(height: 48)
                .background(Color.fukushuBackground, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            }

            Button {
                saveProgress()
            } label: {
                Text(enteredAmount > 0 ? "\(enteredAmount)\(unit.title)進んだ" : "進んだ分を記録")
            }
            .buttonStyle(FilledActionButtonStyle(color: .fukushuMint))
            .disabled(enteredAmount == 0)
            .opacity(enteredAmount == 0 ? 0.55 : 1)
        }
        .cardSurface()
    }

    private var memoryCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("覚えたいこと")
                        .font(.headline)
                        .foregroundStyle(Color.fukushuInk)
                    Text("必要なものだけ。追加しなくても大丈夫")
                        .font(.caption)
                        .foregroundStyle(Color.fukushuSecondary)
                }
                Spacer()
                if !linkedItems.isEmpty {
                    Text("\(linkedItems.count)件")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color.fukushuAccent)
                }
            }

            ForEach(linkedItems.prefix(5)) { item in
                HStack(spacing: 10) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .foregroundStyle(Color.fukushuAccent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.displayTitle)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.fukushuInk)
                            .lineLimit(1)
                        if let preview = item.previewText {
                            Text(preview)
                                .font(.caption)
                                .foregroundStyle(Color.fukushuSecondary)
                                .lineLimit(1)
                        }
                    }
                    Spacer()
                }
                .padding(.vertical, 2)
            }

            HStack(spacing: 10) {
                Button {
                    showingSingleAdd = true
                } label: {
                    Label("1つ追加", systemImage: "plus")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                Button {
                    showingAIAdd = true
                } label: {
                    Label("AIでまとめる", systemImage: "wand.and.stars")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(Color.fukushuAccent)
            }
            .font(.subheadline.weight(.semibold))
        }
        .cardSurface()
    }

    private var historyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("進んだ記録")
                .font(.headline)
                .foregroundStyle(Color.fukushuInk)

            ForEach(logs.prefix(6)) { log in
                HStack {
                    Label("+\(log.amount)\(unit.title)", systemImage: "checkmark.circle.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.fukushuMint)
                    Spacer()
                    Text(JapaneseDateText.short(log.createdAt))
                        .font(.caption)
                        .foregroundStyle(Color.fukushuSecondary)
                }
            }
        }
        .cardSurface()
    }

    private var completionButton: some View {
        Button {
            withAnimation {
                task.completedAt = task.isCompleted ? nil : .now
                try? modelContext.save()
            }
        } label: {
            Label(
                task.isCompleted ? "この予定をもう一度続ける" : "この予定はここまでにする",
                systemImage: task.isCompleted ? "arrow.uturn.backward" : "checkmark.circle"
            )
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.fukushuSecondary)
        }
        .buttonStyle(.plain)
        .padding(.vertical, 8)
    }

    private var progressHeadline: String {
        if let target = targetAmount {
            return "\(totalAmount) / \(target)\(unit.title)"
        }
        return "\(totalAmount)\(unit.title)"
    }

    private func saveProgress() {
        guard enteredAmount > 0 else { return }
        task.progressUnit = unit
        if let enteredTarget { task.targetAmount = enteredTarget }

        let log = StudyProgressLog(
            planTaskID: task.id,
            amount: enteredAmount
        )
        modelContext.insert(log)

        let newTotal = totalAmount + enteredAmount
        if let target = task.targetAmount, newTotal >= target {
            task.completedAt = task.completedAt ?? .now
            savedMessage = "\(target)\(unit.title)分、できました"
        } else {
            savedMessage = "\(enteredAmount)\(unit.title)進みました"
        }
        try? modelContext.save()
        amountText = ""
    }
}

private struct LinkedMemoryItemView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let task: StudyPlanTask
    let plan: StudyPlan
    let progressLogID: UUID?

    @State private var title = ""
    @State private var memo = ""
    @State private var checkpoints = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("例：覚えたい言葉・考え方", text: $title)
                    TextField("意味や要点（なくてもOK）", text: $memo, axis: .vertical)
                        .lineLimit(2...5)
                } header: {
                    Text("覚えたいこと")
                } footer: {
                    Text("「\(task.title)」に紐づき、自動で復習に出てきます。")
                }

                Section("思い出すための質問（任意）") {
                    TextField("例：自分の言葉で説明できる？", text: $checkpoints, axis: .vertical)
                        .lineLimit(2...5)
                }
            }
            .navigationTitle("覚えたいことを追加")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("追加") { save() }
                        .fontWeight(.semibold)
                        .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private func save() {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty else { return }
        let item = StudyItem(
            title: cleanTitle,
            memo: memo,
            sourceType: .quick,
            checkpoints: checkpoints,
            studyTagName: plan.title,
            studyTagColor: .suggested(for: plan.title),
            studyPlanTaskID: task.id,
            progressLogID: progressLogID,
            nextReviewAt: ReviewScheduler.firstReviewDate(after: .now)
        )
        modelContext.insert(item)
        try? modelContext.save()
        dismiss()
    }
}

struct AIMemoryImportView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let context: String
    let studyTagName: String?
    let studyTagColor: StudyTagColor
    let studyPlanTaskID: UUID?
    let progressLogID: UUID?
    let studiedAt: Date
    let durationMinutes: Int
    let onSaved: () -> Void

    @State private var pastedText = ""
    @State private var didCopy = false

    private var prompt: String {
        AIReviewParser.memoryPrompt(context: context)
    }

    private var parsedItems: [ParsedReview] {
        Array(AIReviewParser.parseMany(pastedText).prefix(20))
    }

    init(
        task: StudyPlanTask,
        plan: StudyPlan,
        progressLogID: UUID?
    ) {
        context = task.title
        studyTagName = plan.title
        studyTagColor = .suggested(for: plan.title)
        studyPlanTaskID = task.id
        self.progressLogID = progressLogID
        studiedAt = .now
        durationMinutes = 0
        onSaved = {}
    }

    init(
        context: String,
        studyTagName: String?,
        studyTagColor: StudyTagColor,
        studiedAt: Date,
        durationMinutes: Int,
        onSaved: @escaping () -> Void = {}
    ) {
        self.context = context
        self.studyTagName = studyTagName
        self.studyTagColor = studyTagColor
        studyPlanTaskID = nil
        progressLogID = nil
        self.studiedAt = studiedAt
        self.durationMinutes = max(0, durationMinutes)
        self.onSaved = onSaved
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.fukushuBackground.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 18) {
                        VStack(alignment: .leading, spacing: 10) {
                            Label("1. プロンプトをコピー", systemImage: "doc.on.doc")
                                .font(.headline)
                                .foregroundStyle(Color.fukushuInk)
                            Text("ChatGPTやGeminiに貼り、勉強した文章や写真を続けて送ります。重要なものだけ3〜5件に絞ります。")
                                .font(.subheadline)
                                .foregroundStyle(Color.fukushuSecondary)
                            Button {
                                UIPasteboard.general.string = prompt
                                didCopy = true
                            } label: {
                                Label(didCopy ? "コピーしました" : "AI用プロンプトをコピー", systemImage: didCopy ? "checkmark" : "doc.on.doc")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(Color.fukushuAccent)
                        }
                        .cardSurface()

                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Label("2. AIの回答を貼り付け", systemImage: "doc.on.clipboard")
                                    .font(.headline)
                                    .foregroundStyle(Color.fukushuInk)
                                Spacer()
                                Button("貼り付け") {
                                    pastedText = UIPasteboard.general.string ?? pastedText
                                }
                                .font(.subheadline.weight(.semibold))
                            }

                            ZStack(alignment: .topLeading) {
                                if pastedText.isEmpty {
                                    Text("[覚えること] から始まる回答を、そのまま貼り付け")
                                        .foregroundStyle(Color.secondary.opacity(0.58))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 12)
                                        .allowsHitTesting(false)
                                }
                                TextEditor(text: $pastedText)
                                    .scrollContentBackground(.hidden)
                                    .frame(minHeight: 190)
                            }
                            .padding(8)
                            .background(Color.fukushuBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .cardSurface()

                        if !pastedText.isEmpty {
                            VStack(alignment: .leading, spacing: 12) {
                                HStack {
                                    Text("登録されるもの")
                                        .font(.headline)
                                        .foregroundStyle(Color.fukushuInk)
                                    Spacer()
                                    Text("\(parsedItems.count)件")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(parsedItems.isEmpty ? Color.fukushuOrange : Color.fukushuMint)
                                }

                                if parsedItems.isEmpty {
                                    Text("形式を読み取れませんでした。回答全体をコピーして貼り付けてください。")
                                        .font(.subheadline)
                                        .foregroundStyle(Color.fukushuSecondary)
                                } else {
                                    ForEach(Array(parsedItems.enumerated()), id: \.offset) { _, item in
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(item.title ?? "覚えたいこと")
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundStyle(Color.fukushuInk)
                                            if let memo = item.memo {
                                                Text(memo)
                                                    .font(.caption)
                                                    .foregroundStyle(Color.fukushuSecondary)
                                                    .lineLimit(2)
                                            }
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                }
                            }
                            .cardSurface()
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 30)
                }
            }
            .navigationTitle("AIで覚えることを追加")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("\(parsedItems.count)件を追加") { save() }
                        .fontWeight(.semibold)
                        .disabled(parsedItems.isEmpty)
                }
            }
        }
    }

    private func save() {
        guard !parsedItems.isEmpty else { return }
        var firstItemID: UUID?
        for parsed in parsedItems {
            let title = parsed.title ?? parsed.memo ?? "覚えたいこと"
            let item = StudyItem(
                title: String(title.prefix(80)),
                memo: parsed.memo,
                sourceType: .quick,
                checkpoints: parsed.checkpoints,
                studyTagName: studyTagName,
                studyTagColor: studyTagColor,
                studyPlanTaskID: studyPlanTaskID,
                progressLogID: progressLogID,
                studiedAt: studiedAt,
                nextReviewAt: ReviewScheduler.firstReviewDate(after: studiedAt)
            )
            modelContext.insert(item)
            firstItemID = firstItemID ?? item.id
        }

        if durationMinutes > 0 {
            let seconds = durationMinutes * 60
            let startedAt = Calendar.current.date(
                byAdding: .second,
                value: -seconds,
                to: studiedAt
            ) ?? studiedAt
            modelContext.insert(
                StudySession(
                    startedAt: startedAt,
                    endedAt: studiedAt,
                    durationSeconds: seconds,
                    studyItemID: firstItemID
                )
            )
        }
        try? modelContext.save()
        dismiss()
        onSaved()
    }
}
