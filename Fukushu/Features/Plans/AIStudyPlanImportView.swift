import SwiftData
import SwiftUI
import UIKit

struct AIStudyPlanImportView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    private let onCreated: () -> Void

    @State private var responseText = ""
    @State private var copied = false
    @State private var pasted = false
    @State private var showingPrompt = false

    init(onCreated: @escaping () -> Void = {}) {
        self.onCreated = onCreated
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-preview-weekly-ai-plan") {
            _responseText = State(initialValue: Self.weeklyPreviewResponse)
        } else if ProcessInfo.processInfo.arguments.contains("-preview-ai-plan") {
            _responseText = State(initialValue: Self.previewResponse)
        }
        #endif
    }

    #if DEBUG
    private static let previewResponse = """
    [学習計画]
    種類: 資格試験
    タイトル: 資格試験の勉強
    試験日: 2026-09-03
    計画単位: 日付
    週の学習日数: 4
    1日の目安: 30
    方針: 過去問を先に解き、間違えた範囲だけ参考書で補い、1・3・7日後に解き直す
    予定:
    2026-07-21 | 2025年 過去問を解く | 30 | すすめる
    2026-07-22 | 間違いを答え合わせ・参考書で確認 | 30 | 見直す
    2026-07-24 | 2025年 間違えた問題を解き直す | 20 | 見直す
    2026-07-27 | 2024年 過去問を解く | 30 | すすめる
    2026-07-28 | 間違いを答え合わせ・参考書で確認 | 30 | 見直す
    2026-07-31 | 2024年 間違えた問題を解き直す | 20 | 見直す
    2026-08-03 | 苦手分野を参考書で補強する | 30 | すすめる
    2026-08-10 | 過去問2年分の間違いをもう一度解く | 30 | 見直す
    [/学習計画]
    """

    private static let weeklyPreviewResponse = """
    [学習計画]
    種類: 資格試験
    タイトル: 情報処理安全確保支援士
    試験日: 2026-11-08
    計画単位: 週間
    週の学習日数: 4
    1日の目安: 30
    方針: 過去問を先に解き、間違いから必要な知識を覚える。曜日は固定せず週の中で調整する
    予定:
    2026-07-20 | 午前IIの過去問1回分を解き、迷った問題に印を付ける | 60 | すすめる
    2026-07-20 | 間違いの理由を確認し、根拠を短く残す | 60 | 見直す
    2026-07-27 | 前週の間違いを解き直し、午後問題1問に触れる | 90 | 見直す
    2026-08-03 | 午前IIの別年度を解き、弱い分野だけ参考書で補う | 90 | すすめる
    2026-08-10 | 午後問題を2問読み、解答の型を確認する | 90 | すすめる
    [/学習計画]
    """
    #endif

    private var parsedPlan: ParsedAIStudyPlan? {
        AIStudyPlanParser.parse(responseText)
    }

    private var drafts: [StudyPlanTaskDraft] {
        guard let parsedPlan else { return [] }
        return AIStudyPlanParser.makeDrafts(from: parsedPlan)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.fukushuBackground.ignoresSafeArea()

                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 22) {
                            introCard
                            promptCard
                            pasteCard

                            if let parsedPlan {
                                previewCard(parsedPlan)
                                    .id("ai-plan-preview")
                            } else if !responseText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                parseErrorCard
                            }

                            Button {
                                createPlan()
                            } label: {
                                Label("この計画を作る", systemImage: "calendar.badge.checkmark")
                            }
                            .buttonStyle(FilledActionButtonStyle())
                            .disabled(!canCreate)
                            .opacity(canCreate ? 1 : 0.5)

                            Text("アプリからAIへ内容を送信することはありません。コピーと貼り付けだけで使えます。")
                                .font(.caption)
                                .foregroundStyle(Color.fukushuSecondary)
                                .multilineTextAlignment(.center)
                        }
                        .padding(.horizontal, 18)
                        .padding(.bottom, 32)
                    }
                    .task {
                        #if DEBUG
                        if ProcessInfo.processInfo.arguments.contains("-focus-ai-plan-preview") {
                            await Task.yield()
                            proxy.scrollTo("ai-plan-preview", anchor: .top)
                        }
                        #endif
                    }
                }
            }
            .navigationTitle("AIと計画を作る")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") { dismiss() }
                }
            }
        }
    }

    private var introCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("あなたに合う計画", systemImage: "sparkles")
                .font(.headline)
                .foregroundStyle(Color.fukushuAccent)

            Text("目標・ざっくりしたペース・好きな勉強方法だけ伝えれば大丈夫。教材は表紙や目次の写真でも計画にできます。")
                .font(.subheadline)
                .foregroundStyle(Color.fukushuInk)
                .lineSpacing(4)

            HStack(spacing: 0) {
                step(number: 1, title: "コピー")
                Image(systemName: "chevron.right").foregroundStyle(Color.fukushuSecondary.opacity(0.55))
                step(number: 2, title: "3つ伝える")
                Image(systemName: "chevron.right").foregroundStyle(Color.fukushuSecondary.opacity(0.55))
                step(number: 3, title: "取り込む")
            }
        }
        .cardSurface()
    }

    private var promptCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 13) {
                Image(systemName: "wand.and.stars")
                    .font(.headline)
                    .foregroundStyle(Color.fukushuAccent)
                    .frame(width: 42, height: 42)
                    .background(Color.fukushuAccentSoft, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                VStack(alignment: .leading, spacing: 3) {
                    Text("ChatGPT・Geminiに作ってもらう")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Color.fukushuInk)
                    Text("質問は最大3つ・1回だけ。あとはAIにおまかせ")
                        .font(.caption)
                        .foregroundStyle(Color.fukushuSecondary)
                }
                Spacer()
            }

            Button {
                UIPasteboard.general.string = AIStudyPlanParser.prompt
                withAnimation { copied = true }
            } label: {
                Label(copied ? "コピーしました" : "計画用の文章をコピー", systemImage: copied ? "checkmark" : "doc.on.doc")
            }
            .buttonStyle(FilledActionButtonStyle(color: copied ? .fukushuMint : .fukushuAccent))

            DisclosureGroup("コピーする文章を見る", isExpanded: $showingPrompt) {
                Text(AIStudyPlanParser.prompt)
                    .font(.caption.monospaced())
                    .foregroundStyle(Color.fukushuSecondary)
                    .textSelection(.enabled)
                    .padding(.top, 10)
            }
            .font(.subheadline.weight(.semibold))
            .tint(Color.fukushuAccent)
        }
        .cardSurface()
    }

    private var pasteCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Text("完成した計画を貼り付け")
                    .font(.headline)
                    .foregroundStyle(Color.fukushuInk)
                Spacer()
                Button {
                    if let value = UIPasteboard.general.string, !value.isEmpty {
                        responseText = value
                        withAnimation { pasted = true }
                    }
                } label: {
                    Label(pasted ? "貼り付けました" : "貼り付け", systemImage: pasted ? "checkmark" : "doc.on.clipboard")
                        .font(.caption.weight(.semibold))
                }
            }

            Text("AIが出した [学習計画] を、そのまま貼り付けます。参考書の写真はChatGPT・Gemini側で添付できます。")
                .font(.caption)
                .foregroundStyle(Color.fukushuSecondary)

            TextEditor(text: $responseText)
                .font(.callout.monospaced())
                .frame(height: 210)
                .scrollContentBackground(.hidden)
                .padding(10)
                .background(Color.fukushuBackground, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                .overlay(alignment: .topLeading) {
                    if responseText.isEmpty {
                        Text("[学習計画]\n種類: 資格試験\nタイトル: ...\n計画単位: 日付 または 週間\n予定:\n...")
                            .font(.callout.monospaced())
                            .foregroundStyle(Color.secondary.opacity(0.5))
                            .padding(.top, 19)
                            .padding(.leading, 15)
                            .allowsHitTesting(false)
                    }
                }
        }
        .cardSurface()
    }

    private func previewCard(_ plan: ParsedAIStudyPlan) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Label("読み取りできました", systemImage: "checkmark.circle.fill")
                    .font(.headline)
                    .foregroundStyle(Color.fukushuMint)
                Spacer()
                Text("\(drafts.count)件")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color.fukushuAccent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.fukushuAccentSoft, in: Capsule())
            }

            VStack(alignment: .leading, spacing: 5) {
                Text(plan.title)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Color.fukushuInk)
                Text("\(plan.kind.title)・試験日 \(JapaneseDateText.short(plan.examDate))")
                    .font(.subheadline)
                    .foregroundStyle(Color.fukushuSecondary)
                Label(
                    "\(plan.scheduleUnit.title)・週\(plan.daysPerWeek)日・1日\(plan.dailyMinutes)分",
                    systemImage: plan.scheduleUnit.icon
                )
                    .font(.caption)
                    .foregroundStyle(Color.fukushuSecondary)
            }

            if let strategy = plan.strategy {
                HStack(alignment: .top, spacing: 9) {
                    Image(systemName: "lightbulb.fill")
                        .foregroundStyle(Color.fukushuOrange)
                    Text(strategy)
                        .font(.subheadline)
                        .foregroundStyle(Color.fukushuInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Divider()

            VStack(spacing: 11) {
                ForEach(Array(drafts.prefix(3).enumerated()), id: \.offset) { _, draft in
                    HStack(alignment: .top, spacing: 11) {
                        Text(JapaneseDateText.schedule(draft.scheduledDate, unit: plan.scheduleUnit))
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Color.fukushuAccent)
                            .frame(width: plan.scheduleUnit == .week ? 100 : 48, alignment: .leading)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(draft.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.fukushuInk)
                                .lineLimit(2)
                            Text(draftDetail(draft))
                                .font(.caption)
                                .foregroundStyle(Color.fukushuSecondary)
                        }
                        Spacer(minLength: 0)
                    }
                }
                if drafts.count > 3 {
                    Text("ほか\(drafts.count - 3)件")
                        .font(.caption)
                        .foregroundStyle(Color.fukushuSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            if isPastExam {
                Label("試験日が過ぎています。AIに今日以降の日付で作り直してもらってください。", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(Color.fukushuOrange)
            }
        }
        .cardSurface()
    }

    private var parseErrorCard: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.circle.fill")
                .foregroundStyle(Color.fukushuOrange)
            VStack(alignment: .leading, spacing: 4) {
                Text("まだ計画を読み取れません")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Color.fukushuInk)
                Text("返答の [学習計画] から [/学習計画] までを、そのまま貼り付けてください。")
                    .font(.caption)
                    .foregroundStyle(Color.fukushuSecondary)
            }
            Spacer()
        }
        .cardSurface(padding: 16)
    }

    private func draftDetail(_ draft: StudyPlanTaskDraft) -> String {
        var parts = [draft.phase.title, "\(draft.plannedMinutes)分"]
        if let unit = draft.progressUnit {
            if let target = draft.targetAmount {
                parts.append("全\(target)\(unit.title)")
            } else {
                parts.append("\(unit.title)で進捗")
            }
        }
        return parts.joined(separator: "・")
    }

    private var canCreate: Bool {
        parsedPlan != nil && !drafts.isEmpty && !isPastExam
    }

    private var isPastExam: Bool {
        guard let parsedPlan else { return false }
        return Calendar.current.startOfDay(for: parsedPlan.examDate) <= Calendar.current.startOfDay(for: .now)
    }

    private func step(number: Int, title: String) -> some View {
        VStack(spacing: 6) {
            Text("\(number)")
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 25, height: 25)
                .background(Color.fukushuAccent, in: Circle())
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Color.fukushuSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func createPlan() {
        guard let parsedPlan, canCreate else { return }

        let plan = StudyPlan(
            title: parsedPlan.title,
            kind: parsedPlan.kind,
            examDate: parsedPlan.examDate,
            scheduleUnit: parsedPlan.scheduleUnit,
            dailyMinutes: parsedPlan.dailyMinutes,
            daysPerWeek: parsedPlan.daysPerWeek
        )
        modelContext.insert(plan)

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
        onCreated()
        dismiss()
    }
}
