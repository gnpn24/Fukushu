import Charts
import SwiftData
import SwiftUI
import UIKit

struct ProfileView: View {
    @Query(sort: \StudyItem.studiedAt, order: .reverse) private var items: [StudyItem]
    @Query(sort: \StudySession.startedAt, order: .reverse) private var sessions: [StudySession]
    @Query(sort: \ReviewHistory.reviewedAt, order: .reverse) private var histories: [ReviewHistory]

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    private var todaySeconds: Int { StudyAnalytics.todayDuration(sessions: sessions) }
    private var weekSeconds: Int { StudyAnalytics.weekDuration(sessions: sessions) }
    private var monthSeconds: Int { StudyAnalytics.monthDuration(sessions: sessions) }
    private var totalSeconds: Int { StudyAnalytics.totalDuration(sessions: sessions) }
    private var streak: Int { StudyAnalytics.currentStreak(items: items, sessions: sessions) }
    private var chartData: [DailyStudyPoint] { StudyAnalytics.recentDays(count: 7, sessions: sessions) }

    private var weekDays: Int {
        guard let interval = Calendar.current.dateInterval(of: .weekOfYear, for: .now) else { return 0 }
        return StudyAnalytics.studyDays(items: items, sessions: sessions, in: interval)
    }

    private var monthDays: Int {
        guard let interval = Calendar.current.dateInterval(of: .month, for: .now) else { return 0 }
        return StudyAnalytics.studyDays(items: items, sessions: sessions, in: interval)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.fukushuBackground.ignoresSafeArea()

                ScrollView {
                    LazyVStack(spacing: 22) {
                        TopLevelHeader(title: "マイページ")
                        encouragementCard

                        VStack(spacing: 12) {
                            SectionHeading(title: "勉強時間")
                            LazyVGrid(columns: columns, spacing: 12) {
                                MetricCard(title: "今日", value: DurationText.compact(todaySeconds), icon: "sun.max.fill", tint: .fukushuOrange)
                                MetricCard(title: "今週", value: DurationText.compact(weekSeconds), icon: "calendar", tint: .fukushuMint)
                                MetricCard(title: "今月", value: DurationText.compact(monthSeconds), icon: "calendar.badge.clock", tint: .fukushuAccent)
                                MetricCard(title: "これまで", value: DurationText.compact(totalSeconds), icon: "hourglass", tint: .fukushuAccent)
                            }
                        }

                        chartSection
                        continuitySection
                        settingsSection
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 32)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var encouragementCard: some View {
        HStack(spacing: 16) {
            Image(systemName: encouragementIcon)
                .font(.title2.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 54, height: 54)
                .background(.white.opacity(0.17), in: Circle())

            VStack(alignment: .leading, spacing: 5) {
                Text(encouragementTitle)
                    .font(.headline)
                    .foregroundStyle(.white)
                Text(encouragementBody)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.84))
                    .lineSpacing(2)
            }
            Spacer(minLength: 0)
        }
        .padding(20)
        .background(
            LinearGradient(
                colors: [Color.fukushuMint, Color(hex: 0x4CA9B6)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
    }

    private var chartSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeading(title: "直近7日")

            Chart(chartData) { point in
                BarMark(
                    x: .value("日", point.date, unit: .day),
                    y: .value("分", Double(point.seconds) / 60)
                )
                .foregroundStyle(
                    Calendar.current.isDateInToday(point.date)
                        ? Color.fukushuAccent
                        : Color.fukushuAccent.opacity(0.35)
                )
                .cornerRadius(6)
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .day)) { value in
                    AxisValueLabel(format: .dateTime.weekday(.narrow))
                        .foregroundStyle(Color.fukushuSecondary)
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading) { value in
                    AxisGridLine().foregroundStyle(Color.secondary.opacity(0.12))
                    AxisValueLabel {
                        if let minutes = value.as(Double.self) {
                            Text("\(Int(minutes))分")
                        }
                    }
                    .foregroundStyle(Color.fukushuSecondary)
                }
            }
            .frame(height: 190)
        }
        .cardSurface()
    }

    private var continuitySection: some View {
        VStack(spacing: 12) {
            SectionHeading(title: "続けられています")

            VStack(spacing: 0) {
                continuityRow(icon: "calendar.badge.checkmark", color: .fukushuMint, text: "今週は\(weekDays)日、勉強しました")
                Divider().padding(.leading, 44)
                continuityRow(icon: "calendar", color: .fukushuAccent, text: "今月は\(monthDays)日、勉強しました")
                Divider().padding(.leading, 44)
                continuityRow(icon: "arrow.clockwise.circle.fill", color: .fukushuOrange, text: "これまでに\(histories.count)回、復習しました")
                if streak > 0 {
                    Divider().padding(.leading, 44)
                    continuityRow(icon: "flame.fill", color: .fukushuOrange, text: "\(streak)日続けて積み上げています")
                }
                if previousWeekDifferenceText != nil {
                    Divider().padding(.leading, 44)
                    continuityRow(icon: "chart.line.uptrend.xyaxis", color: .fukushuMint, text: previousWeekDifferenceText ?? "")
                }
            }
            .cardSurface(padding: 16)

            Text("毎日でなくても大丈夫。戻ってきた日から、また続きます。")
                .font(.caption)
                .foregroundStyle(Color.fukushuSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var settingsSection: some View {
        VStack(spacing: 12) {
            SectionHeading(title: "設定・便利な機能")
            VStack(spacing: 0) {
                NavigationLink {
                    FukushuDemoView()
                } label: {
                    settingsRow(
                        icon: "play.rectangle.fill",
                        color: .fukushuAccent,
                        title: "使い方とデモ",
                        subtitle: "忘却曲線の考え方を見本で確認"
                    )
                }
                .buttonStyle(.plain)

                Divider().padding(.leading, 50)

                NavigationLink {
                    NotificationSettingsView()
                } label: {
                    settingsRow(icon: "bell.fill", color: .fukushuOrange, title: "復習の通知", subtitle: "やさしく思い出す")
                }
                .buttonStyle(.plain)

                Divider().padding(.leading, 50)

                NavigationLink {
                    AIPromptView()
                } label: {
                    settingsRow(icon: "wand.and.stars", color: .fukushuAccent, title: "AIと連携", subtitle: "復習内容・学習計画を作る")
                }
                .buttonStyle(.plain)

                Divider().padding(.leading, 50)

                HStack(spacing: 13) {
                    Image(systemName: "lock.shield.fill")
                        .foregroundStyle(Color.fukushuMint)
                        .frame(width: 36, height: 36)
                        .background(Color.fukushuMintSoft, in: Circle())
                    VStack(alignment: .leading, spacing: 3) {
                        Text("端末内に保存")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.fukushuInk)
                        Text("ログインもサーバー送信もありません")
                            .font(.caption)
                            .foregroundStyle(Color.fukushuSecondary)
                    }
                    Spacer()
                }
                .padding(.vertical, 12)
            }
            .cardSurface(padding: 16)
        }
    }

    private func continuityRow(icon: String, color: Color, text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(color)
                .frame(width: 32)
            Text(text)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.fukushuInk)
            Spacer()
        }
        .padding(.vertical, 12)
    }

    private func settingsRow(icon: String, color: Color, title: String, subtitle: String) -> some View {
        HStack(spacing: 13) {
            Image(systemName: icon)
                .foregroundStyle(color)
                .frame(width: 36, height: 36)
                .background(color.opacity(0.12), in: Circle())
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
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
        .padding(.vertical, 12)
    }

    private var encouragementIcon: String {
        if todaySeconds > 0 { return "sparkles" }
        if weekDays > 0 { return "leaf.fill" }
        return "hand.wave.fill"
    }

    private var encouragementTitle: String {
        if todaySeconds > 0 { return "今日も積み上がっています" }
        if weekDays > 0 { return "自分のペースで続いています" }
        return "いつでも、ここから再開できます"
    }

    private var encouragementBody: String {
        if todaySeconds > 0 { return "\(DurationText.compact(todaySeconds))も勉強できました。" }
        if weekDays > 0 { return "今週は\(weekDays)日、勉強に向き合えています。" }
        return "まずは1分だけでも十分です。"
    }

    private var previousWeekDifferenceText: String? {
        let difference = StudyAnalytics.previousWeekDifference(sessions: sessions)
        guard difference > 0 else { return nil }
        return "先週より\(DurationText.compact(difference))多く勉強しています"
    }
}

