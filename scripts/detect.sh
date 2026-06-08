#!/bin/bash
# Reproduce the mutant-detection result using ETNA's source-swap model: for each
# mutant, activate the marauder variant, rebuild, and run a property that should
# catch it. Prints (mutant/property -> status, counterexample).
#   ./scripts/detect.sh [duration_seconds]   (default 8)
#
# Requires the `etna` CLI (wraps marauder) and the patched toolchain. The
# workload's marauder.toml registers Swift as a custom language so `etna
# mutation set` can find the variants. All 18 Fsub mutants are caught by
# SinglePreserve (preservation already breaks after a single bad step).
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DUR="${1:-8}"
export MARAUDER_CONFIG="${MARAUDER_CONFIG:-$ROOT/marauder.toml}"

reset() { etna mutation reset -p "$ROOT" >/dev/null 2>&1 || true; }
build() { "$ROOT/scripts/swift-toolchain.sh" build >/dev/null 2>&1; }
run()   { "$ROOT/scripts/run-fsub.sh" ptk "$1" "$DUR" 2>/dev/null | tail -1; }
field() { echo "$1" | sed -E "s/.*\"$2\":(\"?[^\",]*\"?).*/\1/"; }

trap reset EXIT

echo "# clean baselines (a mutant is only *genuinely* detected where clean passes)"
reset; build
for prop in SinglePreserve MultiPreserve; do
  echo "clean / $prop -> $(field "$(run "$prop")" status)"
done

echo "# mutants (each: reset -> set -> rebuild -> solve)"
for mut in tshift_tvar_all tshift_tvar_no_incr tshift_all_no_incr \
           shift_var_all shift_var_no_incr shift_abs_no_incr \
           shift_typ_tabs_no_incr \
           tsubst_tvar_flip tsubst_tvar_no_shift tsubst_tvar_over_shift tsubst_all_no_tshift \
           subst_var_flip subst_var_no_decr subst_abs_no_shift subst_abs_no_incr subst_tabs_no_shift \
           subst_typ_tabs_no_incr subst_typ_tabs_no_shift; do
  reset; etna mutation set "$mut" -p "$ROOT" >/dev/null 2>&1; build
  line=$(run "SinglePreserve")
  echo "$mut / SinglePreserve -> $(field "$line" status)   cex=$(field "$line" counterexample)"
done
