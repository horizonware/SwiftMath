import XCTest
@testable import SwiftMath

/// Opt-in per-atom spacing and script placement (MathWright patch, fix-palette-symbol-classes, Ryan 2026-12-04).
/// `spacesAsInner`: an ORDINARY glyph atom spaced as TeX's Inner class (`\cdots`, `\ldots` are `\mathinner`) - a
/// plain `.inner` atom traps on the typesetter's `as! MTInner` cast. `drawsAsSuperscript`: an ordinary atom drawn as
/// a superscript of whatever precedes it (a prime typed as its own character, `x′` = `x^{\prime}`), still one atom.
final class MTSpacingClassTests: XCTestCase {
    private lazy var font: MTFont = MTFontManager().defaultFont!.copy(withSize: 18)

    private func display(_ atoms: [MTMathAtom], style: MTLineStyle = .text) throws -> MTMathListDisplay {
        let list = MTMathList()
        for atom in atoms { list.add(atom) }
        return try XCTUnwrap(MTTypesetter.createLineForMathList(list, font: font, style: style))
    }

    private func width(_ atoms: [MTMathAtom], style: MTLineStyle = .text) throws -> CGFloat {
        try display(atoms, style: style).width
    }

    private func atom(_ type: MTMathAtomType, _ text: String, inner: Bool = false, raised: Bool = false) -> MTMathAtom {
        let atom = MTMathAtom(type: type, value: text)
        atom.spacesAsInner = inner
        atom.drawsAsSuperscript = raised
        return atom
    }

    private func built(_ latex: String) throws -> MTMathListDisplay {
        let list = try XCTUnwrap(MTMathListBuilder.build(fromString: latex))
        return try XCTUnwrap(MTTypesetter.createLineForMathList(list, font: font, style: .text))
    }

    // MARK: Defaults

    func testDefaultsAreOffAndCopied() {
        let plain = MTMathAtom(type: .ordinary, value: "a")
        XCTAssertFalse(plain.spacesAsInner)
        XCTAssertFalse(plain.drawsAsSuperscript)
        let flagged = atom(.ordinary, "a", inner: true, raised: true)
        XCTAssertTrue(flagged.copy().spacesAsInner)
        XCTAssertTrue(flagged.copy().drawsAsSuperscript)
        let list = MTMathList()
        list.add(flagged)
        XCTAssertTrue(list.finalized.atoms[0].spacesAsInner)
        XCTAssertTrue(list.finalized.atoms[0].drawsAsSuperscript)
        XCTAssertTrue(MTMathList(list)?.atoms[0].spacesAsInner == true)
        XCTAssertTrue(MTMathList(list)?.atoms[0].drawsAsSuperscript == true)
    }

    func testDefaultOutputUnchanged() throws {
        let built = try XCTUnwrap(MTMathListBuilder.build(fromString: "a\\cdots b+x^{\\prime},\\ldots"))
        let again = try XCTUnwrap(MTMathListBuilder.build(fromString: "a\\cdots b+x^{\\prime},\\ldots"))
        again.atoms.forEach { $0.spacesAsInner = false; $0.drawsAsSuperscript = false }
        let first = try XCTUnwrap(MTTypesetter.createLineForMathList(built, font: font, style: .text))
        let second = try XCTUnwrap(MTTypesetter.createLineForMathList(again, font: font, style: .text))
        XCTAssertEqual(first.width, second.width, accuracy: 0.0001)
    }

    // MARK: spacesAsInner (18 pt: 1 mu = 1 pt)

    func testInnerOpensAThinSpaceEitherSideOfALetter() throws {
        let plain = try width([atom(.variable, "a"), atom(.ordinary, "\u{22EF}"), atom(.variable, "b")])
        let inner = try width([atom(.variable, "a"), atom(.ordinary, "\u{22EF}", inner: true), atom(.variable, "b")])
        XCTAssertEqual(inner - plain, 6, accuracy: 0.01) // Ord-Inner thin + Inner-Ord thin
    }

    func testInnerOpensAThinSpaceBeforePunctuation() throws {
        let plain = try width([atom(.ordinary, "\u{2026}"), atom(.punctuation, ",")])
        let inner = try width([atom(.ordinary, "\u{2026}", inner: true), atom(.punctuation, ",")])
        XCTAssertEqual(inner - plain, 3, accuracy: 0.01) // Inner-Punct thin; Ord-Punct none
    }

    func testInnerBesideBinaryAndRelationMatchesOrdinary() throws {
        for (left, right) in [("+", "+"), ("=", "=")] {
            let type: MTMathAtomType = left == "+" ? .binaryOperator : .relation
            let plain = try width([atom(.variable, "a"), atom(type, left), atom(.ordinary, "\u{22EF}"),
                                   atom(type, right), atom(.variable, "b")])
            let inner = try width([atom(.variable, "a"), atom(type, left), atom(.ordinary, "\u{22EF}", inner: true),
                                   atom(type, right), atom(.variable, "b")])
            XCTAssertEqual(inner, plain, accuracy: 0.01, "\(left): Bin/Rel space Inner as they space Ord")
        }
    }