private struct NotificationSettingsView: View {
    @AppStorage("reminderEnabled") private var reminderEnabled = false
    @AppStorage("reminderHour") private var reminderHour = 20
    @AppStorage("reminderMinute") private var reminderMinute = 0

    @State private var permissionDenied = false

    var body: some View {
        Form {
            Section {
                Toggle("勉強と復習をやさしく通知", isOn: toggleBinding)
                    .tint(Color.fukushuAccent)

                if reminderEnabled {
                    DatePicker("通知する時間", selection: timeBinding, displayedComponents: .hourAndMinute)
                }
            } footer: {
                Text("初期設定は20:00です。プレッシャーをかけず、今日の予定や復習を少しだけ見るきっかけを届けます。")
            }

            if permissionDenied {
                Section {
                    Label("通知が許可されていません。iPhoneの設定から「復習」の通知を許可できます。", systemImage: "exclamationmark.circle")
                        .font(.subheadline)
                        .foregroundStyle(Color.fukushuSecondary)
                }
            }

            Section("通知の例") {
                VStack(alignment: .leading, spacing: 7) {
                    Text("今日の勉強を、少しだけ 📚")
                        .font(.headline)
                    Text("復習や予定を、1分だけ見てみませんか？")
                        .font(.subheadline)
                        .foregroundStyle(Color.fukushuSecondary)
                }
                .padding(.vertical, 5)
            }
        }
        .navigationTitle("復習の通知")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }

    private var toggleBinding: Binding<Bool> {
        Binding(
            get: { reminderEnabled },
            set: { newValue in
                if newValue {
                    Task {
                        let granted = await ReminderManager.enable(hour: reminderHour, minute: reminderMinute)
                        reminderEnabled = granted
                        permissionDenied = !granted
                    }
                } else {
                    reminderEnabled = false
                    permissionDenied = false
                    ReminderManager.disable()
                }
            }
        )
    }

    private var timeBinding: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(
                    bySettingHour: reminderHour,
                    minute: reminderMinute,
                    second: 0,
                    of: .now
                ) ?? .now
            },
            set: { date in
                reminderHour = Calendar.current.component(.hour, from: date)
                reminderMinute = Calendar.current.component(.minute, from: date)
                guard reminderEnabled else { return }
                Task {
                    try? await ReminderManager.schedule(hour: reminderHour, minute: reminderMinute)
                }
            }
        )
    }
}

private struct AIPromptView: View {
    @State private var copied = false
    @State private var showingAIPlan = false

    var body: some View {
        ZStack {
            Color.fukushuBackground.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 12) {
                        Label("試験までの学習計画を作る", systemImage: "calendar.badge.plus")
                            .font(.headline)
                            .foregroundStyle(Color.fukushuAccent)
                        Text("目標・ざっくりしたペース・好きな勉強方法を伝えるだけ。参考書は表紙や目次の写真でも、日付ごと・週ごとの計画を作れます。")
                            .font(.subheadline)
                            .foregroundStyle(Color.fukushuSecondary)
                            .lineSpacing(4)
                        Button {
                            showingAIPlan = true
                        } label: {
                            Label("AIと学習計画を作る", systemImage: "wand.and.stars")
                        }
                        .buttonStyle(FilledActionButtonStyle())
                    }
                    .cardSurface()

                    VStack(alignment: .leading, spacing: 8) {
                        Label("復習する内容を整える", systemImage: "sparkles")
                            .font(.headline)
                            .foregroundStyle(Color.fukushuAccent)
                        Text("下の文章をAIに送り、返ってきた内容を新規記録の「元のテキスト」に貼り付けます。AI形式を読み取るだけで、タイトル・メモ・確認ポイントが入ります。")
                            .font(.subheadline)
                            .foregroundStyle(Color.fukushuSecondary)
                            .lineSpacing(4)
                    }
                    .cardSurface()

                    Text(AIReviewParser.prompt)
                        .font(.callout.monospaced())
                        .foregroundStyle(Color.fukushuInk)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .cardSurface()

                    Button {
                        UIPasteboard.general.string = AIReviewParser.prompt
                        copied = true
                    } label: {
                        Label(copied ? "コピーしました" : "プロンプトをコピー", systemImage: copied ? "checkmark" : "doc.on.doc")
                    }
                    .buttonStyle(FilledActionButtonStyle(color: copied ? .fukushuMint : .fukushuAccent))
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 30)
            }
        }
        .navigationTitle("AIと連携")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .sheet(isPresented: $showingAIPlan) {
            AIStudyPlanImportView()
        }
    }
}
