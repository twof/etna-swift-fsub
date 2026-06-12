import FSUB
import PropertyTestingKit

// MARK: - Bespoke well-typed term generator (generation only)
//
// A type-directed generator of CLOSED, WELL-TYPED Fsub terms, ported from the
// ETNA bespoke strategy (alpaylan/etna-haskell-fsub `src/Strategy/Correct.hs`).
// It is INDEPENDENT of the mutated machinery in `FSUB` (`tshift`/`shift`/
// `tsubst`/`subst`/...): it only manipulates the typing context and matches on
// types, and uses its OWN private clean `gtshift` (mirroring the reference,
// which redefines a correct `tshift` at the bottom of `Correct.hs`). So it keeps
// producing valid, well-typed inputs regardless of which mutant is active — the
// reason Fsub is tractable at all (a type-based generator of arbitrary `Term`s
// would be ill-typed ~always and discard everything).

/// The generator's private, always-correct type-shift (independent of the
/// mutatable `FSUB.tshift`).
func gtshift(_ x: Int, _ ty: Typ) -> Typ {
    switch ty {
    case .Top:
        return .Top
    case let .TVar(y):
        return x <= y ? .TVar(1 + y) : .TVar(y)
    case let .Arr(t1, t2):
        return .Arr(gtshift(x, t1), gtshift(x, t2))
    case let .All(t1, t2):
        return .All(gtshift(x, t1), gtshift(1 + x, t2))
    }
}

// MARK: - QuickCheck-style combinators over FastRNG

/// Weighted choice (`frequency`); weights must sum to > 0.
func frequency<T>(_ gs: [(Int, (inout FastRNG) -> T)], _ rng: inout FastRNG) -> T {
    let total = gs.reduce(0) { $0 + $1.0 }
    let n = Int.random(in: 1...total, using: &rng)
    var acc = 0
    for (w, g) in gs {
        acc += w
        if n <= acc { return g(&rng) }
    }
    return gs[gs.count - 1].1(&rng)  // unreachable
}

/// QuickChick-style `backtrack`: weighted-random pick an option; if it yields a
/// value, return it; otherwise drop it and retry the remaining options. `nil`
/// only if every option fails.
func backtrack<T>(_ gs: [(Int, (inout FastRNG) -> T?)], _ rng: inout FastRNG) -> T? {
    var items = gs
    var total = items.reduce(0) { $0 + $1.0 }
    while !items.isEmpty {
        if total <= 0 { return nil }
        let n = Int.random(in: 1...total, using: &rng)
        var acc = 0
        var idx = 0
        for (i, it) in items.enumerated() {
            acc += it.0
            if n <= acc { idx = i; break }
        }
        let (k, g) = items[idx]
        if let r = g(&rng) { return r }
        items.remove(at: idx)
        total -= k
    }
    return nil
}

// MARK: - Type generation

func countTVar(_ e: Env) -> Int {
    switch e {
    case .Empty: return 0
    case let .EVar(e1, _): return countTVar(e1)
    case let .EBound(e1, _): return 1 + countTVar(e1)
    }
}

/// `genExactTyp`: a well-formed type of bounded depth `n` in context `e`.
func genExactTyp(_ n: Int, _ e: Env, _ rng: inout FastRNG) -> Typ {
    if n <= 0 { return genExactTyp0(e, &rng) }
    let m = n - 1
    return frequency([
        (2, { r in genAll(m, e, &r) }),
        (2, { r in genArr(m, e, &r) }),
        (1, { r in genExactTyp0(e, &r) }),
    ], &rng)
}

private func genAll(_ n: Int, _ e: Env, _ rng: inout FastRNG) -> Typ {
    // ty1 <- oneof [Top, genExactTyp n e]
    let ty1: Typ = Bool.random(using: &rng) ? .Top : genExactTyp(n, e, &rng)
    let ty2 = genExactTyp(n, .EBound(e, ty1), &rng)
    return .All(ty1, ty2)
}

