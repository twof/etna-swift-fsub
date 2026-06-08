import Testing
@testable import FSUB
@testable import FSUBGen
import PropertyTestingKit

/// The bespoke generator's defining invariant: it must emit ONLY well-typed
/// closed terms, regardless of which mutant is active (it never touches the
/// mutated machinery — it uses its own clean `gtshift`). If it ever produced an
/// ill-typed term the property would discard it, starving the search.
@Suite("Bespoke generator")
struct GeneratorTests {

    @Test("Every generated term is well-typed (closed)")
    func generatesWellTyped() {
        var rng = FastRNG()
        for _ in 0..<5_000 {
            let t = genTerm(&rng)
            #expect(mt(t) != nil, "generated ill-typed term: \(t)")
        }
    }

    @Test("Generator produces redexes (reducible terms), not just normal forms")
    func generatesRedexes() {
        var rng = FastRNG()
        var reducible = 0
        for _ in 0..<2_000 where pstep(genTerm(&rng)) != nil {
            reducible += 1
        }
        #expect(reducible > 0, "generator never produced a reducible term")
    }

    @Test("Generated terms preserve types on clean (no false counterexamples)")
    func generatedPreserve() {
        var rng = FastRNG()
        for _ in 0..<2_000 {
            let t = genTerm(&rng)
            #expect(prop_single_preserve(t) != false, "false counterexample on clean: \(t)")
            #expect(prop_multi_preserve(t) != false, "false counterexample on clean: \(t)")
        }
    }
}
