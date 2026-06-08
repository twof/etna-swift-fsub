// Type inference + subtyping for Fsub — ported from alpaylan/etna-haskell-fsub
// `src/Type.hs`. NOT mutated (only the shift/subst machinery is). Note `getTyp`
// on a `TApp` calls the (mutatable) `tsubst`, so a `tsubst` mutant perturbs the
// inferred type itself — that is the intended ETNA dynamics: the property infers
// a type with the mutated machinery, reduces with it, and re-checks.
//
// `fuel` bounds the promotion / subtyping recursion (Haskell passes 40 in the
// property and -1 = "indefinitely" in `typeCheck`); for well-formed inputs the
// recursion is structurally decreasing so -1 terminates.

public func getTyp(_ fuel: Int, _ e: Env, _ t: Term) -> Typ? {
    switch t {
    case let .Var(x):
        return wfEnv(e) ? getVar(e, x) : nil
    case let .Abs(ty1, t2):
        guard let ty2 = getTyp(fuel, .EVar(e, ty1), t2) else { return nil }
        return .Arr(ty1, ty2)
    case let .App(t1, t2):
        guard let ty1 = getTyp(fuel, e, t1) else { return nil }
        guard case let .Arr(ty11, ty12)? = promoteTVar(fuel, e, ty1) else { return nil }
        guard let ty2 = getTyp(fuel, e, t2) else { return nil }
        return subCheck(fuel, e, ty2, ty11) ? ty12 : nil
    case let .TAbs(ty1, t2):
        guard let ty2 = getTyp(fuel, .EBound(e, ty1), t2) else { return nil }
        return .All(ty1, ty2)
    case let .TApp(t1, ty2):
        guard let ty1 = getTyp(fuel, e, t1) else { return nil }
        guard case let .All(ty11, ty12)? = promoteTVar(fuel, e, ty1) else { return nil }
        return subCheck(fuel, e, ty2, ty11) ? tsubst(ty12, 0, ty2) : nil
    }
}

/// Promote a type variable to its bound until it is no longer a `TVar` (or fuel
/// runs out / the type is ill-formed).
public func promoteTVar(_ fuel: Int, _ e: Env, _ ty: Typ) -> Typ? {
    if fuel == 0 { return nil }
    if !(wfEnv(e) && wfTyp(e, ty)) { return nil }
    if case let .TVar(n) = ty {
        guard let bound = getBound(e, n) else { return nil }
        return promoteTVar(fuel - 1, e, bound)
    }
    return ty
}

/// Subtyping check `ty1 <: ty2` under environment `e`.
public func subCheck(_ fuel: Int, _ e: Env, _ ty1: Typ, _ ty2: Typ) -> Bool {
    if fuel == 0 { return false }
    // `_ <: Top` (any well-formed type) — must be checked before the TVar case
    // to mirror the Haskell clause order.
    if case .Top = ty2 { return wfEnv(e) && wfTyp(e, ty1) }
    switch (ty1, ty2) {
    case let (.TVar(x1), _):
        if ty1 == ty2 { return wfEnv(e) && wfTyp(e, ty1) }
        guard let ty1p = getBound(e, x1) else { return false }
        return subCheck(fuel - 1, e, ty1p, ty2)
    case let (.Arr(s1, s2), .Arr(t1, t2)):
        return subCheck(fuel - 1, e, t1, s1) && subCheck(fuel - 1, e, s2, t2)
    case let (.All(s1, s2), .All(t1, t2)):
        return subCheck(fuel - 1, e, t1, s1) && subCheck(fuel - 1, .EBound(e, t1), s2, t2)
    default:
        return false
    }
}

public func typeCheck(_ e: Env, _ t: Term, _ ty: Typ) -> Bool {
    guard let tyP = getTyp(-1, e, t) else { return false }
    return subCheck(-1, e, tyP, ty)
}