private func genArr(_ n: Int, _ e: Env, _ rng: inout FastRNG) -> Typ {
    // ty1 <- oneof (genExactTyp n e : [pick a bound tvar, if any])
    let tvarCount = countTVar(e)
    let pickTVar = tvarCount > 0 && Bool.random(using: &rng)
    let ty1: Typ = pickTVar ? .TVar(Int.random(in: 0..<tvarCount, using: &rng))
                            : genExactTyp(n, e, &rng)
    let ty2 = genExactTyp(n, .EVar(e, ty1), &rng)
    return .Arr(ty1, ty2)
}

/// `genExactTyp0`: a leaf type — a bound type-variable applied to itself when
/// one exists, else the canonical inhabited polymorphic type.
func genExactTyp0(_ e: Env, _ rng: inout FastRNG) -> Typ {
    let count = countTVar(e)
    if count == 0 {
        return .All(.Top, .Arr(.TVar(0), .TVar(0)))
    }
    let ty: Typ = .TVar(Int.random(in: 0..<count, using: &rng))
    return .Arr(ty, ty)
}

// MARK: - Term generation

/// `genExactTerm`: a term of EXACTLY type `ty` in context `e`, of bounded depth
/// `n`. Returns `nil` when no option succeeds (the caller backtracks / retries).
func genExactTerm(_ n: Int, _ e: Env, _ ty: Typ, _ rng: inout FastRNG) -> Term? {
    if n <= 0 { return genExactTerm0(e, ty, &rng) }
    let m = n - 1
    return backtrack([
        (1, { r in genExactTerm0(e, ty, &r) }),
        (1, { r in gAbsLike(m, e, ty, &r) }),
        (1, { r in gApp(m, e, ty, &r) }),
        (1, { r in gTApp(m, e, ty, &r) }),
        (1, { r in gTAppReplace(m, e, ty, &r) }),
    ], &rng)
}

/// `g1`: introduce the type via `Abs`/`TAbs` when `ty` is `Arr`/`All`.
private func gAbsLike(_ n: Int, _ e: Env, _ ty: Typ, _ rng: inout FastRNG) -> Term? {
    switch ty {
    case let .Arr(t1, t2):
        guard let b = genExactTerm(n, .EVar(e, t1), t2, &rng) else { return nil }
        return .Abs(t1, b)
    case let .All(t1, t2):
        guard let b = genExactTerm(n, .EBound(e, t1), t2, &rng) else { return nil }
        return .TAbs(t1, b)
    default:
        return nil
    }
}

/// `g2`: build `ty` by applying a function `e1 : ty' -> ty` to `e2 : ty'`. The
/// source of the β-redexes that exercise term substitution.
private func gApp(_ n: Int, _ e: Env, _ ty: Typ, _ rng: inout FastRNG) -> Term? {
    let ty1 = genExactTyp(n, e, &rng)
    guard let t1 = genExactTerm(n, e, .Arr(ty1, ty), &rng) else { return nil }
    guard let t2 = genExactTerm(n, e, ty1, &rng) else { return nil }
    return .App(t1, t2)
}

/// `g3`: build `ty` by a type-application `(e1 : All ty1. ↑ty) [ty1]`. A source
/// of type-β-redexes (exercising type substitution).
private func gTApp(_ n: Int, _ e: Env, _ ty: Typ, _ rng: inout FastRNG) -> Term? {
    let ty1 = genExactTyp(n, e, &rng)
    guard let t1 = genExactTerm(n, e, .All(ty1, gtshift(0, ty)), &rng) else { return nil }
    return .TApp(t1, ty1)
}

/// `g4`: like `g3` but abstracts a candidate sub-type of `ty` so the polymorphic
/// body genuinely mentions the bound variable (`genReplace`).
private func gTAppReplace(_ n: Int, _ e: Env, _ ty: Typ, _ rng: inout FastRNG) -> Term? {
    guard let (ty2, ty12) = genReplace(ty, &rng) else { return nil }
    guard let t1 = genExactTerm(n, e, .All(ty2, ty12), &rng) else { return nil }
    return .TApp(t1, ty2)
}

