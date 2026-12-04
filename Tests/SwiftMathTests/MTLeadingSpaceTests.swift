import XCTest
@testable import SwiftMath

/// Opt-in per-atom leading space (MathWright patch, extend-function-name-detection, Ryan 2026-12-04).
/// `leadingSpaceMu` adds that many math units before the atom, at the current style's mu; 0 = upstream.
final class MTLeadingSpaceTests: XCTestCase {
    private lazy var font: MTFont = MTFontManager().defaultFont!.copy(withSize: 18)

    private func width(_ atoms: [MTMathAtom], style: MTLineStyle = .text) throws -> CGFloat {
        let list = MTMathList()
        for atom in atoms { list.add(atom) }
        return try XCTUnwrap(MTTypesetter.createLineForMathList(list, font: font, style: style)).width
    }

    private func ord(_ text: String, leading: CGFloat = 0) -> MTMathAtom {
        let atom = MTMathAtom(type: .variable, value: text)
        atom.leadingSpaceMu = leading
        return atom
    }

    func testDefaultIsZeroAndCopied() {
        XCTAssertEqual(MTMathAtom(type: .ordinary, value: "a").leadingSpaceMu, 0)
        let atom = ord("a", leading: 3)
        XCTAssertEqual(atom.copy().leadingSpaceMu, 3)
        let list = MTMathList()
        list.add(atom)
        XCTAssertEqual(list.finalized.atoms[0].leadingSpaceMu, 3)
        XCTAssertEqual(MTMathList(list)?.atoms[0].leadingSpaceMu, 3)
    }

    func testFusedRunPathAddsTheSpace() throws {
        // Two letters would fuse into one CTLine; the spaced atom must still open the gap.
        let plain = try width([ord("x"), ord("s"), ord("i")])
        let spaced = try width([ord("x"), ord("s", leading: 3), ord("i")])
        XCTAssertEqual(spaced - plain, 3, accuracy: 0.01) // 18 pt: 1 mu = 1 pt
    }

    func testFirstAtomOfAListGetsTheSpace() throws {
        let plain = try width([ord("s"), ord("i")])
        let spaced = try width([ord("s", leading: 3), ord("i")])
        XCTAssertEqual(spaced - plain, 3, accuracy: 0.01)
    }

    func testSeparateAtomPathAddsTheSpace() throws {
        func fraction(_ leading: CGFloat) -> MTFraction {
            let fraction = MTFraction()
            fraction.numerator = MTMathListBuilder.build(fromString: "1")
            fraction.denominator = MTMathListBuilder.build(fromString: "2")
            fraction.leadingSpaceMu = leading
            return fraction
        }
        let plain = try width([ord("x"), fraction(0)])
        let spaced = try width([ord("x"), fraction(3)])
        XCTAssertEqual(spaced - plain, 3, accuracy: 0.01)
        let firstPlain = try width([fraction(0)])
        XCTAssertEqual(try width([fraction(3)]) - firstPlain, 3, accuracy: 0.01)
    }

    func testSpaceScalesWithScriptStyle() throws {
        let plain = try width([ord("x"), ord("s")], style: .script)
        let spaced = try width([ord("x"), ord("s", leading: 3)], style: .script)
        let scale = try XCTUnwrap(font.mathTable?.scriptScaleDown)
        XCTAssertEqual(spaced - plain, 3 * scale, accuracy: 0.02)
    }

    func testDefaultOutputUnchanged() throws {
        let built = try XCTUnwrap(MTMathListBuilder.build(fromString: "ab+\\frac{1}{2}x"))
        let again = try XCTUnwrap(MTMathListBuilder.build(fromString: "ab+\\frac{1}{2}x"))
        again.atoms.forEach { $0.leadingSpaceMu = 0 }
        let first = try XCTUnwrap(MTTypesetter.createLineForMathList(built, font: font, style: .text))
        let second = try XCTUnwrap(MTTypesetter.createLineForMathList(again, font: font, style: .text))
        XCTAssertEqual(first.width, second.width, accuracy: 0.0001)
    }
}
