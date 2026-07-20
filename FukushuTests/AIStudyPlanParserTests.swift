import XCTest
@testable import Fukushu

final class AIStudyPlanParserTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    func testParsesPastQuestionCenteredSchedule() throws {
        let text = """
        AIからの説明です。
        [学習計画]
        種類: 資格試験
        タイトル: ネットワーク資格
        試験日: 2026-09-03
        計画単位: 日付
        週の学習日数: 4
        1日の目安: 30
        方針: 過去問を解きながら覚える
        予定:
        2026-07-21 | 過去問 問1〜20を解く | 30 | すすめる | 問 | 20
        2026-07-22 | 問1〜20の間違いを参考書で確認 | 20 | 見直す | 問 | 20
        [/学習計画]
        """

        let parsed = try XCTUnwrap(AIStudyPlanParser.parse(text, calendar: calendar))

        XCTAssertEqual(parsed.kind, .qualification)
        XCTAssertEqual(parsed.title, "ネットワーク資格")
        XCTAssertEqual(parsed.examDate, date(2026, 9, 3))
        XCTAssertEqual(parsed.scheduleUnit, .day)
        XCTAssertEqual(parsed.daysPerWeek, 4)
        XCTAssertEqual(parsed.dailyMinutes, 30)
        XCTAssertEqual(parsed.strategy, "過去問を解きながら覚える")
        XCTAssertEqual(parsed.tasks.count, 2)
        XCTAssertEqual(parsed.tasks[0].phase, .learn)
        XCTAssertEqual(parsed.tasks[1].phase, .review)
        XCTAssertEqual(parsed.tasks[1].plannedMinutes, 20)
        XCTAssertEqual(parsed.tasks[0].progressUnit, .question)
        XCTAssertEqual(parsed.tasks[0].targetAmount, 20)
    }

    func testAcceptsFullWidthSeparatorsAndMarkdownTable() throws {
        let text = """
        [学習計画]
        種類：学校の試験
        タイトル：期末テスト
        試験日：2026/08/10
        週の学習日数：5日
        1日の目安：45分
        予定：
        | 日付 | 内容 | 時間 | 種類 |
        | --- | --- | --- | --- |
        | 2026-07-25 ｜ 数学の過去問を解く ｜ 45 ｜ すすめる |
        [/学習計画]
        """

        let parsed = try XCTUnwrap(AIStudyPlanParser.parse(text, calendar: calendar))

        XCTAssertEqual(parsed.kind, .schoolExam)
        XCTAssertEqual(parsed.examDate, date(2026, 8, 10))
        XCTAssertEqual(parsed.daysPerWeek, 5)
        XCTAssertEqual(parsed.dailyMinutes, 45)
        XCTAssertEqual(parsed.tasks.first?.title, "数学の過去問を解く")
    }

    func testInvalidTaskDateFallsBackInsideRemainingPeriod() throws {
        let parsed = ParsedAIStudyPlan(
            kind: .qualification,
            title: "試験",
            examDate: date(2026, 8, 1),
            daysPerWeek: 4,
            dailyMinutes: 30,
            strategy: nil,
            tasks: [
                ParsedAIStudyPlanTask(
                    scheduledDate: date(2026, 7, 1),
                    title: "過去問1回目",
                    plannedMinutes: 30,
                    phase: .learn
                ),
                ParsedAIStudyPlanTask(
                    scheduledDate: date(2026, 7, 30),
                    title: "間違いの解き直し",
                    plannedMinutes: 20,
                    phase: .review
                )
            ]
        )

        let drafts = AIStudyPlanParser.makeDrafts(
            from: parsed,
            startDate: date(2026, 7, 20),
            calendar: calendar
        )

        XCTAssertEqual(drafts.count, 2)
        XCTAssertGreaterThanOrEqual(drafts[0].scheduledDate, date(2026, 7, 20))
        XCTAssertLessThan(drafts[0].scheduledDate, parsed.examDate)
        XCTAssertEqual(drafts[1].scheduledDate, date(2026, 7, 30))
    }

    func testParsesWeeklyPlanAndNormalizesDatesToMonday() throws {
        let text = """
        [学習計画]
        種類: 資格試験
        タイトル: 情報処理安全確保支援士
        試験日: 2026-11-08
        計画単位: 週間
        週の学習日数: 4
        1日の目安: 30
        方針: 過去問の間違いから覚え、曜日は週の中で調整する
        予定:
        2026-07-22の週 | 午前IIの過去問を解く | 60 | すすめる
        2026-07-29の週 | 間違えた問題を解き直す | 45 | 見直す
        [/学習計画]
        """

        let parsed = try XCTUnwrap(AIStudyPlanParser.parse(text, calendar: calendar))
        let drafts = AIStudyPlanParser.makeDrafts(
            from: parsed,
            startDate: date(2026, 7, 20),
            calendar: calendar
        )

        XCTAssertEqual(parsed.scheduleUnit, .week)
        XCTAssertEqual(drafts.map(\.scheduledDate), [date(2026, 7, 20), date(2026, 7, 27)])
        XCTAssertEqual(drafts.map(\.plannedMinutes), [60, 45])
    }

    func testOlderPlanWithoutScheduleUnitDefaultsToDaily() throws {
        let text = """
        [学習計画]
        種類: その他
        タイトル: 発表準備
        試験日: 2026-08-10
        予定:
        2026-07-25 | 原稿を読む | 20 | すすめる
        [/学習計画]
        """

        let parsed = try XCTUnwrap(AIStudyPlanParser.parse(text, calendar: calendar))
        XCTAssertEqual(parsed.scheduleUnit, .day)
    }

    func testInfersPageGoalFromOlderFourColumnPlan() throws {
        let text = """
        [学習計画]
        種類: 資格試験
        タイトル: 試験
        試験日: 2026-08-10
        予定:
        2026-07-25 | 参考書1〜44ページを読む | 30 | すすめる
        [/学習計画]
        """

        let parsed = try XCTUnwrap(AIStudyPlanParser.parse(text, calendar: calendar))
        XCTAssertEqual(parsed.tasks.first?.progressUnit, .page)
        XCTAssertEqual(parsed.tasks.first?.targetAmount, 44)
    }

    func testRejectsTextWithoutCompletePlanBlock() {
        XCTAssertNil(AIStudyPlanParser.parse("タイトル: 試験\n予定: 明日やる", calendar: calendar))
        XCTAssertNil(AIStudyPlanParser.parse("[学習計画]\nタイトル: 試験", calendar: calendar))
    }

    func testPromptCreatesAPlanAfterOneShortQuestionRoundAndAcceptsPhotos() {
        let prompt = AIStudyPlanParser.prompt(referenceDate: date(2026, 7, 20), calendar: calendar)

        XCTAssertTrue(prompt.contains("質問は最初の1回だけ"))
        XCTAssertTrue(prompt.contains("最大3項目"))
        XCTAssertTrue(prompt.contains("再質問せず"))
        XCTAssertTrue(prompt.contains("3点がすでに分かる場合は質問せず"))
        XCTAssertTrue(prompt.contains("表紙・目次・章構成・問題一覧"))
        XCTAssertTrue(prompt.contains("写真を添付"))
        XCTAssertTrue(prompt.contains("追加の確認や了承待ちはしません"))
        XCTAssertTrue(prompt.contains("日付単位"))
        XCTAssertTrue(prompt.contains("週間単位"))
        XCTAssertTrue(prompt.contains("計画単位: 日付"))
        XCTAssertTrue(prompt.contains("その週の月曜日"))
        XCTAssertTrue(prompt.contains("過去問中心"))
        XCTAssertTrue(prompt.contains("学校の試験"))
        XCTAssertTrue(prompt.contains("途中まででも達成感"))
        XCTAssertTrue(prompt.contains("ページ | 44"))
        XCTAssertTrue(prompt.contains("[学習計画]"))
        XCTAssertTrue(prompt.contains("2026-07-20"))
        XCTAssertFalse(prompt.contains("必ず本人の確認"))
        XCTAssertFalse(prompt.contains("この方針と予定の単位で進めてよいですか？"))
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }
}