/// `genExactTerm0`: the size-0 base — either introduce via `Abs`/`TAbs`, or use
/// a bound term-variable of the right type.
func genExactTerm0(_ e: Env, _ ty: Typ, _ rng: inout FastRNG) -> Term? {
    return backtrack([
        (1, { r in g0Intro(e, ty, &r) }),
        (1, { r in genBoundVars(e, ty, &r) }),
    ], &rng)
}

private func g0Intro(_ e: Env, _ ty: Typ, _ rng: inout FastRNG) -> Term? {
    switch ty {
    case let .Arr(t1, t2):
        guard let b = genExactTerm0(.EVar(e, t1), t2, &rng) else { return nil }
        return .Abs(t1, b)
    case let .All(t1, t2):
        guard let b = genExactTerm0(.EBound(e, t1), t2, &rng) else { return nil }
        return .TAbs(t1, b)
    default:
        return nil
    }
}

/// Bound term-variables whose (lifted) type equals `ty`.
private func boundVars(_ e: Env, _ ty: Typ) -> [Term] {
    func go(_ n: Int, _ m: Int, _ e: Env) -> [Term] {
        switch e {
        case .Empty:
            return []
        case let .EBound(e1, _):
            return go(n, m + 1, e1)
        case let .EVar(e1, tyP):
            let rest = go(n + 1, m, e1)
            return ty == tlift(m, tyP) ? [.Var(n)] + rest : rest
        }
    }
    return go(0, 0, e)
}

private func genBoundVars(_ e: Env, _ ty: Typ, _ rng: inout FastRNG) -> Term? {
    let vs = boundVars(e, ty)
    if vs.isEmpty { return nil }
    return vs[Int.random(in: 0..<vs.count, using: &rng)]
}

private func tlift(_ n: Int, _ ty: Typ) -> Typ {
    var r = ty
    for _ in 0..<n { r = gtshift(0, r) }
    return r
}

// MARK: - genReplace (abstract a candidate sub-type)

private func genReplace(_ ty: Typ, _ rng: inout FastRNG) -> (Typ, Typ)? {
    let cands = fetchCandidateTyps(ty)
    if cands.isEmpty { return nil }
    let ty1 = cands[Int.random(in: 0..<cands.count, using: &rng)]
    let ty2 = replaceTyp(0, gtshift(0, ty), gtshift(0, ty1), &rng)
    return (ty1, ty2)
}

/// Candidate sub-types that are valid abstraction targets (closed enough to be
/// hoisted out under one binder), each `tunshift`ed back to the outer scope.
private func fetchCandidateTyps(_ ty: Typ) -> [Typ] {
    func fetchP(_ n: Int, _ ty: Typ) -> Bool {
        switch ty {
        case .Top: return true
        case let .TVar(np): return n <= np
        case let .Arr(t1, t2): return fetchP(n, t1) && fetchP(n, t2)
        case let .All(t1, t2): return fetchP(n, t1) && fetchP(n + 1, t2)
        }
    }
    func tunshift(_ n: Int, _ ty: Typ) -> Typ {
        switch ty {
        case .Top: return .Top
        case let .TVar(np): return .TVar(np - n)
        case let .Arr(t1, t2): return .Arr(tunshift(n, t1), tunshift(n, t2))
        case let .All(t1, t2): return .All(tunshift(n, t1), tunshift(n + 1, t2))
        }
    }
    func f(_ n: Int, _ ty: Typ) -> [Typ] {
        let l1: [Typ] = fetchP(n, ty) ? [tunshift(n, ty)] : []
        let l2: [Typ]
        switch ty {
        case let .Arr(t1, t2): l2 = f(n, t1) + f(n, t2)
        case let .All(t1, t2): l2 = f(n, t1) + f(n + 1, t2)
        default: l2 = []
        }
        return l1 + l2
    }
    return f(0, ty)
}

