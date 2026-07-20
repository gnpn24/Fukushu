import Foundation

struct ReviewDecision: Equatable {
    let stage: Int
    let nextReviewAt: Date?
}
enum ReviewScheduler {
    static let intervalsInDays = [1, 3, 7, 14, 30, 90]

    static func firstReviewDate(
        after studiedAt: Date,
        calendar: Calendar = .current
    ) -> Date {
        date(daysAfter: studiedAt, days: intervalsInDays[0], calendar: calendar)
    }

    static func decision(
        for result: ReviewResult,
        currentStage: Int,
        reviewedAt: Date,
        calendar: Calendar = .current
    ) -> ReviewDecision {
        switch result {
        case .remembered:
            let newStage = min(max(0, currentStage) + 1, intervalsInDays.count)
            guard newStage < intervalsInDays.count else {
                return ReviewDecision(stage: newStage, nextReviewAt: nil)
            }
            return ReviewDecision(
                stage: newStage,
                nextReviewAt: date(
                    daysAfter: reviewedAt,
                    days: intervalsInDays[newStage],
                    calendar: calendar
                )
            )

        case .unsure:
            let newStage = max(0, currentStage - 1)
            return ReviewDecision(
                stage: newStage,
                nextReviewAt: date(daysAfter: reviewedAt, days: 2, calendar: calendar)
            )

        case .forgotten:
            return ReviewDecision(
                stage: 0,
                nextReviewAt: date(daysAfter: reviewedAt, days: 1, calendar: calendar)
            )
        }
    }

    private static func date(daysAfter date: Date, days: Int, calendar: Calendar) -> Date {
        let start = calendar.startOfDay(for: date)
        return calendar.date(byAdding: .day, value: days, to: start) ?? date
    }
}
