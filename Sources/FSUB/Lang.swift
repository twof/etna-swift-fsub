// System F with subtyping (Fsub / the POPLmark calculus), De Bruijn-indexed.
// Ported from the canonical ETNA Fsub workload (jwshii/etna, mirrored by
// alpaylan/etna-haskell-fsub `src/Impl.hs`). This is the type-theory workload
// after STLC: it adds a top type `Top`, bounded type-polymorphism (`All`/`TAbs`/
// `TApp`/`TVar`), and subtyping.
//
// The clean (correct) bodies are active; the mutants live inline as marauder
// source-swap variants — commented-out alternative bodies that ETNA activates +
// recompiles per task (see README "Mutants"; marauder.toml registers Swift as a
// custom language). All 18 task mutants live in the shifting/substitution
// machinery (`tshift`/`shift`/`shiftTyp`/`tsubst`/`subst`/`substTyp`) — the
// capture-avoiding index arithmetic. Typing (`getTyp`/`subCheck`/`promoteTVar`)
// and reduction control flow (`pstep`/`multistep`) are NOT mutated.

public indirect enum Typ: Equatable, Hashable, Codable, Sendable {
    case Top
    case TVar(Int)
    case Arr(Typ, Typ)
    case All(Typ, Typ)
}

public indirect enum Term: Equatable, Hashable, Codable, Sendable {
    case Var(Int)
    case Abs(Typ, Term)
    case App(Term, Term)
    case TAbs(Typ, Term)
    case TApp(Term, Typ)
}

// MARK: - Wire form (canonical ETNA S-expressions)

extension Typ: CustomStringConvertible {
    /// `(Top)`, `(TVar i)`, `(Arr <t1> <t2>)`, `(All <t1> <t2>)`.
    public var description: String {
        switch self {
        case .Top: return "(Top)"
        case let .TVar(i): return "(TVar \(i))"
        case let .Arr(a, b): return "(Arr \(a) \(b))"
        case let .All(a, b): return "(All \(a) \(b))"
        }
    }
}

extension Term: CustomStringConvertible {
    /// `(Var i)`, `(Abs <typ> <body>)`, `(App <f> <a>)`, `(TAbs <typ> <body>)`,
    /// `(TApp <term> <typ>)`.
    public var description: String {
        switch self {
        case let .Var(i): return "(Var \(i))"
        case let .Abs(t, body): return "(Abs \(t) \(body))"
        case let .App(f, a): return "(App \(f) \(a))"
        case let .TAbs(t, body): return "(TAbs \(t) \(body))"
        case let .TApp(f, t): return "(TApp \(f) \(t))"
        }
    }
}

/// Term size (used by the cross-language `size` metric; `sizeFSub`).
public func termSize(_ t: Term) -> Int {
    switch t {
    case .Var: return 1
    case let .Abs(_, b): return 1 + termSize(b)
    case let .App(a, b): return 1 + termSize(a) + termSize(b)
    case let .TAbs(_, b): return 1 + termSize(b)
    case let .TApp(a, _): return 1 + termSize(a)
    }
}

// MARK: - Type-level shifting

public func tshift(_ x: Int, _ ty: Typ) -> Typ {
    switch ty {
    case .Top:
        return .Top
    case let .TVar(y):
        /*| tshift_tvar */
        return x <= y ? .TVar(1 + y) : .TVar(y)
        /*|| tshift_tvar_all */
        /*|
        return .TVar(1 + y)
        */
        /*|| tshift_tvar_no_incr */
        /*|
        return .TVar(y)
        */
        /* |*/
    case let .Arr(t1, t2):
        return .Arr(tshift(x, t1), tshift(x, t2))
    case let .All(t1, t2):
        /*| tshift_all */
        return .All(tshift(x, t1), tshift(1 + x, t2))
        /*|| tshift_all_no_incr */
        /*|
        return .All(tshift(x, t1), tshift(x, t2))
        */
        /* |*/
    }
}

// MARK: - Term-level shifting (over term variables)

public func shift(_ x: Int, _ t: Term) -> Term {
    switch t {
    case let .Var(y):
        /*| shift_var */
        return .Var(x <= y ? 1 + y : y)
        /*|| shift_var_all */
        /*|
        return .Var(1 + y)
        */
        /*|| shift_var_no_incr */
        /*|
        return .Var(y)
        */
        /* |*/
    case let .Abs(ty1, t2):
        /*| shift_abs */
        return .Abs(ty1, shift(1 + x, t2))
        /*|| shift_abs_no_incr */
        /*|
        return .Abs(ty1, shift(x, t2))
        */
        /* |*/
    case let .App(t1, t2):
        return .App(shift(x, t1), shift(x, t2))
    case let .TAbs(ty1, t2):
        return .TAbs(ty1, shift(x, t2))
    case let .TApp(t1, ty2):
        return .TApp(shift(x, t1), ty2)
    }
}

// MARK: - Term-level shifting (over type variables)

public func shiftTyp(_ x: Int, _ t: Term) -> Term {
    switch t {
    case .Var:
        return t
    case let .Abs(ty1, t2):
        return .Abs(tshift(x, ty1), shiftTyp(x, t2))
    case let .App(t1, t2):
        return .App(shiftTyp(x, t1), shiftTyp(x, t2))
    case let .TAbs(ty1, t2):
        /*| shift_typ_tabs */
        return .TAbs(tshift(x, ty1), shiftTyp(1 + x, t2))
        /*|| shift_typ_tabs_no_incr */
        /*|
        return .TAbs(tshift(x, ty1), shiftTyp(x, t2))
        */
        /* |*/
    case let .TApp(t1, ty2):
        return .TApp(shiftTyp(x, t1), tshift(x, ty2))
    }
}

