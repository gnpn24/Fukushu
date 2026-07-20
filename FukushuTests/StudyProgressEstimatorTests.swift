import XCTest
@testable import Fukushu

final class StudyProgressEstimatorTests: XCTestCase {
    func testInfersPageCountFromRange() throws {
        let goal = try XCTUnwrap(
            StudyProgressEstimator.infer(from: "参考書1〜44ページを読み、要点を確認する")
        )
        XCTAssertEqual(goal.unit, .page)
        XCTAssertEqual(goal.targetAmount, 44)
    }

    func testRangeStartingAfterPageOneUsesNumberOfPages() throws {
        let goal = try XCTUnwrap(
            StudyProgressEstimator.infer(from: "参考書45〜88ページを読む")
        )
        XCTAssertEqual(goal.unit, .page)
        XCTAssertEqual(goal.targetAmount, 44)
    }

    func testPastQuestionsCanTrackProgressWithoutInventingTotal() throws {
        let goal = try XCTUnwrap(
            StudyProgressEstimator.infer(from: "過去問を解き、答え合わせをする")
        )
        XCTAssertEqual(goal.unit, .question)
        XCTAssertNil(goal.targetAmount)
    }
}
