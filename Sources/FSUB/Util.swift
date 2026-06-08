// Typing contexts, well-formedness, and reduction control — ported from
// alpaylan/etna-haskell-fsub `src/Util.hs`. None of this is mutated.

/// A typing context as a cons-list (head = innermost binder). `EVar` binds a
/// term variable to its type; `EBound` binds a type variable to its upper bound.
public indirect enum Env: Equatable, Sendable {
    case Empty
    case EVar(Env, Typ)    // type of a term var
    case EBound(Env, Typ)  // upper bound of a type var
}

/// Upper bound of type-variable `x` (shifted past the binders crossed).
public func getBound(_ e: Env, _ x: Int) -> Typ? {
    switch e {
    case .Empty:
        return nil
    case let .EVar(e1, _):
        return getBound(e1, x)
    case let .EBound(e1, ty):
        let inner: Typ? = x == 0 ? ty : getBound(e1, x - 1)
        return inner.map { tshift(0, $0) }
    }
}

/// Type of term-variable `x` (shifted past the type binders crossed).
public func getVar(_ e: Env, _ x: Int) -> Typ? {
    switch e {
    case .Empty:
        return nil
    case let .EBound(e1, _):
        return getVar(e1, x).map { tshift(0, $0) }
    case let .EVar(e1, ty):
        if x == 0 { return ty }
        return getVar(e1, x - 1)
    }
}

// MARK: - Well-formedness (every variable must be bound)

public func wfTyp(_ e: Env, _ ty: Typ) -> Bool {
    switch ty {
    case .Top:
        return true
    case let .TVar(x):
        return getBound(e, x) != nil
    case let .Arr(t1, t2):
        return wfTyp(e, t1) && wfTyp(e, t2)
    case let .All(t1, t2):
        return wfTyp(e, t1) && wfTyp(.EBound(e, t1), t2)
    }
}

public func wfTerm(_ e: Env, _ t: Term) -> Bool {
    switch t {
    case let .Var(x):
        return getVar(e, x) != nil
    case let .Abs(ty1, t2):
        return wfTyp(e, ty1) && wfTerm(.EVar(e, ty1), t2)
    case let .App(t1, t2):
        return wfTerm(e, t1) && wfTerm(e, t2)
    case let .TAbs(ty1, t2):
        return wfTyp(e, ty1) && wfTerm(.EBound(e, ty1), t2)
    case let .TApp(t1, ty2):
        return wfTerm(e, t1) && wfTyp(e, ty2)
    }
}

public func wfEnv(_ e: Env) -> Bool {
    switch e {
    case .Empty:
        return true
    case let .EVar(e1, ty), let .EBound(e1, ty):
        return wfTyp(e1, ty) && wfEnv(e1)
    }
}

// MARK: - Multi-step reduction

/// Up to `fuel` `step`s. Returns the normal form if reached within `fuel`,
/// otherwise `nil` (fuel exhausted) — matching the Haskell reference, where an
/// exhausted multistep makes the preservation property discard rather than fail.
public func multistep(_ fuel: Int, _ step: (Term) -> Term?, _ t: Term) -> Term? {
    if fuel == 0 { return nil }
    if let next = step(t) { return multistep(fuel - 1, step, next) }
    return t
}

public func isNF(_ t: Term) -> Bool {
    switch t {
    case .Var:
        return true
    case let .Abs(_, b):
        return isNF(b)
    case let .App(fun, arg):
        if case .Abs = fun { return false }
        return isNF(fun) && isNF(arg)
    case let .TAbs(_, b):
        return isNF(b)
    case let .TApp(fun, _):
        if case .TAbs = fun { return false }
        return isNF(fun)
    }
}
