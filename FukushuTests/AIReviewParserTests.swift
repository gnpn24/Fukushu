import XCTest
@testable import Fukushu

final class AIReviewParserTests: XCTestCase {
    func testParsesJapaneseReviewFormat() {
        let input = """
        前置き
        [復習]
        タイトル: ICMPとPingの違い
        メモ: ICMPはネットワーク層のプロトコル。
        PingはICMP Echoを利用するコマンド。
        確認ポイント:
        ICMPは何層で動く？
        Pingは何を送信する？
        [/復習]
        """

        let parsed = AIReviewParser.parse(input)

        XCTAssertEqual(parsed?.title, "ICMPとPingの違い")
        XCTAssertEqual(parsed?.memo, "ICMPはネットワーク層のプロトコル。\nPingはICMP Echoを利用するコマンド。")
        XCTAssertEqual(parsed?.checkpoints, "ICMPは何層で動く？\nPingは何を送信する？")
    }

    func testKeepsUnstructuredTextAsFallback() {
        XCTAssertNil(AIReviewParser.parse("普通の文章だけです"))
    }

    func testAcceptsFullWidthSeparators() {
        let input = """
        [復習]
        タイトル：acquire
        メモ：獲得する
        確認ポイント：意味を言える？
        [/復習]
        """

        XCTAssertEqual(
            AIReviewParser.parse(input),
            ParsedReview(title: "acquire", memo: "獲得する", checkpoints: "意味を言える？")
        )
    }

    func testParsesMultipleMemoryBlocks() {
        let input = """
        [覚えること]
        タイトル: 用語A
        メモ: 意味A
        確認ポイント: 意味を言える？
        [/覚えること]

        [覚えること]
        タイトル: 間違えた考え方
        メモ: 条件を先に確認する
        確認ポイント: 最初に何を見る？
        [/覚えること]
        """

        let parsed = AIReviewParser.parseMany(input)
        XCTAssertEqual(parsed.count, 2)
        XCTAssertEqual(parsed.map(\.title), ["用語A", "間違えた考え方"])
        XCTAssertEqual(parsed[1].memo, "条件を先に確認する")
    }

    func testMemoryPromptKeepsTheListSmallAndIncludesContext() {
        let prompt = AIReviewParser.memoryPrompt(context: "参考書1〜44ページ")
        XCTAssertTrue(prompt.contains("参考書1〜44ページ"))
        XCTAssertTrue(prompt.contains("3〜5件"))
        XCTAssertTrue(prompt.contains("細かく分けすぎない"))
        XCTAssertTrue(prompt.contains("[覚えること]"))
    }
}
