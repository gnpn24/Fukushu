import XCTest
@testable import Fukushu

final class StudyTagTests: XCTestCase {
    func testStudyItemStoresAColoredTag() {
        let item = StudyItem(
            title: "科目Bの過去問",
            studyTagName: "支援士",
            studyTagColor: .sky
        )

        XCTAssertEqual(item.studyTagName, "支援士")
        XCTAssertEqual(item.studyTagColor, .sky)
    }

    func testBlankTagIsTreatedAsNoTag() {
        let item = StudyItem(
            title: "英単語",
            studyTagName: "   ",
            studyTagColor: .mint
        )

        XCTAssertNil(item.studyTagName)
        XCTAssertNil(item.studyTagColorRaw)
    }

    func testSuggestedColorIsStableForTheSameName() {
        XCTAssertEqual(
            StudyTagColor.suggested(for: "情報処理安全確保支援士"),
            StudyTagColor.suggested(for: "情報処理安全確保支援士")
        )
    }
}
