import SwiftData
import SwiftUI

struct StudyTimerView: View {
    @Environment(StudyTimerStore.self) private var timerStore
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \StudySession.startedAt, order: .reverse) private var sessions: [StudySession]

    @State private var completedSession: StudySession?
    @State private var showingCompletion = false
    @State private var showingCancelConfirmation = false

    private var recentSessions: [StudySession] {
        Array(sessions.prefix(4))
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.fukushuBackground.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 26) {
                        TopLevelHeader(title: "勉強タイマー")
                        timerCard

                        if !recentSessions.isEmpty {
                            recentSection
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 30)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .sheet(isPresented: $showingCompletion) {
            if let completedSession {
                TimerCompletionView(session: completedSession)
            }
        }
        .confirmationDialog(
            "計測を取り消しますか？",
            isPresented: $showingCancelConfirmation,
            titleVisibility: .visible
        ) {
            Button("取り消す", role: .destructive) { timerStore.cancel() }
            Button("続ける", role: .cancel) {}
        } message: {
            Text("いま計測している時間は記録されません。")
        }
    }

    private var timerCard: some View {
        VStack(spacing: 24) {
            ZStack {
                Circle()
                    .fill(Color.fukushuAccentSoft)
                    .frame(width: 238, height: 238)
                Circle()
                    .stroke(Color.fukushuAccent.opacity(0.14), lineWidth: 2)
                    .frame(width: 210, height: 210)

                VStack(spacing: 8) {
                    Image(systemName: timerStore.isRunning ? "book.fill" : "timer")
                        .font(.title2)
                        .foregroundStyle(Color.fukushuAccent)

                    if timerStore.isRunning {
                        TimelineView(.periodic(from: .now, by: 1)) { context in
                            Text(DurationText.timer(timerStore.elapsedSeconds(at: context.date)))
                                .font(.system(size: 44, weight: .bold, design: .rounded))
                                .foregroundStyle(Color.fukushuInk)
                                .monospacedDigit()
                                .contentTransition(.numericText())
                        }
                    } else {
                        Text("00:00")
                            .font(.system(size: 44, weight: .bold, design: .rounded))
                            .foregroundStyle(Color.fukushuInk)
                            .monospacedDigit()
                    }

                    Text(timerStore.isRunning ? "集中できる分だけで大丈夫" : "時間を決めなくても大丈夫")
                        .font(.caption)
                        .foregroundStyle(Color.fukushuSecondary)
                }
            }

            if timerStore.isRunning {
                VStack(spacing: 12) {
                    Button {
                        finishTimer()
                    } label: {
                        Label("勉強を終える", systemImage: "stop.fill")
                    }
                    .buttonStyle(FilledActionButtonStyle(color: .fukushuMint))

                    Button("計測を取り消す", role: .destructive) {
                        showingCancelConfirmation = true
                    }
                    .font(.subheadline)
                }
            } else {
                Button {
                    timerStore.start()
                } label: {
                    Label("勉強を始める", systemImage: "play.fill")
                }
                .buttonStyle(FilledActionButtonStyle())
            }
        }
        .padding(24)
        .cardSurface(padding: 0)
    }

    private var recentSection: some View {
        VStack(spacing: 12) {
            SectionHeading(title: "最近のタイマー")
            VStack(spacing: 0) {
                ForEach(Array(recentSessions.enumerated()), id: \.element.id) { index, session in
                    HStack(spacing: 12) {
                        Image(systemName: "clock.fill")
                            .foregroundStyle(Color.fukushuMint)
                            .frame(width: 34, height: 34)
                            .background(Color.fukushuMintSoft, in: Circle())

                        VStack(alignment: .leading, spacing: 3) {
                            Text(DurationText.compact(session.durationSeconds))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.fukushuInk)
                            Text(session.startedAt.formatted(date: .abbreviated, time: .shortened))
                                .font(.caption)
                                .foregroundStyle(Color.fukushuSecondary)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 12)

                    if index < recentSessions.count - 1 {
                        Divider().padding(.leading, 46)
                    }
                }
            }
            .cardSurface(padding: 16)
        }
    }

    private func finishTimer() {
        guard let result = timerStore.stop() else { return }
        let session = StudySession(
            startedAt: result.startedAt,
            endedAt: result.endedAt,
            durationSeconds: result.seconds
        )
        modelContext.insert(session)
        try? modelContext.save()
        completedSession = session
        showingCompletion = true
    }
}

