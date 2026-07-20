import Foundation
import SwiftData

enum SourceType: String, Codable, CaseIterable, Identifiable {
    case quick
    case text
    case word
    case book
    case web
    case photo
    case timeOnly

    var id: String { rawValue }

    static var registrationCases: [SourceType] {
        allCases.filter { $0 != .text }
    }

    var title: String {
        switch self {
        case .quick: "かんたん"
        case .text: "かんたん"
        case .word: "単語"
        case .book: "教材・本"
        case .web: "Web"
        case .photo: "写真"
        case .timeOnly: "時間だけ"
        }
    }

    var icon: String {
        switch self {
        case .quick: "sparkles"
        case .text: "text.alignleft"
        case .word: "character.book.closed"
        case .book: "book.closed"
        case .web: "link"
        case .photo: "photo"
        case .timeOnly: "clock"
        }
    }
}

enum StudyProgressUnit: String, Codable, CaseIterable, Identifiable {
    case page
    case question
    case item
    case round

    var id: String { rawValue }

    var title: String {
        switch self {
        case .page: "ページ"
        case .question: "問"
        case .item: "個"
        case .round: "回"
        }
    }

    var shortTitle: String { title }

    var quickAmounts: [Int] {
        switch self {
        case .page, .question, .item: [1, 5, 10]
        case .round: [1, 2, 3]
        }
    }

    static func parse(_ text: String?) -> StudyProgressUnit? {
        guard let text else { return nil }
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if value.contains("ページ") || value == "p" || value.contains("page") { return .page }
        if value.contains("問") || value.contains("question") { return .question }
        if value.contains("回") || value.contains("年分") || value.contains("round") { return .round }
        if value.contains("個") || value.contains("項目") || value.contains("item") { return .item }
        return nil
    }
}

enum ReviewResult: String, Codable, CaseIterable, Identifiable {
    case remembered
    case unsure
    case forgotten

    var id: String { rawValue }

    var title: String {
        switch self {
        case .remembered: "覚えてる"
        case .unsure: "ちょっと怪しい"
        case .forgotten: "忘れた"
        }
    }

    var icon: String {
        switch self {
        case .remembered: "checkmark.circle.fill"
        case .unsure: "questionmark.circle.fill"
        case .forgotten: "arrow.counterclockwise.circle.fill"
        }
    }
}

enum StudyPlanKind: String, Codable, CaseIterable, Identifiable {
    case qualification
    case schoolExam
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .qualification: "資格試験"
        case .schoolExam: "学校の試験"
        case .other: "その他"
        }
    }

    var shortTitle: String {
        switch self {
        case .qualification: "資格"
        case .schoolExam: "学校"
        case .other: "目標"
        }
    }

    var icon: String {
        switch self {
        case .qualification: "medal.fill"
        case .schoolExam: "graduationcap.fill"
        case .other: "flag.fill"
        }
    }
}

enum StudyPlanScheduleUnit: String, Codable, CaseIterable, Identifiable {
    case day
    case week

    var id: String { rawValue }

    var title: String {
        switch self {
        case .day: "日付単位"
        case .week: "週間単位"
        }
    }

    var shortTitle: String {
        switch self {
        case .day: "日ごと"
        case .week: "週ごと"
        }
    }

    var icon: String {
        switch self {
        case .day: "calendar"
        case .week: "calendar.badge.clock"
        }
    }
}

enum StudyPlanTaskPhase: String, Codable, CaseIterable {
    case learn
    case review

    var title: String {
        switch self {
        case .learn: "すすめる"
        case .review: "見直す"
        }
    }

    var icon: String {
        switch self {
        case .learn: "pencil.line"
        case .review: "arrow.clockwise"
        }
    }
}

enum StudyTagColor: String, Codable, CaseIterable, Identifiable {
    case indigo
    case mint
    case orange
    case rose
    case sky
    case violet

    var id: String { rawValue }

    var title: String {
        switch self {
        case .indigo: "藍"
        case .mint: "緑"
        case .orange: "橙"
        case .rose: "桃"
        case .sky: "青"
        case .violet: "紫"
        }
    }

    static func suggested(for name: String) -> StudyTagColor {
        let value = name.unicodeScalars.reduce(0) { partial, scalar in
            (partial &* 31 &+ Int(scalar.value)) % 10_000
        }
        let colors = allCases
        return colors[value % colors.count]
    }
}

