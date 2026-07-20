import XCTest
@testable import Fukushu

final class ReviewSchedulerTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private var referenceDate: Date {
        Date(timeIntervalSince1970: 1_735_689_600) // 2025-01-01 00:00:00 UTC
    }

    func testFirstReviewIsOneDayLater() {
        let result = ReviewScheduler.firstReviewDate(after: referenceDate, calendar: calendar)
        XCTAssertEqual(result, calendar.date(byAdding: .day, value: 1, to: referenceDate))
    }

    func testRememberedMovesThroughIntervals() {
        let result = ReviewScheduler.decision(
            for: .remembered,
            currentStage: 0,
            reviewedAt: referenceDate,
            calendar: calendar
        )

        XCTAssertEqual(result.stage, 1)
        XCTAssertEqual(result.nextReviewAt, calendar.date(byAdding: .day, value: 3, to: referenceDate))
    }

    func testFinalRememberedReviewCompletesSchedule() {
        let result = ReviewScheduler.decision(
            for: .remembered,
            currentStage: 5,
            reviewedAt: referenceDate,
            calendar: calendar
        )

        XCTAssertEqual(result.stage, 6)
        XCTAssertNil(result.nextReviewAt)
    }

    func testUnsureStepsBackAndReturnsInTwoDays() {
        let result = ReviewScheduler.decision(
            for: .unsure,
            currentStage: 3,
            reviewedAt: referenceDate,
            calendar: calendar
        )

        XCTAssertEqual(result.stage, 2)
        XCTAssertEqual(result.nextReviewAt, calendar.date(byAdding: .day, value: 2, to: referenceDate))
    }

    func testForgottenRestartsTomorrow() {
        let result = ReviewScheduler.decision(
            for: .forgotten,
            currentStage: 4,
            reviewedAt: referenceDate,
            calendar: calendar
        )

        XCTAssertEqual(result.stage, 0)
        XCTAssertEqual(result.nextReviewAt, calendar.date(byAdding: .day, value: 1, to: referenceDate))
    }
}
