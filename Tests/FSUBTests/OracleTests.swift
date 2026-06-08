import Testing
@testable import FSUB

/// Type preservation is a theorem for the clean Fsub calculus, so every
/// well-typed closed term must satisfy both properties on the clean port. These
/// hand-built terms span term-β, type-β, subsumption-to-Top, and nested binders.
@Suite("Oracle (Fsub type preservation)")
struct OracleTests {

    /// Closed, well-typed terms covering each reduction shape.
    static let wellTyped: [(String, Term)] = [
        ("poly-id", .TAbs(.Top, .Abs(.TVar(0), .Var(0)))),
        ("type-redex", .TApp(.TAbs(.Top, .Abs(.TVar(0), .Var(0))), .Top)),
        ("term-redex", .App(.Abs(.Top, .Var(0)), .TAbs(.Top, .Abs(.TVar(0), .Var(0))))),
        ("nested-tabs", .TAbs(.Top, .TApp(.TAbs(.Top, .Abs(.TVar(0), .Var(0))), .TVar(0)))),
        ("apply-poly-id-to-itself",
            .App(
                .Abs(.All(.Top, .Arr(.TVar(0), .TVar(0))), .Var(0)),
                .TAbs(.Top, .Abs(.TVar(0), .Var(0))))),
    ]

    @Test("All well-typed terms are typeable in the empty context")
    func areTypeable() {
        for (name, t) in Self.wellTyped {
            #expect(mt(t) != nil, "\(name) should be well-typed: \(t)")
        }
    }

    @Test("Clean implementation preserves types (single + multi) on all of them")
    func cleanPreserves() {
        for (name, t) in Self.wellTyped {
            #expect(prop_single_preserve(t) == true, "\(name) SinglePreserve on clean")
            #expect(prop_multi_preserve(t) == true, "\(name) MultiPreserve on clean")
        }
    }

    @Test("Type wire round-trips, accepting bare and parenthesized Top")
    func typeDecode() throws {
        #expect(try decodeTyp(parseSExpr("Top")) == .Top)
        #expect(try decodeTyp(parseSExpr("(Top)")) == .Top)
        let f = try decodeTyp(parseSExpr("(All (Top) (Arr (TVar 0) (TVar 0)))"))
        #expect(f == .All(.Top, .Arr(.TVar(0), .TVar(0))))
    }

    @Test("Term wire decodes all constructors and round-trips description")
    func termDecode() throws {
        let s = "(TApp (TAbs (Top) (Abs (TVar 0) (Var 0))) (Top))"
        let t = try decodeTerm(parseSExpr(s))
        #expect(t == .TApp(.TAbs(.Top, .Abs(.TVar(0), .Var(0))), .Top))
        let reparsed = try decodeTerm(parseSExpr(t.description))
        #expect(reparsed == t)
    }

    @Test("getTyp + subtyping basics")
    func typingBasics() {
        // ΛX<:Top. λx:X. x  :  All Top. X -> X
        #expect(getTyp(40, .Empty, .TAbs(.Top, .Abs(.TVar(0), .Var(0))))
                == .All(.Top, .Arr(.TVar(0), .TVar(0))))
        // open term (free var) is ill-typed in the empty context
        #expect(getTyp(40, .Empty, .Var(0)) == nil)
        // everything is a subtype of Top
        #expect(subCheck(40, .Empty, .All(.Top, .Arr(.TVar(0), .TVar(0))), .Top))
        // Top is not a subtype of an arrow
        #expect(!subCheck(40, .Empty, .Top, .Arr(.Top, .Top)))
    }
}
