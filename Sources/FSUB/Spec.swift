// Fsub type-preservation properties — ported from alpaylan/etna-haskell-fsub
// `src/Spec.hs`.
//
// Properties return `Bool?`:
//   - `true`  → property held
//   - `false` → violated (a real counterexample: a mutated shift/subst let a
//                reduct escape its type)
//   - `nil`   → discarded (the input term is ill-typed in the empty context, so
//                there is no type to preserve — `mt` returned `nil`)
//
// Preservation is a theorem for the clean calculus, so every well-typed input
// yields `true`; a mutant breaks substitution and a reduct escapes the type.

/// Type of a closed term (empty context), with the reference's fuel of 40.
public func mt(_ t: Term) -> Typ? {
    getTyp(40, .Empty, t)
}

/// `mtypeCheck`: a step that produced no term (`nil`) trivially preserves;
/// otherwise the reduct must still check at the original type.
public func mTypeCheck(_ t: Term?, _ ty: Typ) -> Bool {
    guard let t else { return true }
    return typeCheck(.Empty, t, ty)
}

/// Single-step preservation: one `pstep` keeps the type.
public func prop_single_preserve(_ t: Term) -> Bool? {
    guard let ty = mt(t) else { return nil }
    return mTypeCheck(pstep(t), ty)
}

/// Multi-step preservation: up to 40 `pstep`s keep the type.
public func prop_multi_preserve(_ t: Term) -> Bool? {
    guard let ty = mt(t) else { return nil }
    return mTypeCheck(multistep(40, pstep, t), ty)
}