/// Replace occurrences of `tyP` in `ty` with the fresh bound variable `TVar n`.
private func replaceTyp(_ n: Int, _ ty: Typ, _ tyP: Typ, _ rng: inout FastRNG) -> Typ {
    let g1Weight = (ty == tyP) ? (n + 2) : 1
    let g1Value: Typ = (ty == tyP) ? .TVar(n) : ty
    switch ty {
    case let .Arr(t1, t2):
        return frequency([
            (n + 2, { r in .Arr(replaceTyp(n, t1, tyP, &r), replaceTyp(n, t2, tyP, &r)) }),
            (g1Weight, { _ in g1Value }),
        ], &rng)
    case let .All(t1, t2):
        return frequency([
            (n + 2, { r in .All(replaceTyp(n, t1, tyP, &r), replaceTyp(n + 1, t2, gtshift(0, tyP), &r)) }),
            (g1Weight, { _ in g1Value }),
        ], &rng)
    default:
        // Leaf (`Top` / `TVar`): the inner `g2` collapses to `g1`.
        return g1Value
    }
}

// MARK: - Entry points

/// A closed, well-typed term: a random closed type of size 4, then a term of
/// that type of size 4 (retrying past the rare `nil`). Falls back to the
/// polymorphic identity, whose type is the canonical leaf `All Top. 0 -> 0`.
public func genTerm(_ rng: inout FastRNG) -> Term {
    let polyId: Term = .TAbs(.Top, .Abs(.TVar(0), .Var(0)))
    for _ in 0..<64 {
        let ty = genExactTyp(4, .Empty, &rng)
        if let t = genExactTerm(4, .Empty, ty, &rng) { return t }
    }
    return polyId
}

// MARK: - Mutation (coverage-guided neighbors)
//
// The key well-typed move is wrapping in an identity redex `(λx:T. x) e`, which
// manufactures a β-redex so the fuzzer can drive coverage into the substitution
// paths even from a normal form. The rest are structural sub-term extractions
// (some may be ill-typed; the property discards those).
func mutateTerm(_ t: Term, _ rng: inout FastRNG) -> Term {
    var out: [Term] = []
    if let ty = mt(t) {
        out.append(.App(.Abs(ty, .Var(0)), t))  // identity redex → reduces to t
    }
    switch t {
    case let .App(f, a):
        out.append(f); out.append(a)
    case let .Abs(_, b):
        out.append(b)
    case let .TAbs(_, b):
        out.append(b)
    case let .TApp(f, _):
        out.append(f)
    case let .Var(i):
        out.append(.Var(i + 1))
        if i > 0 { out.append(.Var(i - 1)) }
    }
    guard !out.isEmpty else { return t }
    return out[Int.random(in: 0..<out.count, using: &rng)]
}

extension Term: MutatorProviding {
    public static var defaultMutator: Mutator<Term> {
        Mutator(
            seeds: [
                // Polymorphic identity applied at a type (type-β-redex →
                // exercises tsubst / substTyp).
                .TApp(.TAbs(.Top, .Abs(.TVar(0), .Var(0))), .Top),
                // (λx:Top. x) (ΛX<:Top. λy:X. y) — term-β-redex (→ subst).
                .App(.Abs(.Top, .Var(0)), .TAbs(.Top, .Abs(.TVar(0), .Var(0)))),
                // Bare polymorphic identity (normal form; a generation seed).
                .TAbs(.Top, .Abs(.TVar(0), .Var(0))),
                // Nested type-abstraction (exercises tshift under binders).
                .TAbs(.Top, .TApp(.TAbs(.Top, .Abs(.TVar(0), .Var(0))), .TVar(0))),
            ],
            mutate: { mutateTerm($0, &$1) },
            generate: { genTerm(&$0) },
            // Real REDUCE/eviction size metric: wire length (the covered-edge
            // proxy saturates on fsub, leaving term drift invisible).
            size: { $0.description.count }
        )
    }
}
