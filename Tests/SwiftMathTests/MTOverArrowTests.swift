import XCTest
@testable import SwiftMath

final class MTOverArrowTests: XCTestCase {
    private func display(_ direction: MTOverArrowDirection, body: String) -> MTMathListDisplay? {
        let arrow = MTOverArrow(direction: direction)
        arrow.innerList = MTMathListBuilder.build(fromString: body)
        let list = MTMathList()
        list.add(arrow)
        return MTTypesetter.createLineForMathList(list, font: MTFontManager().defaultFont, style: .text)
    }

    func testArrowSpansItsBody() throws {
        for direction in [MTOverArrowDirection.left, .right, .leftRight] {
            let narrow = try XCTUnwrap(display(direction, body: "v"))
            let wide = try XCTUnwrap(display(direction, body: "v_1+v_2"))
            XCTAssertGreaterThan(wide.width, narrow.width)
            let plain = try XCTUnwrap(MTTypesetter.createLineForMathList(
                MTMathListBuilder.build(fromString: "v"), font: MTFontManager().defaultFont, style: .text))
            XCTAssertGreaterThan(narrow.ascent, plain.ascent, "room for the arrow above the body")
            let line = try XCTUnwrap(wide.subDisplays.first as? MTLineDisplay)
            XCTAssertEqual(line.arrowDirection, direction)
            XCTAssertEqual(line.inner?.width, wide.width)
        }
    }

    func testCopyAndFinalizedKeepTheDirection() throws {
        let arrow = MTOverArrow(direction: .leftRight)
        arrow.innerList = MTMathListBuilder.build(fromString: "x")
        let list = MTMathList()
        list.add(arrow)
        XCTAssertEqual((MTMathList(list)?.atoms[0] as? MTOverArrow)?.direction, .leftRight)
        XCTAssertEqual((list.finalized.atoms[0] as? MTOverArrow)?.direction, .leftRight)
    }

    func testPlainOverlineIsUnchanged() throws {
        let over = MTOverLine()
        over.innerList = MTMathListBuilder.build(fromString: "x")
        let list = MTMathList()
        list.add(over)
        let shown = try XCTUnwrap(MTTypesetter.createLineForMathList(list, font: MTFontManager().defaultFont, style: .text))
        XCTAssertNil((shown.subDisplays.first as? MTLineDisplay)?.arrowDirection)
    }
}
