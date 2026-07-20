import XCTest
import SwiftData
@testable import Fukushu

final class StudyPlanSchedulerTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    func testStudyDatesUseRequestedWeeklyPaceAndStopBeforeExam() {
        let start = date(2026, 1, 1)
        let exam = date(2026, 1, 15)

        let dates = StudyPlanScheduler.studyDates(
            from: start,
            until: exam,
            daysPerWeek: 3,
            calendar: calendar
        )

        XCTAssertEqual(dates.count, 6)
        XCTAssertEqual(dates.first, start)
        XCTAssertTrue(dates.allSatisfy { $0 < exam })
    }

    func testDraftsIncludeEveryFocusAreaThenCreateReviewSessions() {
        let start = date(2026, 2, 1)
        let exam = date(2026, 2, 8)
        let areas = ["数学", "英語", "理科"]

        let drafts = StudyPlanScheduler.makeDrafts(
            planTitle: "期末テスト",
            focusAreas: areas,
            startDate: start,
            examDate: exam,
            daysPerWeek: 7,
            dailyMinutes: 30,
            calendar: calendar
        )

        XCTAssertEqual(drafts.count, 7)
        XCTAssertEqual(Array(drafts.prefix(3).map(\.title)), areas)
        XCTAssertTrue(drafts.prefix(3).allSatisfy { $0.phase == .learn })
        XCTAssertTrue(drafts.dropFirst(3).allSatisfy { $0.phase == .review })
        XCTAssertTrue(drafts.allSatisfy { $0.scheduledDate < exam })
    }

    func testDailyMinutesAreSplitAcrossTasksOnSameDay() {
        let day = date(2026, 3, 1)

        let assignments = StudyPlanScheduler.makeAssignments(
            taskCount: 3,
            availableDates: [day],
            dailyMinutes: 30,
            calendar: calendar
        )

        XCTAssertEqual(assignments.map(\.plannedMinutes), [10, 10, 10])
        XCTAssertEqual(assignments.reduce(0) { $0 + $1.plannedMinutes }, 30)
    }

    func testFewerRemainingTasksAreSpreadAcrossRemainingPeriod() {
        let dates = (1...5).map { date(2026, 4, $0) }

        let distributed = StudyPlanScheduler.distributedDates(
            taskCount: 3,
            availableDates: dates
        )

        XCTAssertEqual(distributed, [dates[0], dates[2], dates[4]])
    }

    func testBlankFocusTextFallsBackToPlanTitle() {
        XCTAssertEqual(
            StudyPlanScheduler.focusAreas(from: "  \n\n", fallbackTitle: "簿記3級"),
            ["簿記3級"]
        )
    }

    func testWeekStartsAlwaysUseMondayAndIncludeCurrentPartialWeek() {
        let starts = StudyPlanScheduler.weekStarts(
            from: date(2026, 7, 22),
            until: date(2026, 8, 5),
            calendar: calendar
        )

        XCTAssertEqual(starts, [date(2026, 7, 20), date(2026, 7, 27), date(2026, 8, 3)])
        XCTAssertTrue(starts.allSatisfy { calendar.component(.weekday, from: $0) == 2 })
    }

    func testWeeklyDraftsAreGroupedByWeekWithoutExceedingWeeklyPace() {
        let drafts = StudyPlanScheduler.makeDrafts(
            planTitle: "試験",
            focusAreas: ["過去問", "答え合わせ"],
            startDate: date(2026, 7, 20),
            examDate: date(2026, 8, 3),
            daysPerWeek: 4,
            dailyMinutes: 30,
            scheduleUnit: .week,
            calendar: calendar
        )

        let grouped = Dictionary(grouping: drafts, by: \.scheduledDate)
        XCTAssertEqual(Set(grouped.keys), Set([date(2026, 7, 20), date(2026, 7, 27)]))
        XCTAssertTrue(drafts.allSatisfy { calendar.component(.weekday, from: $0.scheduledDate) == 2 })
        XCTAssertTrue(grouped.values.allSatisfy { tasks in
            tasks.reduce(0) { $0 + $1.plannedMinutes } <= 120
        })
    }

    func testWeeklyTaskStaysAvailableUntilSundayAndBecomesOverdueNextMonday() {
        let plan = StudyPlan(
            title: "資格試験",
            kind: .qualification,
            examDate: date(2026, 8, 30),
            scheduleUnit: .week
        )
        let task = StudyPlanTask(
            planID: plan.id,
            title: "過去問",
            scheduledDate: date(2026, 7, 20),
            plannedMinutes: 30,
            phase: .learn,
            sortOrder: 0
        )

        XCTAssertTrue(
            StudyPlanScheduler.isTaskAvailable(
                task,
                for: plan,
                on: date(2026, 7, 26),
                calendar: calendar
            )
        )
        XCTAssertFalse(
            StudyPlanScheduler.isTaskOverdue(
                task,
                for: plan,
                on: date(2026, 7, 26),
                calendar: calendar
            )
        )
        XCTAssertTrue(
            StudyPlanScheduler.isTaskOverdue(
                task,
                for: plan,
                on: date(2026, 7, 27),
                calendar: calendar
            )
        )
    }

    @MainActor
    func testWeeklyRebalanceWaitsUntilTheFollowingWeek() throws {
        let schema = Schema([StudyPlan.self, StudyPlanTask.self])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let context = container.mainContext
        let plan = StudyPlan(
            title: "資格試験",
            kind: .qualification,
            examDate: date(2026, 8, 30),
            scheduleUnit: .week,
            dailyMinutes: 30,
            daysPerWeek: 4
        )
        let task = StudyPlanTask(
            planID: plan.id,
            title: "過去問",
            scheduledDate: date(2026, 7, 20),
            plannedMinutes: 30,
            phase: .learn,
            sortOrder: 0
        )
        context.insert(plan)
        context.insert(task)

        StudyPlanScheduler.rebalanceIfNeeded(
            plans: [plan],
            tasks: [task],
            now: date(2026, 7, 26),
            in: context,
            calendar: calendar
        )
        XCTAssertEqual(task.scheduledDate, date(2026, 7, 20))

        StudyPlanScheduler.rebalanceIfNeeded(
            plans: [plan],
            tasks: [task],
            now: date(2026, 7, 27),
            in: context,
            calendar: calendar
        )
        XCTAssertEqual(task.scheduledDate, date(2026, 7, 27))
    }

    @MainActor
    func testRebalanceMovesOnlyUnfinishedOverdueTasks() throws {
        let schema = Schema([StudyPlan.self, StudyPlanTask.self])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let context = container.mainContext
        let today = date(2026, 5, 10)
        let plan = StudyPlan(
            title: "期末テスト",
            kind: .schoolExam,
            examDate: date(2026, 5, 20),
            dailyMinutes: 30,
            daysPerWeek: 7
        )
        let unfinished = StudyPlanTask(
            planID: plan.id,
            title: "数学",
            scheduledDate: date(2026, 5, 8),
            plannedMinutes: 30,
            phase: .learn,
            sortOrder: 0
        )
        let completed = StudyPlanTask(
            planID: plan.id,
            title: "英語",
            scheduledDate: date(2026, 5, 8),
            plannedMinutes: 30,
            phase: .learn,
            sortOrder: 1,
            completedAt: date(2026, 5, 8)
        )
        context.insert(plan)
        context.insert(unfinished)
        context.insert(completed)

        StudyPlanScheduler.rebalanceIfNeeded(
            plans: [plan],
            tasks: [unfinished, completed],
            now: today,
            in: context,
            calendar: calendar
        )

        XCTAssertEqual(unfinished.scheduledDate, today)
        XCTAssertEqual(completed.scheduledDate, date(2026, 5, 8))
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }
}
