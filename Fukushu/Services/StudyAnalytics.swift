import Foundation

struct DailyStudyPoint: Identifiable {
    let date: Date
    let seconds: Int

    var id: Date { date }
}
enum StudyAnalytics {
    static func duration(
        in interval: DateInterval,
        sessions: [StudySession]
    ) -> Int {
        sessions
            .filter { interval.contains($0.startedAt) }
            .reduce(0) { $0 + $1.durationSeconds }
    }

    static func todayDuration(
        sessions: [StudySession],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> Int {
        guard let interval = calendar.dateInterval(of: .day, for: now) else { return 0 }
        return duration(in: interval, sessions: sessions)
    }

    static func weekDuration(
        sessions: [StudySession],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> Int {
        guard let interval = calendar.dateInterval(of: .weekOfYear, for: now) else { return 0 }
        return duration(in: interval, sessions: sessions)
    }

    static func monthDuration(
        sessions: [StudySession],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> Int {
        guard let interval = calendar.dateInterval(of: .month, for: now) else { return 0 }
        return duration(in: interval, sessions: sessions)
    }

    static func totalDuration(sessions: [StudySession]) -> Int {
        sessions.reduce(0) { $0 + $1.durationSeconds }
    }

    static func studyDays(
        items: [StudyItem],
        sessions: [StudySession],
        in interval: DateInterval,
        calendar: Calendar = .current
    ) -> Int {
        let itemDays = items
            .map(\.studiedAt)
            .filter(interval.contains)
            .map(calendar.startOfDay(for:))
        let sessionDays = sessions
            .map(\.startedAt)
            .filter(interval.contains)
            .map(calendar.startOfDay(for:))
        return Set(itemDays + sessionDays).count
    }

    static func currentStreak(
        items: [StudyItem],
        sessions: [StudySession],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> Int {
        let days = Set(
            items.map { calendar.startOfDay(for: $0.studiedAt) }
                + sessions.map { calendar.startOfDay(for: $0.startedAt) }
        )
        guard !days.isEmpty else { return 0 }

        let today = calendar.startOfDay(for: now)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today) ?? today
        let anchor: Date
        if days.contains(today) {
            anchor = today
        } else if days.contains(yesterday) {
            anchor = yesterday
        } else {
            return 0
        }

        var count = 0
        var cursor = anchor
        while days.contains(cursor) {
            count += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = previous
        }
        return count
    }

    static func recentDays(
        count: Int,
        sessions: [StudySession],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [DailyStudyPoint] {
        let today = calendar.startOfDay(for: now)
        return (0..<count).reversed().compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: -offset, to: today),
                  let interval = calendar.dateInterval(of: .day, for: date) else {
                return nil
            }
            return DailyStudyPoint(date: date, seconds: duration(in: interval, sessions: sessions))
        }
    }

    static func previousWeekDifference(
        sessions: [StudySession],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> Int {
        guard let thisWeek = calendar.dateInterval(of: .weekOfYear, for: now),
              let previousStart = calendar.date(byAdding: .weekOfYear, value: -1, to: thisWeek.start),
              let previousWeek = calendar.dateInterval(of: .weekOfYear, for: previousStart) else {
            return 0
        }
        return duration(in: thisWeek, sessions: sessions) - duration(in: previousWeek, sessions: sessions)
    }
}