// MARK: - Type-level substitution

public func tsubst(_ ty: Typ, _ x: Int, _ tyP: Typ) -> Typ {
    switch ty {
    case .Top:
        return .Top
    case let .TVar(y):
        /*| tsubst_tvar */
        if y < x { return .TVar(y) }
        if y == x { return tyP }
        return .TVar(y - 1)
        /*|| tsubst_tvar_flip */
        /*|
        if y < x { return .TVar(y - 1) }
        if y == x { return tyP }
        return .TVar(y)
        */
        /*|| tsubst_tvar_no_shift */
        /*|
        if y < x { return .TVar(y) }
        if y == x { return tyP }
        return .TVar(y)
        */
        /*|| tsubst_tvar_over_shift */
        /*|
        if y < x { return .TVar(y - 1) }
        if y == x { return tyP }
        return .TVar(y - 1)
        */
        /* |*/
    case let .Arr(t1, t2):
        return .Arr(tsubst(t1, x, tyP), tsubst(t2, x, tyP))
    case let .All(t1, t2):
        /*| tsubst_all */
        return .All(tsubst(t1, x, tyP), tsubst(t2, x + 1, tshift(0, tyP)))
        /*|| tsubst_all_no_tshift */
        /*|
        return .All(tsubst(t1, x, tyP), tsubst(t2, x + 1, tyP))
        */
        /* |*/
    }
}

// MARK: - Term-level substitution (over term variables)

public func subst(_ t: Term, _ x: Int, _ tP: Term) -> Term {
    switch t {
    case let .Var(y):
        /*| subst_var */
        if y < x { return .Var(y) }
        if y == x { return tP }
        return .Var(y - 1)
        /*|| subst_var_flip */
        /*|
        if y < x { return .Var(y - 1) }
        if y == x { return tP }
        return .Var(y)
        */
        /*|| subst_var_no_decr */
        /*|
        if y < x { return .Var(y) }
        if y == x { return tP }
        return .Var(y)
        */
        /* |*/
    case let .Abs(ty1, t2):
        /*| subst_abs */
        return .Abs(ty1, subst(t2, x + 1, shift(0, tP)))
        /*|| subst_abs_no_shift */
        /*|
        return .Abs(ty1, subst(t2, x + 1, tP))
        */
        /*|| subst_abs_no_incr */
        /*|
        return .Abs(ty1, subst(t2, x, shift(0, tP)))
        */
        /* |*/
    case let .App(t1, t2):
        return .App(subst(t1, x, tP), subst(t2, x, tP))
    case let .TAbs(ty1, t2):
        /*| subst_tabs */
        return .TAbs(ty1, subst(t2, x, shiftTyp(0, tP)))
        /*|| subst_tabs_no_shift */
        /*|
        return .TAbs(ty1, subst(t2, x, tP))
        */
        /* |*/
    case let .TApp(t1, ty2):
        return .TApp(subst(t1, x, tP), ty2)
    }
}

// MARK: - Term-level substitution (over type variables)

public func substTyp(_ t: Term, _ x: Int, _ ty: Typ) -> Term {
    switch t {
    case .Var:
        return t
    case let .Abs(ty1, t2):
        return .Abs(tsubst(ty1, x, ty), substTyp(t2, x, ty))
    case let .App(t1, t2):
        return .App(substTyp(t1, x, ty), substTyp(t2, x, ty))
    case let .TAbs(ty1, t2):
        /*| subst_typ_tabs */
        return .TAbs(tsubst(ty1, x, ty), substTyp(t2, x + 1, tshift(0, ty)))
        /*|| subst_typ_tabs_no_incr */
        /*|
        return .TAbs(tsubst(ty1, x, ty), substTyp(t2, x, tshift(0, ty)))
        */
        /*|| subst_typ_tabs_no_shift */
        /*|
        return .TAbs(tsubst(ty1, x, ty), substTyp(t2, x + 1, ty))
        */
        /* |*/
    case let .TApp(t1, ty2):
        return .TApp(substTyp(t1, x, ty), tsubst(ty2, x, ty))
    }
}

// MARK: - Reduction (parallel small-step) — not mutated

public func pstep(_ t: Term) -> Term? {
    switch t {
    case let .Abs(ty, e):
        guard let ep = pstep(e) else { return nil }
        return .Abs(ty, ep)
    case let .App(fun, arg):
        if case let .Abs(_, t1) = fun {
            let t1p = pstep(t1) ?? t1
            let t2p = pstep(arg) ?? arg
            return subst(t1p, 0, t2p)
        }
        let m1 = pstep(fun)
        let m2 = pstep(arg)
        if m1 == nil && m2 == nil { return nil }
        return .App(m1 ?? fun, m2 ?? arg)
    case let .TAbs(ty, e):
        guard let ep = pstep(e) else { return nil }
        return .TAbs(ty, ep)
    case let .TApp(fun, ty):
        if case let .TAbs(_, t1) = fun {
            let t1p = pstep(t1) ?? t1
            return substTyp(t1p, 0, ty)
        }
        guard let fp = pstep(fun) else { return nil }
        return .TApp(fp, ty)
    case .Var:
        return nil
    }
}
