import Foundation

struct ParsedAIStudyPlanTask: Equatable {
    var scheduledDate: Date?
    var title: String
    var plannedMinutes: Int?
    var phase: StudyPlanTaskPhase
    var progressUnit: StudyProgressUnit? = nil
    var targetAmount: Int? = nil
}

struct ParsedAIStudyPlan: Equatable {
    var kind: StudyPlanKind
    var title: String
    var examDate: Date
    var scheduleUnit: StudyPlanScheduleUnit
    var daysPerWeek: Int
    var dailyMinutes: Int
    var strategy: String?
    var tasks: [ParsedAIStudyPlanTask]

    init(
        kind: StudyPlanKind,
        title: String,
        examDate: Date,
        scheduleUnit: StudyPlanScheduleUnit = .day,
        daysPerWeek: Int,
        dailyMinutes: Int,
        strategy: String?,
        tasks: [ParsedAIStudyPlanTask]
    ) {
        self.kind = kind
        self.title = title
        self.examDate = examDate
        self.scheduleUnit = scheduleUnit
        self.daysPerWeek = daysPerWeek
        self.dailyMinutes = dailyMinutes
        self.strategy = strategy
        self.tasks = tasks
    }
}

enum AIStudyPlanParser {
    static var prompt: String {
        prompt(referenceDate: .now)
    }

    static func prompt(referenceDate: Date, calendar: Calendar = .current) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        let today = formatter.string(from: referenceDate)

