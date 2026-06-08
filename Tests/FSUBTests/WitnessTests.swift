import Testing
@testable import FSUB

/// Every harvested witness must be a *legitimate* ground-truth: on the CLEAN
/// implementation it satisfies both properties (`Some(true)`), so it is a
/// counterexample only because its mutant is active. (A fuzzer counterexample
/// found on a mutant is not automatically valid: a `tsubst`/`getTyp` mutant can
/// accept terms the clean checker rejects, which would discard — `nil` — on
/// clean rather than pass. This test rejects any such non-witness.)
@Suite("Witnesses (clean ground-truth)")
struct WitnessTests {

    @Test("All 18 harvested witnesses are well-typed and preserve on clean")
    func witnessesValidOnClean() throws {
        for w in cleanWitnesses {
            let result = try evaluate(property: w.property, input: w.input)
            #expect(
                result == true,
                "\(w.mutant)/\(w.property): expected Some(true) on clean, got \(String(describing: result))"
            )
        }
    }
}