@Model
final class StudyItem {
    @Attribute(.unique) var id: UUID
    var title: String
    var memo: String?
    var word: String?
    var meaning: String?
    var sourceTypeRaw: String
    var originalText: String?
    var sourceURL: String?
    @Attribute(.externalStorage) var imageData: Data?
    var bookTitle: String?
    var pageFrom: Int?
    var pageTo: Int?
    var checkpoints: String?
    var studyTagName: String?
    var studyTagColorRaw: String?
    var studyPlanTaskID: UUID?
    var progressLogID: UUID?
    var studiedAt: Date
    var createdAt: Date
    var nextReviewAt: Date?
    var reviewStage: Int
    var isArchived: Bool

    init(
        id: UUID = UUID(),
        title: String,
        memo: String? = nil,
        word: String? = nil,
        meaning: String? = nil,
        sourceType: SourceType = .quick,
        originalText: String? = nil,
        sourceURL: String? = nil,
        imageData: Data? = nil,
        bookTitle: String? = nil,
        pageFrom: Int? = nil,
        pageTo: Int? = nil,
        checkpoints: String? = nil,
        studyTagName: String? = nil,
        studyTagColor: StudyTagColor = .indigo,
        studyPlanTaskID: UUID? = nil,
        progressLogID: UUID? = nil,
        studiedAt: Date = .now,
        createdAt: Date = .now,
        nextReviewAt: Date? = nil,
        reviewStage: Int = 0,
        isArchived: Bool = false
    ) {
        self.id = id
        self.title = title
        self.memo = memo.nilIfBlank
        self.word = word.nilIfBlank
        self.meaning = meaning.nilIfBlank
        self.sourceTypeRaw = sourceType.rawValue
        self.originalText = originalText.nilIfBlank
        self.sourceURL = sourceURL.nilIfBlank
        self.imageData = imageData
        self.bookTitle = bookTitle.nilIfBlank
        self.pageFrom = pageFrom
        self.pageTo = pageTo
        self.checkpoints = checkpoints.nilIfBlank
        self.studyTagName = studyTagName.nilIfBlank
        self.studyTagColorRaw = studyTagName.nilIfBlank == nil ? nil : studyTagColor.rawValue
        self.studyPlanTaskID = studyPlanTaskID
        self.progressLogID = progressLogID
        self.studiedAt = studiedAt
        self.createdAt = createdAt
        self.nextReviewAt = nextReviewAt
        self.reviewStage = reviewStage
        self.isArchived = isArchived
    }

    var sourceType: SourceType {
        get { SourceType(rawValue: sourceTypeRaw) ?? .quick }
        set { sourceTypeRaw = newValue.rawValue }
    }

    var studyTagColor: StudyTagColor {
        get { studyTagColorRaw.flatMap(StudyTagColor.init(rawValue:)) ?? .indigo }
        set { studyTagColorRaw = newValue.rawValue }
    }

    var displayTitle: String {
        if !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return title }
        if let word { return word }
        if let bookTitle { return bookTitle }
        return "勉強の記録"
    }

    var previewText: String? {
        if let meaning { return meaning }
        if let memo { return memo }
        if let pageDescription { return pageDescription }
        if let originalText { return originalText }
        if let sourceURL { return sourceURL }
        return nil
    }

    var pageDescription: String? {
        guard pageFrom != nil || pageTo != nil else { return nil }
        switch (pageFrom, pageTo) {
        case let (from?, to?): return "P.\(from)〜\(to)"
        case let (from?, nil): return "P.\(from)"
        case let (nil, to?): return "〜P.\(to)"
        default: return nil
        }
    }
}

@Model
final class ReviewHistory {
    @Attribute(.unique) var id: UUID
    var studyItemID: UUID
    var reviewedAt: Date
    var resultRaw: String
    var previousStage: Int
    var newStage: Int
    var nextReviewAt: Date?

    init(
        id: UUID = UUID(),
        studyItemID: UUID,
        reviewedAt: Date = .now,
        result: ReviewResult,
        previousStage: Int,
        newStage: Int,
        nextReviewAt: Date?
    ) {
        self.id = id
        self.studyItemID = studyItemID
        self.reviewedAt = reviewedAt
        self.resultRaw = result.rawValue
        self.previousStage = previousStage
        self.newStage = newStage
        self.nextReviewAt = nextReviewAt
    }

    var result: ReviewResult {
        ReviewResult(rawValue: resultRaw) ?? .unsure
    }
}