    func testInnerSpacesVanishInScriptStyle() throws {
        let plain = try width([atom(.variable, "a"), atom(.ordinary, "\u{22EF}"), atom(.variable, "b")], style: .script)
        let inner = try width([atom(.variable, "a"), atom(.ordinary, "\u{22EF}", inner: true), atom(.variable, "b")],
                              style: .script)
        XCTAssertEqual(inner, plain, accuracy: 0.01) // Ord-Inner is a non-script thin space
    }

    func testInnerKeepsItsGlyphInALine() throws {
        let shown = try display([atom(.variable, "a"), atom(.ordinary, "\u{22EF}", inner: true), atom(.variable, "b")])
        let lines = shown.subDisplays.compactMap { $0 as? MTCTLineDisplay }
        XCTAssertTrue(lines.contains { $0.atoms.contains { $0.nucleus == "\u{22EF}" } })
        XCTAssertEqual(lines.flatMap(\.atoms).count, 3, "no atom fused into or dropped beside the inner glyph")
    }

    // MARK: drawsAsSuperscript

    private func raisedLine(_ shown: MTMathListDisplay, _ glyph: String) throws -> MTCTLineDisplay {
        try XCTUnwrap(shown.subDisplays.compactMap { $0 as? MTCTLineDisplay }
            .first { $0.atoms.contains { $0.nucleus.contains(glyph) } })
    }

    func testPrimeDrawsLikeASuperscriptPrime() throws {
        let reference = try built("x^{\\prime}")
        let shown = try display([atom(.variable, "x"), atom(.ordinary, "\u{2032}", raised: true)])
        let prime = try raisedLine(shown, "\u{2032}")
        let referenceScript = try XCTUnwrap(reference.subDisplays.first { ($0 as? MTMathListDisplay)?.type == .superscript })
        XCTAssertEqual(prime.position.y, referenceScript.position.y, accuracy: 0.01)
        XCTAssertEqual(prime.position.x, referenceScript.position.x, accuracy: 0.01)
        XCTAssertEqual(prime.width, referenceScript.width, accuracy: 0.01)
        XCTAssertEqual(shown.width, reference.width, accuracy: 0.01)
        XCTAssertEqual(prime.range.location, 1, "the prime keeps its own index")
    }

    func testConsecutivePrimesShareOneHeightWithNoGap() throws {
        let reference = try built("x^{\\prime\\prime}")
        let shown = try display([atom(.variable, "x"), atom(.ordinary, "\u{2032}", raised: true),
                                 atom(.ordinary, "\u{2032}", raised: true)])
        let referenceScript = try XCTUnwrap(reference.subDisplays.first { ($0 as? MTMathListDisplay)?.type == .superscript })
        let prime = try raisedLine(shown, "\u{2032}")
        XCTAssertEqual(prime.position.y, referenceScript.position.y, accuracy: 0.01)
        XCTAssertEqual(shown.width, reference.width, accuracy: 0.01)
        XCTAssertEqual(prime.atoms.count, 2, "both primes stay distinct atoms")
    }

    func testPrimeAfterAFractionClearsItsTop() throws {
        let reference = try built("\\frac{1}{2}^{\\prime}")
        let fraction = MTFraction()
        fraction.numerator = MTMathListBuilder.build(fromString: "1")
        fraction.denominator = MTMathListBuilder.build(fromString: "2")
        let shown = try display([fraction, atom(.ordinary, "\u{2032}", raised: true)])
        let referenceScript = try XCTUnwrap(reference.subDisplays.first { ($0 as? MTMathListDisplay)?.type == .superscript })
        XCTAssertEqual(try raisedLine(shown, "\u{2032}").position.y, referenceScript.position.y, accuracy: 0.01)
    }

    func testLeadingPrimeSitsAtTheSuperscriptHeight() throws {
        let reference = try built("{}^{\\prime}")
        let shown = try display([atom(.ordinary, "\u{2032}", raised: true)])
        let referenceScript = try XCTUnwrap(reference.subDisplays.first { ($0 as? MTMathListDisplay)?.type == .superscript })
        XCTAssertEqual(try raisedLine(shown, "\u{2032}").position.y, referenceScript.position.y, accuracy: 0.01)
    }

    func testTheNextAtomFollowsThePrime() throws {
        let shown = try display([atom(.variable, "x"), atom(.ordinary, "\u{2032}", raised: true),
                                 atom(.relation, "="), atom(.variable, "y")])
        let prime = try raisedLine(shown, "\u{2032}")
        let equals = try raisedLine(shown, "=")
        XCTAssertGreaterThan(equals.position.x, prime.position.x + prime.width)
        XCTAssertEqual(equals.position.y, 0, accuracy: 0.001, "the line after a prime is back on the baseline")
    }

    func testAPrimeWithItsOwnScriptStillTypesets() throws {
        let prime = atom(.ordinary, "\u{2032}", raised: true)
        prime.superScript = MTMathListBuilder.build(fromString: "2")
        let shown = try display([atom(.variable, "x"), prime])
        XCTAssertTrue(shown.subDisplays.contains { ($0 as? MTMathListDisplay)?.type == .superscript })
        XCTAssertGreaterThan(shown.width, try width([atom(.variable, "x"), atom(.ordinary, "\u{2032}", raised: true)]))
    }
}