        return """
        あなたは「その人に合う、無理なく続けられる学習計画」を、できるだけ少ないやり取りで作るアシスタントです。
        今日の日付は\(today)です。

        【いちばん大切なこと】

        計画作りを面接のようにしないでください。細部が分からなくても、まず使える計画を作り、あとから本人が直せる形にします。

        最初に必要なのは、原則として次の3点だけです。
        1. 目標：資格名・試験名と、試験日または目標時期
        2. ペース：週にだいたい何回、1回だいたい何分か。「おまかせ」でもよい
        3. 好み：過去問中心、参考書中心、授業に合わせる、暗記中心、または「おまかせ」

        ・すでに書かれている情報は聞き直さない
        ・質問は最初の1回だけ、最大3項目をまとめて、短く答えられる形で行う
        ・回答が曖昧、不足、「分からない」であっても再質問せず、安全な仮定を短く示して、すぐ計画を作る
        ・3点がすでに分かる場合は質問せず、そのまま計画を作る
        ・曜日、苦手分野、現在の理解度、教材の正確な範囲などは、本人が自分から伝えた場合だけ反映する

        【教材は写真でもよい】

        参考書や問題集がある場合は、名前や章を入力する代わりに、表紙・目次・章構成・問題一覧などの写真を添付してもらって構いません。
        写真から読み取れる範囲を計画に使ってください。読めないページ、存在が確認できない章、過去問年度は作らず、「参考書の該当範囲」「過去問1回分」のように大まかに書いてください。写真がなくても計画は作れます。

        【日付単位・週間単位の決め方】

        本人に毎回選ばせず、次を目安にあなたが決めてください。理由は1文だけ伝えます。確認のための往復は不要です。
        ・日付単位：勉強する曜日が安定している、短期の試験、今日やることを明確にしたい
        ・週間単位：予定が週によって変わる、生活リズムが不明、長期計画、余白を持たせたい
        希望が明記されている場合は、その希望を優先してください。

        【計画のルール】

        ・本人が希望した方法を優先し、情報がなければ無理のない標準案を使う
        ・各予定を、何をどこまで行うか分かる短い内容にする
        ・復習や理解確認を適度に入れる
        ・すべてを埋めず、予定がずれたときに使える余白を残す
        ・試験当日には学習予定を入れない
        ・存在が確認できない教材名、ページ、過去問年度を勝手に作らない
        ・時間は予定1件にかかる目安とする
        ・日付単位では、同じ日の合計時間が指定した1日の学習時間を超えないようにする
        ・週間単位では、同じ週の合計時間が「週の学習日数×1日の目安」を超えないようにする

        過去問中心の場合は、早い段階から過去問に触れ、答え合わせ、間違いの理由確認、参考書で不足を補う流れにします。日付単位なら可能な範囲で1日後・3日後・7日後、週間単位なら同じ週と翌週以降に解き直します。過去問が複数年分ある場合は、可能なら1回分を試験前の模擬試験用に残してください。

        【最終出力のルール】

        最初の回答を受け取ったら、予定単位を選んだ短い理由と、補った前提を合わせて3行以内で示し、続けて必ず次の形式を出力してください。追加の確認や了承待ちはしません。Markdownの表は使いません。
        ・「計画単位」には「日付」または「週間」のどちらかを入れる
        ・日付単位の場合、予定欄の日付は実際に取り組む日をYYYY-MM-DDで入れる
        ・週間単位の場合、予定欄の日付はその週の月曜日をYYYY-MM-DDで入れる。その日だけに行う意味ではなく、月曜日〜日曜日の間に行う予定を表す
        ・週間単位の内容に、本人が希望していない特定の曜日を勝手に指定しない
        ・時間は数字だけにする
        ・「種類」には「資格試験」「学校の試験」「その他」のいずれかを入れる
        ・各予定の4列目には「すすめる」または「見直す」を入れる
        ・途中まででも達成感が見えるよう、各予定の5列目に進み方、6列目に全部の量を入れる
        ・進み方は「ページ」「問」「回」「個」「なし」のいずれかにする
        ・「1〜44ページ」なら「ページ | 44」、「30問」なら「問 | 30」とする
        ・過去問の問題数など、本人の情報や写真から分からない量は作らず、進み方だけ分かる場合は「問 | -」、量でも測らない予定は「なし | -」とする

        [学習計画]
        種類: 資格試験
        タイトル: 試験名
        試験日: YYYY-MM-DD
        計画単位: 日付
        週の学習日数: 4
        1日の目安: 30
        方針: 本人と相談して決めた学習方針と予定の組み方を短く記載
        予定:
        YYYY-MM-DD | 具体的な学習内容 | 30 | すすめる | ページ | 20
        YYYY-MM-DD | 復習または理解確認の内容 | 20 | 見直す | 問 | -
        [/学習計画]
        """
    }

    static func parse(_ text: String, calendar: Calendar = .current) -> ParsedAIStudyPlan? {
        guard let opening = text.range(of: "[学習計画]", options: .caseInsensitive),
              let closing = text.range(
                of: "[/学習計画]",
                options: .caseInsensitive,
                range: opening.upperBound..<text.endIndex
              ) else {
            return nil
        }

        let body = String(text[opening.upperBound..<closing.lowerBound])
        var fields: [String: String] = [:]
        var tasks: [ParsedAIStudyPlanTask] = []
        var readingTasks = false

        for rawLine in body.components(separatedBy: .newlines) {
            let line = cleanedLine(rawLine)
            guard !line.isEmpty else { continue }

            if isScheduleHeader(line) {
                readingTasks = true
                continue
            }

            if readingTasks {
                if let task = parseTask(line, calendar: calendar) {
                    tasks.append(task)
                }
                continue
            }

            if let match = fieldMatch(in: line) {
                fields[match.key] = match.value
            }
        }

        guard let title = fields["title"]?.trimmedNonEmpty,
              let examText = fields["examDate"],
              let examDate = parseDate(examText, calendar: calendar),
              !tasks.isEmpty else {
            return nil
        }

        return ParsedAIStudyPlan(
            kind: parseKind(fields["kind"]),
            title: title,
            examDate: calendar.startOfDay(for: examDate),
            scheduleUnit: parseScheduleUnit(fields["scheduleUnit"]),
            daysPerWeek: min(max(1, number(in: fields["daysPerWeek"]) ?? 4), 7),
            dailyMinutes: min(max(1, number(in: fields["dailyMinutes"]) ?? 30), 600),
            strategy: fields["strategy"]?.trimmedNonEmpty,
            tasks: tasks
        )
    }

    static func makeDrafts(
        from plan: ParsedAIStudyPlan,
        startDate: Date = .now,
        calendar: Calendar = .current
    ) -> [StudyPlanTaskDraft] {
        let start = calendar.startOfDay(for: startDate)
        let examDay = calendar.startOfDay(for: plan.examDate)
        guard start < examDay, !plan.tasks.isEmpty else { return [] }

        let startAnchor = StudyPlanScheduler.scheduleAnchor(
            for: start,
            scheduleUnit: plan.scheduleUnit,
            calendar: calendar
        )

        let availableDates = StudyPlanScheduler.scheduleDates(
            from: start,
            until: examDay,
            daysPerWeek: plan.daysPerWeek,
            scheduleUnit: plan.scheduleUnit,
            calendar: calendar
        )
        let fallbackAssignments = StudyPlanScheduler.makeAssignments(
            taskCount: plan.tasks.count,
            availableDates: availableDates,
            dailyMinutes: plan.dailyMinutes,
            scheduleUnit: plan.scheduleUnit,
            daysPerWeek: plan.daysPerWeek,
            calendar: calendar
        )
        guard fallbackAssignments.count == plan.tasks.count else { return [] }

        return plan.tasks.enumerated().map { index, task in
            let proposedDate = task.scheduledDate.map {
                StudyPlanScheduler.scheduleAnchor(
                    for: $0,
                    scheduleUnit: plan.scheduleUnit,
                    calendar: calendar
                )
            }
            let validDate = proposedDate.flatMap { date in
                (date >= startAnchor && date < examDay) ? date : nil
            }
            return StudyPlanTaskDraft(
                title: task.title,
                scheduledDate: validDate ?? fallbackAssignments[index].scheduledDate,
                plannedMinutes: task.plannedMinutes ?? fallbackAssignments[index].plannedMinutes,
                phase: task.phase,
                sortOrder: index,
                progressUnit: task.progressUnit,
                targetAmount: task.targetAmount
            )
        }
    }

    private static func fieldMatch(in line: String) -> (key: String, value: String)? {
        let aliases: [(String, String)] = [
            ("計画単位", "scheduleUnit"),
            ("予定単位", "scheduleUnit"),
            ("週の学習日数", "daysPerWeek"),
            ("1日の学習時間", "dailyMinutes"),
            ("1日の目安", "dailyMinutes"),
            ("試験日", "examDate"),
            ("目標日", "examDate"),
            ("タイトル", "title"),
            ("試験名", "title"),
            ("種類", "kind"),
            ("方針", "strategy"),
            ("daysPerWeek", "daysPerWeek"),
            ("dailyMinutes", "dailyMinutes"),
            ("examDate", "examDate"),
            ("title", "title"),
            ("type", "kind"),
            ("strategy", "strategy"),
            ("scheduleUnit", "scheduleUnit")
        ]

        for (label, key) in aliases {
            for separator in [":", "："] {
                let prefix = label + separator
                if line.lowercased().hasPrefix(prefix.lowercased()) {
                    let value = String(line.dropFirst(prefix.count))
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                        .trimmingCharacters(in: CharacterSet(charactersIn: "*`"))
                    return (key, value)
                }
            }
        }
        return nil
    }

    private static func parseTask(_ line: String, calendar: Calendar) -> ParsedAIStudyPlanTask? {
        let trimmedTableLine = line.trimmingCharacters(in: CharacterSet(charactersIn: "|｜ "))
        let separator: Character = trimmedTableLine.contains("｜") ? "｜" : "|"
        let parts = trimmedTableLine
            .split(separator: separator, omittingEmptySubsequences: false)
            .map {
                String($0)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                    .trimmingCharacters(in: CharacterSet(charactersIn: "*`"))
            }

        guard parts.count >= 2,
              let date = parseDate(parts[0], calendar: calendar),
              let title = parts[1].trimmedNonEmpty else {
            return nil
        }

        // Ignore Markdown table headings and separator rows.
        if title == "内容" || title == "予定" || parts[0].contains("---") { return nil }

        let minutes = parts.count > 2 ? number(in: parts[2]) : nil
        let explicitPhase = parts.count > 3 ? parts[3] : ""
        let phaseText = explicitPhase + " " + title
        let phase: StudyPlanTaskPhase = ["見直", "復習", "解き直", "間違", "答え合わせ"]
            .contains { phaseText.localizedCaseInsensitiveContains($0) } ? .review : .learn
        let inferredProgress = StudyProgressEstimator.infer(from: title)
        let explicitUnitText = parts.count > 4 ? parts[4] : nil
        let explicitlyNoProgress = explicitUnitText?.localizedCaseInsensitiveContains("なし") == true
        let explicitUnit = StudyProgressUnit.parse(explicitUnitText)
        let explicitTarget = parts.count > 5 ? number(in: parts[5]) : nil
        let progressUnit = explicitlyNoProgress ? nil : (explicitUnit ?? inferredProgress?.unit)
        let targetAmount = explicitlyNoProgress
            ? nil
            : (explicitTarget.map { max(1, $0) } ?? inferredProgress?.targetAmount)

        return ParsedAIStudyPlanTask(
            scheduledDate: calendar.startOfDay(for: date),
            title: title,
            plannedMinutes: minutes.map { min(max(1, $0), 600) },
            phase: phase,
            progressUnit: progressUnit,
            targetAmount: targetAmount
        )
    }

    private static func parseKind(_ text: String?) -> StudyPlanKind {
        guard let text else { return .qualification }
        if text.localizedCaseInsensitiveContains("資格") { return .qualification }
        if text.localizedCaseInsensitiveContains("学校") ||
            text.localizedCaseInsensitiveContains("定期") ||
            text.localizedCaseInsensitiveContains("学生") {
            return .schoolExam
        }
        return .other
    }

    private static func parseScheduleUnit(_ text: String?) -> StudyPlanScheduleUnit {
        guard let text else { return .day }
        if text.localizedCaseInsensitiveContains("週") ||
            text.localizedCaseInsensitiveContains("week") {
            return .week
        }
        return .day
    }

    private static func parseDate(_ text: String, calendar: Calendar) -> Date? {
        let cleaned = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "*`"))
            .replacingOccurrences(of: "/", with: "-")
        let dateText = cleaned.range(
            of: #"\d{4}-\d{1,2}-\d{1,2}"#,
            options: .regularExpression
        ).map { String(cleaned[$0]) } ?? cleaned
        let pieces = dateText.split(separator: "-").compactMap { Int($0) }
        guard pieces.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: pieces[0], month: pieces[1], day: pieces[2]))
    }

    private static func number(in text: String?) -> Int? {
        guard let text else { return nil }
        let digits = text.unicodeScalars.prefix { CharacterSet.decimalDigits.contains($0) }
        if !digits.isEmpty { return Int(String(String.UnicodeScalarView(digits))) }

        let firstNumber = text
            .components(separatedBy: CharacterSet.decimalDigits.inverted)
            .first { !$0.isEmpty }
        return firstNumber.flatMap(Int.init)
    }

    private static func isScheduleHeader(_ line: String) -> Bool {
        ["予定:", "予定：", "スケジュール:", "スケジュール：", "tasks:"]
            .contains { line.lowercased() == $0.lowercased() }
    }

    private static func cleanedLine(_ rawLine: String) -> String {
        var line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
        for prefix in ["- ", "* ", "・", "• "] where line.hasPrefix(prefix) {
            line = String(line.dropFirst(prefix.count)).trimmingCharacters(in: .whitespaces)
            break
        }
        return line
    }
}

private extension String {
    var trimmedNonEmpty: String? {
        let value = trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "*`"))
        return value.isEmpty ? nil : value
    }
}
