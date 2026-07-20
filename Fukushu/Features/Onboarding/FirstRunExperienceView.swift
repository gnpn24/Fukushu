import SwiftUI

struct FirstRunOnboardingView: View {
    let onStart: () -> Void

    @State private var showingDemo = false

    var body: some View {
        ZStack {
            Color.fukushuBackground.ignoresSafeArea()

            Circle()
                .fill(Color.fukushuAccent.opacity(0.10))
                .frame(width: 280, height: 280)
                .blur(radius: 4)
                .offset(x: 155, y: -315)
                .accessibilityHidden(true)

            ScrollView {
                VStack(spacing: 22) {
                    brand
                    headline
                    ForgettingCurveRhythmCard()
                    simpleFlow
                    restartMessage
                }
                .padding(.horizontal, 20)
                .padding(.top, 18)
                .padding(.bottom, 28)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            actionBar
        }
        .sheet(isPresented: $showingDemo) {
            DemoSheet()
        }
    }

    private var brand: some View {
        HStack(spacing: 10) {
            Image(systemName: "arrow.trianglehead.2.clockwise.rotate.90")
                .font(.headline.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 38, height: 38)
                .background(Color.fukushuAccent, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            Text("復習")
                .font(.headline.weight(.bold))
                .foregroundStyle(Color.fukushuInk)

            Spacer()

            Text("はじめまして")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.fukushuAccent)
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .background(Color.fukushuAccentSoft, in: Capsule())
        }
    }

    private var headline: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("勉強したら、\n入れておくだけ。")
                .font(.system(size: 36, weight: .bold, design: .rounded))
                .foregroundStyle(Color.fukushuInk)
                .minimumScaleFactor(0.82)

            Text("忘れる前に、思い出す。")
                .font(.title3.weight(.semibold))
                .foregroundStyle(Color.fukushuAccent)

            Text("きれいなノートも、細かな計画もいりません。覚えておきたいことを残すと、復習する頃をアプリがそっと教えます。")
                .font(.subheadline)
                .foregroundStyle(Color.fukushuSecondary)
                .lineSpacing(4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var simpleFlow: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("やることは、これだけ")
                .font(.headline)
                .foregroundStyle(Color.fukushuInk)

            HStack(spacing: 5) {
                flowStep(icon: "plus", title: "残す")
                flowArrow
                flowStep(icon: "book.pages", title: "思い出す")
                flowArrow
                flowStep(icon: "hand.tap", title: "3択で答える")
            }
        }
        .cardSurface()
    }

    private func flowStep(icon: String, title: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Color.fukushuAccent)
                .frame(width: 38, height: 38)
                .background(Color.fukushuAccentSoft, in: Circle())

            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.fukushuInk)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .frame(maxWidth: .infinity)
    }

    private var flowArrow: some View {
        Image(systemName: "chevron.right")
            .font(.caption2.weight(.bold))
            .foregroundStyle(Color.fukushuSecondary.opacity(0.55))
            .accessibilityHidden(true)
    }

    private var restartMessage: some View {
        Label("毎日できなくても大丈夫。戻った日が、再開の日です。", systemImage: "leaf.fill")
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Color.fukushuMint)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
    }

    private var actionBar: some View {
        VStack(spacing: 9) {
            Button("はじめる", action: onStart)
                .buttonStyle(FilledActionButtonStyle())

            Button("先にデモを見る") {
                showingDemo = true
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.fukushuAccent)
            .padding(.vertical, 5)

            Text("ログイン不要・記録はこの端末の中に保存されます")
                .font(.caption2)
                .foregroundStyle(Color.fukushuSecondary)
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
        .padding(.bottom, 8)
        .background(.ultraThinMaterial)
    }
}

struct ForgettingCurveRhythmCard: View {
    private let intervals = ["1日", "3日", "7日", "14日", "30日", "90日"]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 13) {
                Image(systemName: "brain.head.profile.fill")
                    .font(.headline)
                    .foregroundStyle(Color.fukushuOrange)
                    .frame(width: 42, height: 42)
                    .background(Color.fukushuOrangeSoft, in: Circle())

                VStack(alignment: .leading, spacing: 4) {
                    Text("忘却曲線を参考にした復習リズム")
                        .font(.headline)
                        .foregroundStyle(Color.fukushuInk)
                    Text("思い出す頃を、自分で決めなくて大丈夫")
                        .font(.caption)
                        .foregroundStyle(Color.fukushuSecondary)
                }
            }

            HStack(spacing: 4) {
                ForEach(Array(intervals.enumerated()), id: \.offset) { index, interval in
                    Text(interval)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(index == 0 ? .white : Color.fukushuAccent)
                        .frame(width: 38, height: 38)
                        .background(index == 0 ? Color.fukushuAccent : Color.fukushuAccentSoft, in: Circle())

                    if index < intervals.count - 1 {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(Color.fukushuSecondary.opacity(0.42))
                            .accessibilityHidden(true)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("復習の目安、1日後、3日後、7日後、14日後、30日後、90日後")

            Text("まずは翌日。その後は 3・7・14・30・90日を目安に表示します。「覚えてる・ちょっと怪しい・忘れた」に合わせて、次の復習日を調整します。")
                .font(.caption)
                .foregroundStyle(Color.fukushuSecondary)
                .lineSpacing(3)
        }
        .cardSurface()
    }
}

