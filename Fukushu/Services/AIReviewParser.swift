import Foundation

struct ParsedReview: Equatable {
    var title: String?
    var memo: String?
    var checkpoints: String?
}

enum AIReviewParser {
    static let prompt = """
    あなたは私の学習をサポートするアシスタントです。

    これから説明する内容を、復習アプリに登録しやすい形に整理してください。

    以下の形式で出力してください。

    [復習]
    タイトル:
    メモ:
    確認ポイント:
    [/復習]

    タイトルは短くしてください。
    メモは、後から見たときに内容を思い出せる程度に簡潔にしてください。
    確認ポイントには、理解できているか確認できる質問を1〜3個作成してください。
    """

    static func memoryPrompt(context: String) -> String {
        """
        あなたは、勉強した内容から「あとで思い出せると役立つこと」だけを選ぶアシスタントです。

        今回の学習予定：\(context)

        このあと私が、勉強した内容・間違えた問題・文章・写真のいずれかを送ります。
        重要なものだけを3〜5件に絞ってください。細かく分けすぎないでください。
        用語ならタイトルに用語、メモに意味を入れます。考え方や間違いなら、タイトルに短い名前、メモに思い出すための要点を入れます。
        確認ポイントは、答えを思い出すための短い質問を1つだけにしてください。

        それぞれを必ず次の形式で出力してください。前後の説明やMarkdownの表は不要です。

        [覚えること]
        タイトル:
        メモ:
        確認ポイント:
        [/覚えること]

        [覚えること]
        タイトル:
        メモ:
        確認ポイント:
        [/覚えること]

        内容が少ない場合は、無理に3件作らず1〜2件でも構いません。
        """
    }

    static func parse(_ text: String) -> ParsedReview? {
        parseMany(text).first
    }

    static func parseMany(_ text: String) -> [ParsedReview] {
        let memoryBlocks = blocks(in: text, opening: "[覚えること]", closing: "[/覚えること]")
        let reviewBlocks = blocks(in: text, opening: "[復習]", closing: "[/復習]")
        return (memoryBlocks + reviewBlocks).compactMap(parseBody)
    }

    private static func parseBody(_ body: String) -> ParsedReview? {
        var fields: [String: [String]] = [:]
        var currentKey: String?

        for rawLine in body.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if let match = fieldMatch(in: line) {
                currentKey = match.key
                fields[match.key, default: []].append(match.value)
            } else if let currentKey, !line.isEmpty {
                fields[currentKey, default: []].append(line)
            }
        }

        let parsed = ParsedReview(
            title: joined(fields["title"]),
            memo: joined(fields["memo"]),
            checkpoints: joined(fields["checkpoints"])
        )
        guard parsed.title != nil || parsed.memo != nil || parsed.checkpoints != nil else {
            return nil
        }
        return parsed
    }

    private static func blocks(in text: String, opening: String, closing: String) -> [String] {
        var result: [String] = []
        var searchStart = text.startIndex

        while let openRange = text.range(
            of: opening,
            options: .caseInsensitive,
            range: searchStart..<text.endIndex
        ), let closeRange = text.range(
            of: closing,
            options: .caseInsensitive,
            range: openRange.upperBound..<text.endIndex
        ) {
            result.append(String(text[openRange.upperBound..<closeRange.lowerBound]))
            searchStart = closeRange.upperBound
        }
        return result
    }

    private static func fieldMatch(in line: String) -> (key: String, value: String)? {
        let aliases: [(String, String)] = [
            ("タイトル", "title"),
            ("title", "title"),
            ("メモ", "memo"),
            ("memo", "memo"),
            ("確認ポイント", "checkpoints"),
            ("checkpoints", "checkpoints")
        ]

        for (label, key) in aliases {
            for separator in [":", "："] {
                let prefix = label + separator
                if line.lowercased().hasPrefix(prefix.lowercased()) {
                    let value = String(line.dropFirst(prefix.count))
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    return (key, value)
                }
            }
        }
        return nil
    }

    private static func joined(_ lines: [String]?) -> String? {
        guard let value = lines?
            .filter({ !$0.isEmpty })
            .joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty else {
            return nil
        }
        return value
    }
}
