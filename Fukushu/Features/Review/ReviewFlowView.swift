import SwiftData
import SwiftUI

struct ReviewFlowView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let items: [StudyItem]

    @State private var currentIndex = 0
    @State private var isRevealed = false
    @State private var isFinished = false

    private var currentItem: StudyItem? {
        guard items.indices.contains(currentIndex) else { return nil }
        return items[currentIndex]
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.fukushuBackground.ignoresSafeArea()

                if isFinished || currentItem == nil {
                    completionView
                } else if let item = currentItem {
                    reviewView(item)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("閉じる") { dismiss() }
                        .foregroundStyle(Color.fukushuSecondary)
                }
            }
            .toolbarBackground(Color.fukushuBackground, for: .navigationBar)
        }
        .interactiveDismissDisabled(!isFinished && !items.isEmpty)
    }

    private func reviewView(_ item: StudyItem) -> some View {
        ScrollView {
            VStack(spacing: 22) {
                VStack(spacing: 9) {
                    HStack {
                        Text("\(currentIndex + 1) / \(items.count)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.fukushuSecondary)
                        Spacer()
                        Text("少し思い出してみよう")
                            .font(.caption)
                            .foregroundStyle(Color.fukushuSecondary)
                    }

                    ProgressView(value: Double(currentIndex + (isRevealed ? 1 : 0)), total: Double(max(1, items.count)))
                        .tint(Color.fukushuAccent)
                }

                VStack(alignment: .leading, spacing: 20) {
                    HStack(spacing: 8) {
                        SourceBadge(sourceType: item.sourceType)
                        if let tagName = item.studyTagName {
                            StudyTagBadge(name: tagName, color: item.studyTagColor)
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text(item.displayTitle)
                            .font(.system(size: 30, weight: .bold, design: .rounded))
                            .foregroundStyle(Color.fukushuInk)
                            .fixedSize(horizontal: false, vertical: true)

                        Text("画面を見る前に、覚えていることを頭の中でひとつだけ思い出してみてください。")
                            .font(.subheadline)
                            .foregroundStyle(Color.fukushuSecondary)
                            .lineSpacing(4)
                    }

                    if isRevealed {
                        Divider()
                        StudyContentView(item: item)
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                    } else {
                        Button {
                            withAnimation(.easeInOut(duration: 0.25)) {
                                isRevealed = true
                            }
                        } label: {
                            Label("内容を見る", systemImage: "eye.fill")
                        }
                        .buttonStyle(FilledActionButtonStyle())
                    }
                }
                .cardSurface(padding: 22)

                if isRevealed {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("どれくらい思い出せましたか？")
                            .font(.headline)
                            .foregroundStyle(Color.fukushuInk)

                        reviewButton(.remembered, color: .fukushuMint, subtitle: "次の復習へ進みます")
                        reviewButton(.unsure, color: .fukushuOrange, subtitle: "2日後にもう一度")
                        reviewButton(.forgotten, color: .fukushuAccent, subtitle: "明日また会いましょう")
                    }
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 30)
        }
    }

    private func reviewButton(_ result: ReviewResult, color: Color, subtitle: String) -> some View {
        Button {
            record(result)
        } label: {
            HStack(spacing: 14) {
                Image(systemName: result.icon)
                    .font(.title3)
                    .foregroundStyle(color)
                VStack(alignment: .leading, spacing: 2) {
                    Text(result.title)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.fukushuInk)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(Color.fukushuSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color.secondary.opacity(0.45))
            }
            .padding(16)
            .background(Color.fukushuSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(color.opacity(0.18), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
    }

    private var completionView: some View {
        VStack(spacing: 22) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 68))
                .symbolRenderingMode(.palette)
                .foregroundStyle(.white, Color.fukushuMint)
                .shadow(color: Color.fukushuMint.opacity(0.22), radius: 12, y: 6)

            VStack(spacing: 9) {
                Text("今日の復習、おつかれさまでした")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(Color.fukushuInk)
                    .multilineTextAlignment(.center)
                Text("\(items.count)件、思い出す時間を作れました。\n小さな積み重ねで十分です。")
                    .font(.body)
                    .foregroundStyle(Color.fukushuSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
            }

            Button("今日へ戻る") { dismiss() }
                .buttonStyle(FilledActionButtonStyle(color: .fukushuMint))
                .frame(maxWidth: 320)
        }
        .padding(28)
    }

    private func record(_ result: ReviewResult) {
        guard let item = currentItem else { return }
        let reviewedAt = Date.now
        let previousStage = item.reviewStage
        let decision = ReviewScheduler.decision(
            for: result,
            currentStage: previousStage,
            reviewedAt: reviewedAt
        )

        item.reviewStage = decision.stage
        item.nextReviewAt = decision.nextReviewAt

        let history = ReviewHistory(
            studyItemID: item.id,
            reviewedAt: reviewedAt,
            result: result,
            previousStage: previousStage,
            newStage: decision.stage,
            nextReviewAt: decision.nextReviewAt
        )
        modelContext.insert(history)
        try? modelContext.save()

        if currentIndex + 1 < items.count {
            withAnimation(.easeInOut(duration: 0.22)) {
                currentIndex += 1
                isRevealed = false
            }
        } else {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) {
                isFinished = true
            }
        }
    }
}
