import Foundation
import SwiftData

struct StudyPlanTaskDraft: Equatable {
    let title: String
    let scheduledDate: Date
    let plannedMinutes: Int
    let phase: StudyPlanTaskPhase
    let sortOrder: Int
    let progressUnit: StudyProgressUnit?
    let targetAmount: Int?

    init(
        title: String,
        scheduledDate: Date,
        plannedMinutes: Int,
        phase: StudyPlanTaskPhase,
        sortOrder: Int,
        progressUnit: StudyProgressUnit? = nil,
        targetAmount: Int? = nil
    ) {
        self.title = title
        self.scheduledDate = scheduledDate
        self.plannedMinutes = plannedMinutes
        self.phase = phase
        self.sortOrder = sortOrder
        self.progressUnit = progressUnit
        self.targetAmount = targetAmount
    }
}

struct StudyPlanTaskAssignment: Equatable {
    let scheduledDate: Date
    let plannedMinutes: Int
}

enum StudyPlanScheduler {
    static func focusAreas(from text: String, fallbackTitle: String) -> [String] {
        let lines = text
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        return lines.isEmpty ? [fallbackTitle] : lines
    }

    static func studyDates(
        from startDate: Date,
        until examDate: Date,
        daysPerWeek: Int,
        calendar: Calendar = .current
    ) -> [Date] {
        let start = calendar.startOfDay(for: startDate)
        let examDay = calendar.startOfDay(for: examDate)
        guard start < examDay else { return [] }

        let frequency = min(max(1, daysPerWeek), 7)
        let selectedOffsets = Set((0..<frequency).map { index in
            Int(floor(Double(index) * 7 / Double(frequency)))
        })

        var result: [Date] = []
        var cursor = start
        var dayIndex = 0

        while cursor < examDay {
            if selectedOffsets.contains(dayIndex % 7) {
                result.append(cursor)
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
            dayIndex += 1
        }

        return result
    }

    static func startOfWeek(
        for date: Date,
        calendar: Calendar = .current
    ) -> Date {
        let day = calendar.startOfDay(for: date)
        let weekday = calendar.component(.weekday, from: day)
        let daysSinceMonday = (weekday + 5) % 7
        return calendar.date(byAdding: .day, value: -daysSinceMonday, to: day) ?? day
    }

    static func endOfWeek(
        for date: Date,
        calendar: Calendar = .current
    ) -> Date {
        calendar.date(
            byAdding: .day,
            value: 6,
            to: startOfWeek(for: date, calendar: calendar)
        ) ?? calendar.startOfDay(for: date)
    }

    static func weekStarts(
        from startDate: Date,
        until examDate: Date,
        calendar: Calendar = .current
    ) -> [Date] {
        let firstStudyDay = calendar.startOfDay(for: startDate)
        let examDay = calendar.startOfDay(for: examDate)
        guard firstStudyDay < examDay else { return [] }

        var result: [Date] = []
        var cursor = startOfWeek(for: firstStudyDay, calendar: calendar)
        while cursor < examDay {
            result.append(cursor)
            guard let next = calendar.date(byAdding: .day, value: 7, to: cursor) else { break }
            cursor = next
        }
        return result
    }

    static func scheduleDates(
        from startDate: Date,
        until examDate: Date,
        daysPerWeek: Int,
        scheduleUnit: StudyPlanScheduleUnit,
        calendar: Calendar = .current
    ) -> [Date] {
        switch scheduleUnit {
        case .day:
            studyDates(
                from: startDate,
                until: examDate,
                daysPerWeek: daysPerWeek,
                calendar: calendar
            )
        case .week:
            weekStarts(from: startDate, until: examDate, calendar: calendar)
        }
    }

    static func scheduleAnchor(
        for date: Date,
        scheduleUnit: StudyPlanScheduleUnit,
        calendar: Calendar = .current
    ) -> Date {
        switch scheduleUnit {
        case .day: calendar.startOfDay(for: date)
        case .week: startOfWeek(for: date, calendar: calendar)
        }
    }

    static func isTaskAvailable(
        _ task: StudyPlanTask,
        for plan: StudyPlan,
        on date: Date = .now,
        calendar: Calendar = .current
    ) -> Bool {
        scheduleAnchor(for: task.scheduledDate, scheduleUnit: plan.scheduleUnit, calendar: calendar) ==
            scheduleAnchor(for: date, scheduleUnit: plan.scheduleUnit, calendar: calendar)
    }

    static func isTaskOverdue(
        _ task: StudyPlanTask,
        for plan: StudyPlan,
        on date: Date = .now,
        calendar: Calendar = .current
    ) -> Bool {
        scheduleAnchor(for: task.scheduledDate, scheduleUnit: plan.scheduleUnit, calendar: calendar) <
            scheduleAnchor(for: date, scheduleUnit: plan.scheduleUnit, calendar: calendar)
    }

    static func makeDrafts(
        planTitle: String,
        focusAreas: [String],
        startDate: Date,
        examDate: Date,
        daysPerWeek: Int,
        dailyMinutes: Int,
        scheduleUnit: StudyPlanScheduleUnit = .day,
        calendar: Calendar = .current
    ) -> [StudyPlanTaskDraft] {
        let cleanAreas = focusAreas
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let areas = cleanAreas.isEmpty ? [planTitle] : cleanAreas
        let studyDayCount = studyDates(
            from: startDate,
            until: examDate,
            daysPerWeek: daysPerWeek,
            calendar: calendar
        ).count
        let dates = scheduleDates(
            from: startDate,
            until: examDate,
            daysPerWeek: daysPerWeek,
            scheduleUnit: scheduleUnit,
            calendar: calendar
        )
        guard !dates.isEmpty else { return [] }

        // Every entered topic appears at least once. Remaining study days become
        // natural practice/review sessions, leaving the user no plan math to do.
        let minimumReviewCount = min(areas.count, max(1, studyDayCount / 3))
        let taskCount = max(studyDayCount, areas.count + minimumReviewCount)
        let assignments = makeAssignments(
            taskCount: taskCount,
            availableDates: dates,
            dailyMinutes: dailyMinutes,
            scheduleUnit: scheduleUnit,
            daysPerWeek: daysPerWeek,
            calendar: calendar
        )

        return assignments.enumerated().map { index, assignment in
            let isFirstPass = index < areas.count
            let title = areas[index % areas.count]
            let progressGoal = StudyProgressEstimator.infer(from: title)
            return StudyPlanTaskDraft(
                title: title,
                scheduledDate: assignment.scheduledDate,
                plannedMinutes: assignment.plannedMinutes,
                phase: isFirstPass ? .learn : .review,
                sortOrder: index,
                progressUnit: isFirstPass ? progressGoal?.unit : nil,
                targetAmount: isFirstPass ? progressGoal?.targetAmount : nil
            )
        }
    }

    static func makeAssignments(
        taskCount: Int,
        availableDates: [Date],
        dailyMinutes: Int,
        scheduleUnit: StudyPlanScheduleUnit = .day,
        daysPerWeek: Int = 1,
        calendar: Calendar = .current
    ) -> [StudyPlanTaskAssignment] {
        guard taskCount > 0, !availableDates.isEmpty else { return [] }

        let dates = distributedDates(taskCount: taskCount, availableDates: availableDates)
        let normalizedDates = dates.map { calendar.startOfDay(for: $0) }
        let countsByDate = Dictionary(grouping: normalizedDates, by: { $0 }).mapValues(\.count)
        var usedByDate: [Date: Int] = [:]

        return normalizedDates.map { date in
            let count = countsByDate[date, default: 1]
            let used = usedByDate[date, default: 0]
            usedByDate[date] = used + 1

            let target = max(1, dailyMinutes)
            let capacityMultiplier = scheduleUnit == .week ? min(max(1, daysPerWeek), 7) : 1
            let capacity = target * capacityMultiplier
            let base = max(1, capacity / count)
            let remainder = max(0, capacity - (base * count))
            let minutes = min(target, base + (used < remainder ? 1 : 0))
            return StudyPlanTaskAssignment(scheduledDate: date, plannedMinutes: minutes)
        }
    }

    static func distributedDates(taskCount: Int, availableDates: [Date]) -> [Date] {
        guard taskCount > 0, !availableDates.isEmpty else { return [] }
        guard availableDates.count > 1 else {
            return Array(repeating: availableDates[0], count: taskCount)
        }

        if taskCount == 1 { return [availableDates[0]] }

        if taskCount >= availableDates.count {
            return (0..<taskCount).map { index in
                availableDates[(index * availableDates.count) / taskCount]
            }
        }

        return (0..<taskCount).map { index in
            let progress = Double(index) / Double(taskCount - 1)
            let dateIndex = Int((progress * Double(availableDates.count - 1)).rounded())
            return availableDates[dateIndex]
        }
    }

    @MainActor
    static func rebalanceIfNeeded(
        plans: [StudyPlan],
        tasks: [StudyPlanTask],
        now: Date = .now,
        in context: ModelContext,
        calendar: Calendar = .current
    ) {
        var changed = false

        for plan in plans where !plan.isArchived {
            let today = calendar.startOfDay(for: now)
            let examDay = calendar.startOfDay(for: plan.examDate)
            guard today < examDay else { continue }

            let remaining = tasks
                .filter { $0.planID == plan.id && !$0.isCompleted }
                .sorted { $0.sortOrder < $1.sortOrder }
            guard remaining.contains(where: {
                isTaskOverdue($0, for: plan, on: today, calendar: calendar)
            }) else {
                continue
            }

            let availableDates = scheduleDates(
                from: today,
                until: plan.examDate,
                daysPerWeek: plan.daysPerWeek,
                scheduleUnit: plan.scheduleUnit,
                calendar: calendar
            )
            let assignments = makeAssignments(
                taskCount: remaining.count,
                availableDates: availableDates,
                dailyMinutes: plan.dailyMinutes,
                scheduleUnit: plan.scheduleUnit,
                daysPerWeek: plan.daysPerWeek,
                calendar: calendar
            )
            guard assignments.count == remaining.count else { continue }

            for (task, assignment) in zip(remaining, assignments) {
                task.scheduledDate = assignment.scheduledDate
                task.plannedMinutes = assignment.plannedMinutes
            }
            changed = true
        }

        if changed { try? context.save() }
    }

    @MainActor
    static func rebalance(
        plan: StudyPlan,
        tasks: [StudyPlanTask],
        from startDate: Date = .now,
        in context: ModelContext,
        calendar: Calendar = .current
    ) {
        let remaining = tasks
            .filter { $0.planID == plan.id && !$0.isCompleted }
            .sorted { $0.sortOrder < $1.sortOrder }
        let dates = scheduleDates(
            from: startDate,
            until: plan.examDate,
            daysPerWeek: plan.daysPerWeek,
            scheduleUnit: plan.scheduleUnit,
            calendar: calendar
        )
        let assignments = makeAssignments(
            taskCount: remaining.count,
            availableDates: dates,
            dailyMinutes: plan.dailyMinutes,
            scheduleUnit: plan.scheduleUnit,
            daysPerWeek: plan.daysPerWeek,
            calendar: calendar
        )
        guard assignments.count == remaining.count else { return }

        for (task, assignment) in zip(remaining, assignments) {
            task.scheduledDate = assignment.scheduledDate
            task.plannedMinutes = assignment.plannedMinutes
        }
        try? context.save()
    }
}
