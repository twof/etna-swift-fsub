// S-expression decoding for ETNA's serialized input format. An Fsub input is a
// single term, so a witness string parses directly to one `Term`:
//   typ  := "Top" | "(Top)" | "(TVar" <int> ")"
//         | "(Arr" <typ> <typ> ")" | "(All" <typ> <typ> ")"
//   term := "(Var" <int> ")" | "(Abs" <typ> <term> ")" | "(App" <term> <term> ")"
//         | "(TAbs" <typ> <term> ")" | "(TApp" <term> <typ> ")"
// e.g. `(TApp (TAbs (Top) (Abs (TVar 0) (Var 0))) (Top))`. The decoder accepts
// both the bare `Top` spelling and the parenthesized `(Top)` that `Display`
// emits.

public enum SExpr: Equatable {
    case atom(String)
    case list([SExpr])
}

public enum DecodeError: Error, CustomStringConvertible {
    case malformed(String)

    public var description: String {
        switch self {
        case let .malformed(m): return "malformed S-expr: \(m)"
        }
    }
}

private func tokenize(_ s: String) -> [String] {
    var tokens: [String] = []
    var current = ""
    func flush() {
        if !current.isEmpty {
            tokens.append(current)
            current = ""
        }
    }
    for ch in s {
        switch ch {
        case "(", ")":
            flush()
            tokens.append(String(ch))
        case " ", "\t", "\n", "\r":
            flush()
        default:
            current.append(ch)
        }
    }
    flush()
    return tokens
}

private func parse(_ tokens: inout ArraySlice<String>) throws -> SExpr {
    guard let head = tokens.first else {
        throw DecodeError.malformed("unexpected end of input")
    }
    tokens = tokens.dropFirst()
    switch head {
    case "(":
        var elements: [SExpr] = []
        while let next = tokens.first, next != ")" {
            elements.append(try parse(&tokens))
        }
        guard tokens.first == ")" else {
            throw DecodeError.malformed("missing closing paren")
        }
        tokens = tokens.dropFirst()
        return .list(elements)
    case ")":
        throw DecodeError.malformed("unexpected closing paren")
    default:
        return .atom(head)
    }
}

public func parseSExpr(_ s: String) throws -> SExpr {
    var tokens = tokenize(s)[...]
    let result = try parse(&tokens)
    guard tokens.isEmpty else {
        throw DecodeError.malformed("trailing tokens: \(Array(tokens))")
    }
    return result
}

// MARK: - Typed decoders

public func decodeInt(_ e: SExpr) throws -> Int {
    guard case let .atom(s) = e, let n = Int(s) else {
        throw DecodeError.malformed("not an int: \(e)")
    }
    return n
}

public func decodeTyp(_ e: SExpr) throws -> Typ {
    switch e {
    case .atom("Top"), .list([.atom("Top")]):
        return .Top
    case let .list(items):
        guard let first = items.first, case let .atom(tag) = first else {
            throw DecodeError.malformed("not a type: \(e)")
        }
        switch tag {
        case "TVar":
            guard items.count == 2 else { throw DecodeError.malformed("TVar arity: \(e)") }
            return .TVar(try decodeInt(items[1]))
        case "Arr":
            guard items.count == 3 else { throw DecodeError.malformed("Arr arity: \(e)") }
            return .Arr(try decodeTyp(items[1]), try decodeTyp(items[2]))
        case "All":
            guard items.count == 3 else { throw DecodeError.malformed("All arity: \(e)") }
            return .All(try decodeTyp(items[1]), try decodeTyp(items[2]))
        default:
            throw DecodeError.malformed("unknown type tag: \(tag)")
        }
    default:
        throw DecodeError.malformed("not a type: \(e)")
    }
}

public func decodeTerm(_ e: SExpr) throws -> Term {
    guard case let .list(items) = e, let first = items.first, case let .atom(tag) = first else {
        throw DecodeError.malformed("not a term: \(e)")
    }
    switch tag {
    case "Var":
        guard items.count == 2 else { throw DecodeError.malformed("Var arity: \(e)") }
        return .Var(try decodeInt(items[1]))
    case "Abs":
        guard items.count == 3 else { throw DecodeError.malformed("Abs arity: \(e)") }
        return .Abs(try decodeTyp(items[1]), try decodeTerm(items[2]))
    case "App":
        guard items.count == 3 else { throw DecodeError.malformed("App arity: \(e)") }
        return .App(try decodeTerm(items[1]), try decodeTerm(items[2]))
    case "TAbs":
        guard items.count == 3 else { throw DecodeError.malformed("TAbs arity: \(e)") }
        return .TAbs(try decodeTyp(items[1]), try decodeTerm(items[2]))
    case "TApp":
        guard items.count == 3 else { throw DecodeError.malformed("TApp arity: \(e)") }
        return .TApp(try decodeTerm(items[1]), try decodeTyp(items[2]))
    default:
        throw DecodeError.malformed("unknown term tag: \(tag)")
    }
}

// MARK: - Property dispatch

/// Evaluate a named property against a single serialized term.
/// Returns `nil` when the input is discarded (ill-typed).
public func evaluate(property: String, input: String) throws -> Bool? {
    let t = try decodeTerm(parseSExpr(input))
    switch property {
    case "SinglePreserve":
        return prop_single_preserve(t)
    case "MultiPreserve":
        return prop_multi_preserve(t)
    default:
        throw DecodeError.malformed("unknown property: \(property)")
    }
}
