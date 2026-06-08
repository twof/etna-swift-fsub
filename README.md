# etna-swift-fsub

A **System F-sub (Fsub / POPLmark) workload for
[ETNA](https://github.com/alpaylan/etna-cli)**, implemented in **Swift** with
**[PropertyTestingKit](https://github.com/doordash-oss/PropertyTestingKit)**
(PTK) as a **coverage-guided** testing strategy.

It is a faithful port of ETNA's reference Fsub workload (the hand-written Coq in
[`jwshii/etna`](https://github.com/jwshii/etna), mirrored by
[etna-haskell-fsub](https://github.com/alpaylan/etna-haskell-fsub)): the same De
Bruijn `Term`/`Typ`, the same `tshift`/`shift`/`tsubst`/`subst` machinery, the
same type inference + subtyping, the same 2 preservation properties, and the
same 18 mutants. The novelty is the **strategy**: PTK drives the search with
**edge-coverage feedback** over a **bespoke well-typed term generator** — the
coverage-guided analog of QuickChick's `FuzzChick`.

This is the fourth Swift/PTK ETNA workload, after
[etna-swift-bst](https://github.com/twof/etna-swift-bst),
[etna-swift-rbt](https://github.com/twof/etna-swift-rbt), and
[etna-swift-stlc](https://github.com/twof/etna-swift-stlc). Fsub is STLC plus a
top type, **bounded type-polymorphism**, and **subtyping** — so the bugs live in
two intertwined substitution machineries (over term variables *and* type
variables), and the property is still **type preservation**: a well-typed term
stays well-typed under reduction.

## The workload

- **Terms** `Term = Var Int | Abs Typ Term | App Term Term | TAbs Typ Term | TApp Term Typ`
  over **types** `Typ = Top | TVar Int | Arr Typ Typ | All Typ Typ`, De Bruijn-indexed.
- **Machinery**: `getTyp` (type inference), `subCheck` (subtyping), `promoteTVar`
  (bound promotion), `tshift`/`shift`/`shiftTyp`, `tsubst`/`subst`/`substTyp`,
  `pstep` (parallel one-step reduction), `multistep`.
- **Properties** (`Bool?` — `nil` discards an ill-typed input):
  - `SinglePreserve` — `pstep` preserves the type.
  - `MultiPreserve` — up to 40 `pstep`s preserve the type.
- **18 mutants**, all in the shifting/substitution machinery: 3 in `tshift`, 3 in
  `shift`, 1 in `shiftTyp`, 4 in `tsubst`, 5 in `subst`, 2 in `substTyp`.

Type preservation is a *theorem* for the clean calculus, so every well-typed
term evaluates to `Some true` on the clean implementation and becomes a
counterexample only once a mutant is active.

### Differential validation against the Haskell reference

Preservation passing on clean is necessary but not sufficient (a `getTyp` /
`tsubst` bug could hide). To validate the *implementation itself*, the
`fsub-diff` executable prints, per input term, the inferred type + the 40-step
normal form in canonical wire form. Running it and the matching `diff-oracle` bin
in [etna-haskell-fsub](https://github.com/alpaylan/etna-haskell-fsub) over a
shared corpus and diffing the output is a true differential oracle for `getTyp` /
`subCheck` / `tshift` / `shift` / `tsubst` / `subst` / `substTyp` / `pstep`:

```bash
.build/debug/fsub-diff < corpus.txt                       # this port
.../etna-haskell-fsub/.../diff-oracle < corpus.txt        # reference
```

Verified: **0 differences** on 2018 terms (18 witnesses + 2000 generated) for the
clean implementations, and — activating each mutant in *both* via marauder —
Swift-mutant output is **identical to Haskell-mutant output for all 18 mutants**
while differing from clean (the mutant bodies are faithful too).

### The generator is the crux

A *type-based* generator of arbitrary `Term`s is ill-typed almost always, so the
property would discard ~everything and catch nothing. `Sources/FSUBGen/` instead
ports ETNA's **bespoke** type-directed generator (`genExactTerm`): given a target
type and a context, it builds a term of *exactly* that type (introducing `Abs`/
`TAbs`, applying functions, instantiating polymorphic terms, and abstracting
candidate sub-types). It is kept **independent of the mutated machinery** — it
only manipulates the typing context and uses its own private clean `gtshift` — so
it keeps producing valid, well-typed inputs regardless of which mutant is active.
PTK then layers edge-coverage feedback on top.

## Layout

| Path | Role |
|---|---|
| `Sources/FSUB/` | System under test (`Term`/`Typ`, `getTyp`/`subCheck`, the shift/subst machinery), spec (2 properties), S-expr decoder, and the 18 mutants. No PTK dependency; `-sanitize-coverage` instrumented. |
| `Sources/FSUBGen/` | PTK-backed bespoke well-typed term generator + the coverage-guided `solve(...)` and `sample(...)` strategy. |
| `Sources/Solve/` | The `fsub` executable (ETNA `solve`). Target dir is `Solve`, not `fsub`, to avoid a case-insensitive-filesystem clash with `FSUB`. |
| `Sources/fsub-sampler/` | The `fsub-sampler` executable (ETNA `sample`). |
| `Sources/fsub-diff/` | Differential-oracle helper (term → type + normal form) for cross-checking against the Haskell reference. |
| `Tests/FSUBTests/` | Oracle (well-typed terms preserve on clean) + generator well-typedness invariant + the 18 harvested witnesses validated on clean. |
| `etna.toml`, `steps.json` | ETNA workload manifest (18 mutants × 2 properties = 36 tasks) + capability protocol. |
| `marauder.toml` | Registers Swift as a marauder custom language. |
| `scripts/` | Toolchain build wrapper + run wrappers + `detect.sh` repro. |

## Building & running

PTK requires the **patched Swift toolchain** (parameter packs) and **macOS 26**,
so build via the wrapper rather than system `swift`:

```bash
export BUILD_ROOT=/path/to/OpenSourceDev/build/Ninja-RelWithDebInfoAssert
./scripts/swift-toolchain.sh build      # builds fsub + fsub-sampler + fsub-diff
./scripts/swift-toolchain.sh test       # runs the oracle + generator + witness tests
```

`Package.swift` depends on PropertyTestingKit via the **relative path
`../PropertyTestingKit`**, so the PTK checkout must sit beside this workload.

```bash
# fsub <strategy> <property> [duration_seconds]   (strategy: "ptk")
./scripts/run-fsub.sh ptk SinglePreserve 10
```

## Mutants

Mutants are applied with ETNA's **marauder source-swap**: the active variant
lives inline in `Sources/FSUB/Lang.swift` as commented-out alternative bodies
(`/*| label */ … /*|| variant */ /*| … */ /* |*/`), and ETNA activates one +
recompiles per task. `marauder.toml` registers Swift as a custom language.

```bash
export MARAUDER_CONFIG="$PWD/marauder.toml"
./scripts/detect.sh 8     # all 18 mutants caught by SinglePreserve; clean passes
```

## Benchmark

Cross-engine sweep over the **36 tasks** (18 mutants × 2 properties), `timeout=10s`,
`trials=1`, run with ETNA against the **8 Haskell strategies** of the reference
workload ([etna-haskell-fsub](https://github.com/alpaylan/etna-haskell-fsub)).
Fsub has no Rust port, so the Haskell strategies are the cross-engine field.

| Strategy | Solved | Notes |
|---|---:|---|
| haskell / Correct (bespoke) | **36/36** | hand-written type-directed generator |
| **swift / ptk** | **36/36** | **coverage-guided + bespoke well-typed generator** |
| haskell / Lean (LeanCheck) | 36/36 | bounded enumeration |
| haskell / LeanRev | 34/36 | |
| haskell / Quick (QuickCheck) | 21/36 | random `Arbitrary` |
| haskell / Hedgehog | 9/36 | |
| haskell / Falsify | 0/36 | never generates a well-typed term in budget |
| haskell / Small (SmallCheck) | 0/36 | |
| haskell / SmallRev | 0/36 | |

Only three strategies solve **all 36** tasks: the reference's hand-written
bespoke generator, LeanCheck's bounded enumeration, and **swift / ptk**. On
wall-clock time swift / ptk is second only to the bespoke `Correct` generator
(22/36 tasks found in <0.1s), ahead of every other strategy that solves
comparably. The purely random / enumerative strategies (`Falsify`, `Small`,
`SmallRev`) solve **nothing**: a well-typed Fsub term — closed, with consistent
de Bruijn indices, well-bounded type variables, and subtyping-valid applications
— is far too rare to hit by chance, which is exactly why the bespoke
type-directed generator is the crux.

![time-to-find by strategy](figures/fsub_time.png)

![executions-to-find by strategy](figures/fsub_tests.png)

On **executions-to-find** (the runtime-independent metric), swift / ptk solves
all 36 with most bugs found in 10–1000 inputs — behind the bespoke `Correct`
generator (which front-loads 11 bugs in <10 inputs) but well ahead of the random
strategies. Caveat (as with the BST/RBT/STLC ports): swift / ptk is the only
coverage-guided strategy here and, like `Correct`, uses a bespoke valid-input
generator; the comparison isolates *search strategy over the same generator
family*, not generator quality.
