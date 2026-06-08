@testable import FSUB

/// Ground-truth Fsub witnesses, harvested by fuzzing each mutant (scripts/
/// detect.sh) and validated to be `Some(true)` on the CLEAN implementation
/// (type preservation is a theorem) and a counterexample once the named mutant
/// is active. Each mutant ships the same witness for both properties -> 36 rows.
struct Witness {
    let mutant: String
    let property: String
    let input: String
    init(_ m: String, _ p: String, _ i: String) { mutant = m; property = p; input = i }
}

let mutantWitnesses: [(String, String)] = [
    ("tshift_tvar_all",
     "(Abs (All (Top) (Arr (TVar 0) (TVar 0))) (TApp (TAbs (Top) (TApp (TAbs (Arr (TVar 0) (TVar 0)) (Abs (All (Top) (Arr (TVar 0) (Arr (TVar 0) (TVar 0)))) (Abs (All (Top) (Arr (TVar 0) (TVar 0))) (Var 2)))) (Arr (TVar 0) (TVar 0)))) (Top)))"),
    ("tshift_tvar_no_incr",
     "(TAbs (Top) (Abs (TVar 0) (TApp (TAbs (Arr (TVar 0) (TVar 0)) (Var 0)) (Arr (TVar 0) (TVar 0)))))"),
    ("tshift_all_no_incr",
     "(TApp (App (Abs (All (Top) (Arr (TVar 0) (TVar 0))) (TAbs (Top) (Var 0))) (TAbs (Top) (Abs (TVar 0) (Var 0)))) (Top))"),
    ("shift_var_all",
     "(App (TApp (App (Abs (All (Top) (Arr (TVar 0) (TVar 0))) (TAbs (All (Top) (Arr (TVar 0) (TVar 0))) (Abs (All (Top) (All (Top) (Arr (TVar 0) (TVar 0)))) (Var 1)))) (TAbs (Top) (Abs (TVar 0) (Var 0)))) (All (Top) (Arr (TVar 0) (TVar 0)))) (TAbs (Top) (TAbs (Top) (Abs (TVar 0) (Var 0)))))"),
    ("shift_var_no_incr",
     "(App (Abs (All (Top) (Arr (TVar 0) (TVar 0))) (Abs (All (Top) (Arr (Arr (TVar 0) (TVar 0)) (All (Arr (TVar 0) (TVar 0)) (Arr (TVar 1) (TVar 1))))) (App (Abs (All (Top) (Arr (TVar 0) (TVar 0))) (Abs (Arr (All (Top) (Arr (TVar 0) (TVar 0))) (All (All (Top) (Arr (TVar 0) (TVar 0))) (Arr (TVar 0) (TVar 0)))) (Var 1))) (Var 1)))) (TApp (TApp (TApp (TAbs (All (Top) (Arr (TVar 0) (TVar 0))) (TAbs (Top) (TAbs (Top) (TAbs (TVar 0) (Abs (TVar 0) (Var 0)))))) (All (Top) (Arr (TVar 0) (TVar 0)))) (Top)) (Top)))"),
    ("shift_abs_no_incr",
     "(TAbs (Top) (TApp (App (App (Abs (Arr (TVar 0) (TVar 0)) (Abs (All (Arr (TVar 0) (TVar 0)) (Arr (TVar 0) (TVar 0))) (TAbs (All (Top) (Arr (TVar 0) (TVar 0))) (Abs (TVar 1) (Abs (TVar 1) (TAbs (Arr (TVar 1) (TVar 1)) (Var 3))))))) (Abs (TVar 0) (Var 0))) (TApp (TAbs (Arr (TVar 0) (TVar 0)) (TAbs (Arr (TVar 1) (TVar 1)) (Abs (TVar 0) (Var 0)))) (Arr (TVar 0) (TVar 0)))) (All (Top) (Arr (TVar 0) (TVar 0)))))"),
    ("shift_typ_tabs_no_incr",
     "(App (App (App (TApp (TAbs (All (Top) (Arr (TVar 0) (TVar 0))) (Abs (All (All (Top) (Arr (TVar 0) (TVar 0))) (Arr (TVar 0) (TVar 0))) (Abs (Arr (All (All (Top) (Arr (TVar 0) (TVar 0))) (Arr (TVar 0) (TVar 0))) (All (Top) (Arr (TVar 0) (TVar 0)))) (Abs (All (Top) (Arr (TVar 0) (TVar 0))) (Var 0))))) (All (Top) (Arr (TVar 0) (TVar 0)))) (TApp (TAbs (All (Top) (Arr (TVar 0) (TVar 0))) (TAbs (All (Top) (Arr (TVar 0) (TVar 0))) (Abs (TVar 0) (Var 0)))) (All (Top) (Arr (TVar 0) (TVar 0))))) (TApp (App (Abs (All (Top) (Arr (TVar 0) (TVar 0))) (TAbs (Top) (Abs (All (All (TVar 0) (Arr (TVar 0) (TVar 0))) (Arr (TVar 0) (TVar 0))) (Var 1)))) (TAbs (Top) (Abs (TVar 0) (Var 0)))) (Top))) (TApp (TApp (TApp (TAbs (Top) (TAbs (TVar 0) (TAbs (All (TVar 0) (Arr (TVar 0) (TVar 0))) (TAbs (TVar 1) (Abs (TVar 0) (Var 0)))))) (Top)) (Top)) (All (Top) (Arr (TVar 0) (TVar 0)))))"),
    ("tsubst_tvar_flip",
     "(TApp (TAbs (Top) (TAbs (Top) (TAbs (TVar 0) (TAbs (Arr (Arr (All (Top) (Arr (TVar 0) (TVar 0))) (All (Top) (Arr (TVar 0) (TVar 0)))) (All (Arr (All (Top) (Arr (TVar 0) (TVar 0))) (All (Top) (Arr (TVar 0) (TVar 0)))) (All (TVar 1) (Arr (TVar 1) (TVar 1))))) (TAbs (All (Top) (All (Top) (Arr (TVar 2) (TVar 2)))) (TAbs (All (Top) (Arr (TVar 2) (TVar 2))) (TAbs (Top) (Abs (TVar 1) (Var 0))))))))) (Top))"),
    ("tsubst_tvar_no_shift",
     "(TAbs (Arr (All (Top) (Arr (TVar 0) (TVar 0))) (All (Top) (All (Arr (TVar 0) (TVar 0)) (Arr (TVar 0) (TVar 0))))) (TApp (TAbs (Arr (Arr (TVar 0) (Arr (TVar 0) (TVar 0))) (All (Top) (Arr (TVar 0) (TVar 0)))) (TAbs (All (Top) (All (Top) (Arr (TVar 0) (TVar 0)))) (Abs (All (Arr (TVar 0) (TVar 0)) (Arr (TVar 0) (TVar 0))) (Abs (Arr (TVar 2) (TVar 2)) (Abs (TVar 2) (Var 0)))))) (Arr (Arr (TVar 0) (Arr (TVar 0) (TVar 0))) (All (Top) (Arr (TVar 0) (TVar 0))))))"),
    ("tsubst_tvar_over_shift",
     "(TApp (TAbs (Top) (TAbs (All (All (Top) (Arr (TVar 0) (TVar 0))) (All (Top) (All (Top) (Arr (TVar 0) (TVar 0))))) (Abs (Arr (TVar 0) (All (Top) (Arr (TVar 0) (TVar 0)))) (TAbs (Arr (TVar 0) (Arr (TVar 0) (TVar 0))) (Abs (TVar 1) (Var 0)))))) (Top))"),
    ("tsubst_all_no_tshift",
     "(TApp (TAbs (Top) (TAbs (All (Top) (All (All (Top) (Arr (TVar 0) (TVar 0))) (All (Top) (Arr (TVar 2) (TVar 2))))) (TApp (TAbs (TVar 0) (TAbs (All (Top) (Arr (TVar 1) (Arr (TVar 2) (TVar 2)))) (Abs (TVar 1) (Var 0)))) (TVar 0)))) (Top))"),
    ("subst_var_flip",
     "(App (Abs (All (Top) (Arr (TVar 0) (TVar 0))) (App (TApp (TAbs (Top) (Abs (All (Top) (Arr (TVar 0) (TVar 0))) (TAbs (Top) (Abs (TVar 0) (Var 0))))) (Top)) (Var 0))) (TApp (TAbs (Top) (TAbs (TVar 0) (Abs (TVar 0) (Var 0)))) (Top)))"),
    ("subst_var_no_decr",
     "(TAbs (Top) (Abs (TVar 0) (App (Abs (All (Arr (TVar 0) (TVar 0)) (Arr (TVar 1) (TVar 1))) (Var 1)) (TAbs (Arr (TVar 0) (TVar 0)) (Abs (TVar 1) (Var 1))))))"),
    ("subst_abs_no_shift",
     "(TAbs (Arr (Arr (Arr (All (Top) (Arr (TVar 0) (TVar 0))) (All (Top) (Arr (TVar 0) (TVar 0)))) (All (Top) (Arr (TVar 0) (TVar 0)))) (Arr (All (Top) (Arr (TVar 0) (TVar 0))) (Arr (All (Top) (Arr (TVar 0) (TVar 0))) (All (Top) (Arr (TVar 0) (TVar 0)))))) (Abs (Arr (TVar 0) (TVar 0)) (TApp (App (Abs (Arr (TVar 0) (TVar 0)) (TAbs (Arr (TVar 0) (Arr (TVar 0) (TVar 0))) (Abs (TVar 0) (Var 1)))) (Var 0)) (Arr (TVar 0) (Arr (TVar 0) (TVar 0))))))"),
    ("subst_abs_no_incr",
     "(TApp (App (TApp (TApp (TAbs (Top) (TAbs (TVar 0) (Abs (All (TVar 0) (Arr (TVar 0) (TVar 0))) (TAbs (Arr (Arr (All (Top) (Arr (TVar 0) (TVar 0))) (Arr (All (Top) (Arr (TVar 0) (TVar 0))) (All (Top) (Arr (TVar 0) (TVar 0))))) (Arr (Arr (All (Top) (Arr (TVar 0) (TVar 0))) (All (Top) (Arr (TVar 0) (TVar 0)))) (All (Top) (Arr (TVar 0) (TVar 0))))) (TAbs (Top) (Abs (TVar 0) (Var 0))))))) (Top)) (Top)) (App (Abs (All (Top) (Arr (TVar 0) (TVar 0))) (TAbs (Top) (Abs (TVar 0) (Var 0)))) (TAbs (Top) (Abs (TVar 0) (Var 0))))) (Arr (Arr (All (Top) (Arr (TVar 0) (TVar 0))) (Arr (All (Top) (Arr (TVar 0) (TVar 0))) (All (Top) (Arr (TVar 0) (TVar 0))))) (Arr (Arr (All (Top) (Arr (TVar 0) (TVar 0))) (All (Top) (Arr (TVar 0) (TVar 0)))) (All (Top) (Arr (TVar 0) (TVar 0))))))"),
    ("subst_tabs_no_shift",
     "(TAbs (All (Top) (Arr (TVar 0) (TVar 0))) (App (Abs (Arr (TVar 0) (TVar 0)) (Abs (Arr (TVar 0) (Arr (Arr (TVar 0) (TVar 0)) (Arr (TVar 0) (TVar 0)))) (TAbs (All (Arr (TVar 0) (TVar 0)) (Arr (TVar 1) (TVar 1))) (TAbs (Top) (Var 1))))) (Abs (TVar 0) (Var 0))))"),
    ("subst_typ_tabs_no_incr",
     "(TApp (TApp (TApp (TAbs (Top) (TAbs (All (TVar 0) (Arr (TVar 0) (Arr (TVar 0) (TVar 0)))) (TAbs (Top) (TAbs (All (All (TVar 0) (All (TVar 1) (Arr (TVar 0) (TVar 0)))) (All (Top) (All (Arr (TVar 0) (TVar 0)) (Arr (TVar 0) (TVar 0))))) (Abs (TVar 0) (Var 0)))))) (Top)) (All (Top) (Arr (TVar 0) (Arr (TVar 0) (TVar 0))))) (Top))"),
    ("subst_typ_tabs_no_shift",
     "(TAbs (Top) (TApp (TApp (TApp (TAbs (Arr (Arr (TVar 0) (TVar 0)) (Arr (TVar 0) (TVar 0))) (TAbs (TVar 0) (TAbs (Arr (TVar 1) (All (Arr (TVar 2) (TVar 2)) (Arr (TVar 3) (TVar 3)))) (Abs (Arr (TVar 3) (Arr (TVar 3) (Arr (TVar 3) (TVar 3)))) (Abs (All (Top) (Arr (TVar 0) (TVar 0))) (TAbs (Arr (TVar 3) (TVar 3)) (Abs (TVar 0) (Var 0)))))))) (Arr (Arr (TVar 0) (TVar 0)) (Arr (TVar 0) (TVar 0)))) (Arr (Arr (TVar 0) (TVar 0)) (Arr (TVar 0) (TVar 0)))) (Arr (Arr (Arr (TVar 0) (TVar 0)) (Arr (TVar 0) (TVar 0))) (All (Arr (TVar 0) (TVar 0)) (Arr (TVar 1) (TVar 1))))))"),
]

let cleanWitnesses: [Witness] = mutantWitnesses.flatMap { (m, i) in
    [Witness(m, "SinglePreserve", i), Witness(m, "MultiPreserve", i)]
}