struct FukushuDemoView: View {
    var body: some View {
        ZStack {
            Color.fukushuBackground.ignoresSafeArea()

            ScrollView {
                LazyVStack(spacing: 20) {
                    demoNotice
                    ForgettingCurveRhythmCard()
                    planHero
                    scheduleSection
                    linkedReview
                    demoFlow
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 32)
            }
        }
        .navigationTitle("デモ")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }

    private var demoNotice: some View {
        HStack(spacing: 11) {
            Image(systemName: "play.rectangle.fill")
                .foregroundStyle(Color.fukushuAccent)
            VStack(alignment: .leading, spacing: 2) {
                Text("これは見本です")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.fukushuInk)
                Text("実際の記録や予定には追加されません")
                    .font(.caption)
                    .foregroundStyle(Color.fukushuSecondary)
            }
            Spacer()
        }
        .padding(14)
        .background(Color.fukushuAccentSoft, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var planHero: some View {
        VStack(alignment: .leading, spacing: 18) {
            Label("週間スケジュールの例", systemImage: "calendar")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white.opacity(0.82))

            VStack(alignment: .leading, spacing: 5) {
                Text("資格試験の勉強")
                    .font(.title2.weight(.bold))
                Text("今週・できる分だけ")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.80))
            }
            .foregroundStyle(.white)

            HStack(spacing: 0) {
                demoMetric(value: "週5日", label: "学習ペース")
                divider
                demoMetric(value: "30分", label: "1日の目安")
                divider
                demoMetric(value: "1回", label: "進んだ記録")
            }
        }
        .padding(20)
        .background(
            LinearGradient(
                colors: [Color.fukushuAccent, Color(hex: 0x6B62DE)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 26, style: .continuous)
        )
        .shadow(color: Color.fukushuAccent.opacity(0.18), radius: 16, y: 8)
    }

    private func demoMetric(value: String, label: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.headline.weight(.bold))
            Text(label)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.72))
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity)
    }

    private var divider: some View {
        Rectangle()
            .fill(.white.opacity(0.22))
            .frame(width: 1, height: 38)
    }

    private var scheduleSection: some View {
        VStack(spacing: 12) {
            SectionHeading(title: "今週の予定", subtitle: "7月20日〜7月26日")

            VStack(spacing: 0) {
                progressTask
                Divider().padding(.leading, 48)
                demoTask(title: "過去問を解き、答え合わせをする", detail: "目安60分")
                Divider().padding(.leading, 48)
                demoTask(title: "間違えた問題を解き直す", detail: "目安30分")
            }
            .cardSurface(padding: 16)
        }
    }

    private var progressTask: some View {
        HStack(alignment: .top, spacing: 13) {
            Image(systemName: "circle")
                .font(.title3)
                .foregroundStyle(Color.fukushuAccent)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 9) {
                Text("参考書1〜44ページを読み、要点を確認する")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.fukushuInk)

                HStack {
                    Label("10/44ページ", systemImage: "book.pages")
                    Spacer()
                    Text("23%")
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.fukushuAccent)

                ProgressView(value: 10, total: 44)
                    .tint(Color.fukushuAccent)
            }
        }
        .padding(.vertical, 12)
    }

    private func demoTask(title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 13) {
            Image(systemName: "circle")
                .font(.title3)
                .foregroundStyle(Color.fukushuAccent.opacity(0.72))
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.fukushuInk)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(Color.fukushuSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 12)
    }

    private var linkedReview: some View {
        VStack(spacing: 12) {
            SectionHeading(title: "進めながら覚える")

            HStack(alignment: .top, spacing: 13) {
                Image(systemName: "link.circle.fill")
                    .font(.title3)
                    .foregroundStyle(Color.fukushuOrange)
                    .frame(width: 42, height: 42)
                    .background(Color.fukushuOrangeSoft, in: Circle())

                VStack(alignment: .leading, spacing: 5) {
                    Text("参考書で覚えたい言葉")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.fukushuInk)
                    Text("10ページ進めたところで見つけた内容を、その予定に紐づけて復習できます。")
                        .font(.caption)
                        .foregroundStyle(Color.fukushuSecondary)
                        .lineSpacing(2)
                    Label("明日から復習", systemImage: "arrow.clockwise")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.fukushuOrange)
                }
                Spacer(minLength: 0)
            }
            .cardSurface(padding: 16)
        }
    }

    private var demoFlow: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("このデモで分かること")
                .font(.headline)
                .foregroundStyle(Color.fukushuInk)

            demoPoint(icon: "1.circle.fill", text: "ページ数や問題数を、進んだ分だけ記録")
            demoPoint(icon: "2.circle.fill", text: "覚えたい言葉を、その勉強に紐づけて追加")
            demoPoint(icon: "3.circle.fill", text: "忘れそうな頃に「今日の復習」へ表示")
        }
        .cardSurface()
    }

    private func demoPoint(icon: String, text: String) -> some View {
        Label {
            Text(text)
                .font(.subheadline)
                .foregroundStyle(Color.fukushuInk)
        } icon: {
            Image(systemName: icon)
                .foregroundStyle(Color.fukushuMint)
        }
    }
}

private struct DemoSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            FukushuDemoView()
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("閉じる") {
                            dismiss()
                        }
                    }
                }
        }
    }
}
