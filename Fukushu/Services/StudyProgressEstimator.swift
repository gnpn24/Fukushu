import Foundation

struct StudyProgressGoal: Equatable {
    let unit: StudyProgressUnit
    let targetAmount: Int?
}

enum StudyProgressEstimator {
    static func infer(from title: String) -> StudyProgressGoal? {
        let normalized = title
            .replacingOccurrences(of: "Ｐ", with: "P")
            .replacingOccurrences(of: "～", with: "〜")

        if let range = firstRange(in: normalized),
           range.end >= range.start,
           containsPageCue(normalized, around: range.range) {
            return StudyProgressGoal(unit: .page, targetAmount: range.end - range.start + 1)
        }

        if let amount = firstNumber(before: ["ページ", "page"], in: normalized) {
            return StudyProgressGoal(unit: .page, targetAmount: amount)
        }
        if let amount = firstNumber(before: ["問"], in: normalized) {
            return StudyProgressGoal(unit: .question, targetAmount: amount)
        }
        if let amount = firstNumber(before: ["年分"], in: normalized) {
            return StudyProgressGoal(unit: .round, targetAmount: amount)
        }
        if let amount = firstNumber(before: ["回分", "回"], in: normalized) {
            return StudyProgressGoal(unit: .round, targetAmount: amount)
        }
        if let amount = firstNumber(before: ["個", "項目"], in: normalized) {
            return StudyProgressGoal(unit: .item, targetAmount: amount)
        }

        if normalized.localizedCaseInsensitiveContains("ページ") ||
            normalized.range(of: #"P\.?\s*\d+"#, options: .regularExpression) != nil {
            return StudyProgressGoal(unit: .page, targetAmount: nil)
        }
        if normalized.contains("過去問") || normalized.contains("問題") || normalized.contains("問を") {
            return StudyProgressGoal(unit: .question, targetAmount: nil)
        }
        return nil
    }

    private static func firstRange(in text: String) -> (start: Int, end: Int, range: Range<String.Index>)? {
        guard let range = text.range(of: #"\d+\s*[〜~\-]\s*\d+"#, options: .regularExpression) else {
            return nil
        }
        let numbers = text[range]
            .components(separatedBy: CharacterSet.decimalDigits.inverted)
            .compactMap(Int.init)
        guard numbers.count >= 2 else { return nil }
        return (numbers[0], numbers[1], range)
    }

    private static func containsPageCue(_ text: String, around range: Range<String.Index>) -> Bool {
        let prefixStart = text.index(range.lowerBound, offsetBy: -min(3, text.distance(from: text.startIndex, to: range.lowerBound)))
        let suffixEnd = text.index(range.upperBound, offsetBy: min(5, text.distance(from: range.upperBound, to: text.endIndex)))
        let context = String(text[prefixStart..<suffixEnd])
        return context.localizedCaseInsensitiveContains("ページ") ||
            context.range(of: #"P\.?\s*\d"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    private static func firstNumber(before suffixes: [String], in text: String) -> Int? {
        for suffix in suffixes {
            let escaped = NSRegularExpression.escapedPattern(for: suffix)
            let pattern = #"(\d+)\s*"# + escaped
            guard let range = text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) else {
                continue
            }
            let value = text[range]
                .components(separatedBy: CharacterSet.decimalDigits.inverted)
                .first { !$0.isEmpty }
            if let value, let number = Int(value), number > 0 { return number }
        }
        return nil
    }
}