@Model
final class StudySession {
    @Attribute(.unique) var id: UUID
    var startedAt: Date
    var endedAt: Date?
    var durationSeconds: Int
    var studyItemID: UUID?

    init(
        id: UUID = UUID(),
        startedAt: Date,
        endedAt: Date? = nil,
        durationSeconds: Int,
        studyItemID: UUID? = nil
    ) {
        self.id = id
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.durationSeconds = max(0, durationSeconds)
        self.studyItemID = studyItemID
    }
}

@Model
final class StudyPlan {
    @Attribute(.unique) var id: UUID
    var title: String
    var kindRaw: String
    var scheduleUnitRaw: String?
    var examDate: Date
    var createdAt: Date
    var dailyMinutes: Int
    var daysPerWeek: Int
    var isArchived: Bool

    init(
        id: UUID = UUID(),
        title: String,
        kind: StudyPlanKind,
        examDate: Date,
        scheduleUnit: StudyPlanScheduleUnit = .day,
        createdAt: Date = .now,
        dailyMinutes: Int = 30,
        daysPerWeek: Int = 4,
        isArchived: Bool = false
    ) {
        self.id = id
        self.title = title
        self.kindRaw = kind.rawValue
        self.scheduleUnitRaw = scheduleUnit.rawValue
        self.examDate = examDate
        self.createdAt = createdAt
        self.dailyMinutes = max(1, dailyMinutes)
        self.daysPerWeek = min(max(1, daysPerWeek), 7)
        self.isArchived = isArchived
    }

    var kind: StudyPlanKind {
        get { StudyPlanKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }

    var scheduleUnit: StudyPlanScheduleUnit {
        get { scheduleUnitRaw.flatMap(StudyPlanScheduleUnit.init(rawValue:)) ?? .day }
        set { scheduleUnitRaw = newValue.rawValue }
    }
}

@Model
final class StudyPlanTask {
    @Attribute(.unique) var id: UUID
    var planID: UUID
    var title: String
    var scheduledDate: Date
    var plannedMinutes: Int
    var phaseRaw: String
    var sortOrder: Int
    var completedAt: Date?
    var createdAt: Date
    var progressUnitRaw: String?
    var targetAmount: Int?

    init(
        id: UUID = UUID(),
        planID: UUID,
        title: String,
        scheduledDate: Date,
        plannedMinutes: Int,
        phase: StudyPlanTaskPhase,
        sortOrder: Int,
        progressUnit: StudyProgressUnit? = nil,
        targetAmount: Int? = nil,
        completedAt: Date? = nil,
        createdAt: Date = .now
    ) {
        self.id = id
        self.planID = planID
        self.title = title
        self.scheduledDate = scheduledDate
        self.plannedMinutes = max(1, plannedMinutes)
        self.phaseRaw = phase.rawValue
        self.sortOrder = sortOrder
        self.progressUnitRaw = progressUnit?.rawValue
        self.targetAmount = targetAmount.map { max(1, $0) }
        self.completedAt = completedAt
        self.createdAt = createdAt
    }

    var phase: StudyPlanTaskPhase {
        get { StudyPlanTaskPhase(rawValue: phaseRaw) ?? .learn }
        set { phaseRaw = newValue.rawValue }
    }

    var isCompleted: Bool { completedAt != nil }

    var progressUnit: StudyProgressUnit? {
        get { progressUnitRaw.flatMap(StudyProgressUnit.init(rawValue:)) }
        set { progressUnitRaw = newValue?.rawValue }
    }
}

@Model
final class StudyProgressLog {
    @Attribute(.unique) var id: UUID
    var planTaskID: UUID
    var amount: Int
    var note: String?
    var createdAt: Date

    init(
        id: UUID = UUID(),
        planTaskID: UUID,
        amount: Int,
        note: String? = nil,
        createdAt: Date = .now
    ) {
        self.id = id
        self.planTaskID = planTaskID
        self.amount = max(1, amount)
        self.note = note.nilIfBlank
        self.createdAt = createdAt
    }
}

@Model
final class StudyMaterial {
    @Attribute(.unique) var id: UUID
    var name: String
    var createdAt: Date
    var lastUsedAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        createdAt: Date = .now,
        lastUsedAt: Date = .now
    ) {
        self.id = id
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.createdAt = createdAt
        self.lastUsedAt = lastUsedAt
    }
}

private extension Optional where Wrapped == String {
    var nilIfBlank: String? {
        guard let value = self?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else {
            return nil
        }
        return value
    }
}
