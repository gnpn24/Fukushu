#if DEBUG
import Foundation
import SwiftData

@MainActor
enum PreviewDataSeeder {
    static func seedIfRequested(in context: ModelContext) {
        guard ProcessInfo.processInfo.arguments.contains("-seed-sample-data") else { return }
        let descriptor = FetchDescriptor<StudyItem>()
        let existingItems = (try? context.fetch(descriptor)) ?? []
        if !existingItems.isEmpty {
            for item in existingItems where item.studyTagName == nil {
                item.studyTagName = item.word == nil ? "学習" : "英語"
                item.studyTagColor = item.word == nil ? .indigo : .mint
            }
            try? context.save()
            return
        }

        let calendar = Calendar.current
        let now = Date.now
        let yesterday = calendar.date(byAdding: .day, value: -1, to: now) ?? now
        let threeDaysAgo = calendar.date(byAdding: .day, value: -3, to: now) ?? now
        let weekAgo = calendar.date(byAdding: .day, value: -7, to: now) ?? now

        let keyPoint = StudyItem(
            title: "今日の授業の要点",
            memo: "あとで思い出したいポイントを短く残したメモ。",
            sourceType: .quick,
            checkpoints: "自分の言葉で説明できる？",
            studyTagName: "学校",
            studyTagColor: .indigo,
            studiedAt: yesterday,
            nextReviewAt: calendar.date(byAdding: .hour, value: -1, to: now)
        )
        let referenceBook = StudyItem(
            title: "使っている参考書",
            sourceType: .book,
            bookTitle: "資格試験の参考書",
            pageFrom: 1,
            pageTo: 10,
            studyTagName: "資格試験",
            studyTagColor: .indigo,
            studiedAt: threeDaysAgo,
            nextReviewAt: calendar.date(byAdding: .minute, value: -20, to: now)
        )
        let acquire = StudyItem(
            title: "acquire",
            word: "acquire",
            meaning: "獲得する・身につける",
            sourceType: .word,
            checkpoints: "この単語を使って短い文をひとつ作れる？",
            studyTagName: "英語",
            studyTagColor: .mint,
            studiedAt: weekAgo,
            nextReviewAt: calendar.date(byAdding: .minute, value: -5, to: now)
        )
        let formula = StudyItem(
            title: "今日覚えた公式",
            memo: "どんな場面で使うかを一緒に思い出す。",
            sourceType: .quick,
            studyTagName: "学校",
            studyTagColor: .indigo,
            studiedAt: now,
            nextReviewAt: ReviewScheduler.firstReviewDate(after: now)
        )

        [keyPoint, referenceBook, acquire, formula].forEach(context.insert)
        context.insert(StudyMaterial(name: "資格試験の参考書"))

        let examDate = calendar.date(byAdding: .day, value: 45, to: now) ?? now
        let plan = StudyPlan(
            title: "資格試験の勉強",
            kind: .qualification,
            examDate: examDate,
            scheduleUnit: .week,
            dailyMinutes: 30,
            daysPerWeek: 5
        )
        context.insert(plan)

        let thisWeek = StudyPlanScheduler.startOfWeek(for: now)
        let nextWeek = calendar.date(byAdding: .day, value: 7, to: thisWeek) ?? thisWeek
        let task1 = StudyPlanTask(
            planID: plan.id,
            title: "参考書1〜44ページを読み、要点を確認する",
            scheduledDate: thisWeek,
            plannedMinutes: 60,
            phase: .learn,
            sortOrder: 0,
            progressUnit: .page,
            targetAmount: 44
        )
        let task2 = StudyPlanTask(
            planID: plan.id,
            title: "過去問を解き、答え合わせをする",
            scheduledDate: thisWeek,
            plannedMinutes: 60,
            phase: .review,
            sortOrder: 1,
            progressUnit: .question
        )
        let task3 = StudyPlanTask(
            planID: plan.id,
            title: "間違えた問題を解き直す",
            scheduledDate: thisWeek,
            plannedMinutes: 30,
            phase: .review,
            sortOrder: 2,
            progressUnit: .question
        )
        let task4 = StudyPlanTask(
            planID: plan.id,
            title: "参考書45〜88ページを読み、要点を確認する",
            scheduledDate: nextWeek,
            plannedMinutes: 60,
            phase: .learn,
            sortOrder: 3,
            progressUnit: .page,
            targetAmount: 44
        )
        [task1, task2, task3, task4].forEach(context.insert)

        let firstProgress = StudyProgressLog(planTaskID: task1.id, amount: 10)
        context.insert(firstProgress)

        let linkedMemory = StudyItem(
            title: "参考書で覚えたい言葉",
            memo: "10ページ進めたところで見つけた大切な言葉。",
            sourceType: .quick,
            studyTagName: plan.title,
            studyTagColor: .suggested(for: plan.title),
            studyPlanTaskID: task1.id,
            progressLogID: firstProgress.id,
            nextReviewAt: ReviewScheduler.firstReviewDate(after: now)
        )
        context.insert(linkedMemory)

        let sessionSpecs: [(Int, Int)] = [
            (0, 25), (0, 20), (-1, 35), (-2, 15), (-4, 45), (-6, 25)
        ]
        for (offset, minutes) in sessionSpecs {
            let end = calendar.date(byAdding: .day, value: offset, to: now) ?? now
            let start = calendar.date(byAdding: .minute, value: -minutes, to: end) ?? end
            context.insert(
                StudySession(
                    startedAt: start,
                    endedAt: end,
                    durationSeconds: minutes * 60,
                    studyItemID: offset == 0 ? formula.id : nil
                )
            )
        }

        for offset in 2...8 {
            let reviewedAt = calendar.date(byAdding: .day, value: -offset, to: now) ?? now
            context.insert(
                ReviewHistory(
                    studyItemID: keyPoint.id,
                    reviewedAt: reviewedAt,
                    result: offset.isMultiple(of: 3) ? .unsure : .remembered,
                    previousStage: 0,
                    newStage: 1,
                    nextReviewAt: now
                )
            )
        }

        try? context.save()
    }
}
#endif