private struct TimerCompletionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \StudyItem.createdAt, order: .reverse) private var existingItems: [StudyItem]
    @Query(sort: \StudyPlan.createdAt, order: .reverse) private var studyPlans: [StudyPlan]

    let session: StudySession

    @State private var title = ""
    @State private var memo = ""
    @State private var studyTagName = ""
    @State private var studyTagColor: StudyTagColor = .indigo

    var body: some View {
        NavigationStack {
            ZStack {
                Color.fukushuBackground.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 22) {
                        VStack(spacing: 10) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 54))
                                .foregroundStyle(Color.fukushuMint)
                            Text("\(DurationText.compact(session.durationSeconds))も勉強できました")
                                .font(.title2.weight(.bold))
                                .foregroundStyle(Color.fukushuInk)
                                .multilineTextAlignment(.center)
                            Text("内容は書かなくても、勉強時間はもう保存されています。")
                                .font(.subheadline)
                                .foregroundStyle(Color.fukushuSecondary)
                                .multilineTextAlignment(.center)
                        }
                        .padding(.top, 12)

                        VStack(alignment: .leading, spacing: 14) {
                            Text("何を勉強した？（任意）")
                                .font(.headline)
                                .foregroundStyle(Color.fukushuInk)
                            TextField("例：参考書の続きを読む", text: $title)
                                .padding(.horizontal, 14)
                                .frame(height: 50)
                                .background(Color.fukushuBackground, in: RoundedRectangle(cornerRadius: 13))
                            TextField("ひとことメモ", text: $memo, axis: .vertical)
                                .lineLimit(3...7)
                                .padding(14)
                                .background(Color.fukushuBackground, in: RoundedRectangle(cornerRadius: 13))
                        }
                        .cardSurface()

                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Label("学習タグ", systemImage: "tag.fill")
                                    .font(.headline)
                                    .foregroundStyle(Color.fukushuInk)
                                Spacer()
                                Text("任意")
                                    .font(.caption)
                                    .foregroundStyle(Color.fukushuSecondary)
                            }
                            CompactStudyTagPicker(
                                name: $studyTagName,
                                color: $studyTagColor,
                                options: Array(StudyTagOption.recent(items: existingItems, plans: studyPlans).prefix(6))
                            )
                        }
                        .cardSurface()

                        Button {
                            saveContentIfNeeded()
                        } label: {
                            Text(hasStudyDetails ? "内容も保存して完了" : "このまま完了")
                        }
                        .buttonStyle(FilledActionButtonStyle())
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 30)
                }
            }
            .navigationTitle("おつかれさまでした")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") { dismiss() }
                }
            }
        }
    }

    private func saveContentIfNeeded() {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedMemo = memo.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedTag = studyTagName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty || !trimmedMemo.isEmpty || !trimmedTag.isEmpty else {
            dismiss()
            return
        }

        let item = StudyItem(
            title: trimmedTitle.isEmpty ? "勉強の記録" : trimmedTitle,
            memo: trimmedMemo,
            sourceType: .quick,
            studyTagName: trimmedTag.isEmpty ? nil : String(trimmedTag.prefix(24)),
            studyTagColor: studyTagColor,
            studiedAt: session.startedAt,
            nextReviewAt: ReviewScheduler.firstReviewDate(after: session.startedAt)
        )
        modelContext.insert(item)
        session.studyItemID = item.id
        try? modelContext.save()
        dismiss()
    }

    private var hasStudyDetails: Bool {
        [title, memo, studyTagName]
            .contains { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }
}
