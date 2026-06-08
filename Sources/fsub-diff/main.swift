import FSUB
import Foundation

// Differential-oracle helper (mirrors the Haskell reference's `diff_oracle`
// bin): read one term per line from stdin, print "<inferred type>\t<40-step
// normal form>" per line in canonical wire form. Running this and the Haskell
// bin on the same corpus and diffing the output validates this port's `getTyp`
// + `tshift`/`shift`/`tsubst`/`subst`/`substTyp`/`pstep` against the independent
// reference.

while let line = readLine(strippingNewline: true) {
    let s = line.trimmingCharacters(in: .whitespaces)
    if s.isEmpty { continue }
    do {
        let t = try decodeTerm(parseSExpr(s))
        let ty = getTyp(40, .Empty, t).map { $0.description } ?? "ILL"
        let nf = multistep(40, pstep, t).map { $0.description } ?? "NONE"
        print("\(ty)\t\(nf)")
    } catch {
        print("PARSE_ERR\t\(error)")
    }
}
