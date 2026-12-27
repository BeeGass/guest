#!/usr/bin/env bash
# Repeat every check that the design rests on: the models in TLA+ and the proofs in Lean.
#
# A model has to hold with all its rules. Without any one of them, one of its claims has to break.
# And the case that it is about has to come up at all. A proof may have no gap and no axioms of its
# own.
#
# Usage: tools/check.sh [--record] [how many at a time, 2 by default]
#   --record   also write what came out to results/checks.tsv, from which the figures are drawn
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

# One line for people and one for the table.
# $1: ok or FAIL. $2: kind. $3: part. $4: what was checked. $5: what came out. $6: claim. $7: steps.
# $8: states.
say() {
  local text=$5
  [[ $5 != breaks ]] || text="$6 breaks after $7 steps"
  [[ $5 != holds ]] || text="holds in $8 states"
  printf '%-5s %-14s %-26s %s\n' "$1" "$3" "$([[ $2 != rule ]] || echo "without ")$4" "$text"
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$2" "$3" "$4" "$5" "$6" "$7" "$8" >>"$OUT/$NUMBER"
}

# $1: the settings. $2: "all rules", "the case comes up", or the rule to switch off.
model() {
  local settings=$1 what=$2 kind=rule expected=breaks code=0 result=FAIL
  local module found claim=- steps=- states=- scratch
  # One worker finds the shortest way to a broken claim. With a fixed hash function (-fp), and with
  # claims about the end looked at only at the end (-lncheck), it is the same on every machine.
  local options=(-workers 1 -fp 0 -lncheck final)
  module=$(basename "$settings" .cfg) && module=${module%%-*}
  scratch=$(mktemp -d "$OUT/scratch.XXXXXX")
  cp "models/$module.tla" "$scratch/"
  case $what in
    "all rules")
      kind=model expected=holds options=(-workers 2)
      cp "$settings" "$scratch/$module.cfg"
      ;;
    "the case comes up")
      kind="case"
      { sed '/^INVARIANT/d; /^PROPERT/d' "$settings" && echo "INVARIANT NeverSeen"; } \
        >"$scratch/$module.cfg"
      ;;
    *) sed "s/^  $what = TRUE\$/  $what = FALSE/" "$settings" >"$scratch/$module.cfg" ;;
  esac
  # TLC 1.7.4 extracts standard modules by name. A second process can truncate one mid-read.
  mkdir "$scratch/tmp"
  (
    cd "$scratch" || exit 1
    JAVA_TOOL_OPTIONS='-Xmx1500m -Djava.io.tmpdir=./tmp' nice -n 15 \
      tlc "${options[@]}" -deadlock "$module.tla"
  ) >"$scratch/out" 2>&1 || code=$?
  case $code in
    0)
      found=holds
      states=$(sed -nE 's/.* ([0-9]+) distinct states found, 0 .*/\1/p' "$scratch/out" | tail -1)
      ;;
    12 | 13)
      found=breaks
      steps=$(($(sed -n '/^State [0-9]*: </p' "$scratch/out" | wc -l) - 1))
      claim=$(sed -nE 's/^Error: .* ([A-Za-z]+) (is|was) violated.*/\1/p' "$scratch/out" | head -1)
      # Which claim about the end it was, tlc does not say.
      [[ -n $claim ]] || claim=$(sed -n 's/^PROPERTIES //p' "$settings" | sed 's/ / or /g')
      ;;
    *) found="error $code: $(sed -n '/rror/p' "$scratch/out" | head -1)" ;;
  esac
  [[ $found != "$expected" ]] || result=ok
  say "$result" "$kind" "$(basename "$settings" .cfg)" "$what" "$found" "$claim" "$steps" "$states"
  [[ $result == ok ]]
}

# $1: the file with the proofs. Each of them says at its end which axioms it needs.
proof() {
  local all=ok out result line name usual='^(propext|(Classical\.)?choice|Quot\.sound)$' others
  out=$(nice -n 15 lean "$1" 2>&1) || all=FAIL
  while IFS= read -r line; do
    result=ok
    case $line in
      *"does not depend on any axioms") ;;
      *"depends on axioms: "*)
        others=$(tr ',' '\n' <<<"${line#*[}" | tr -d '] ' | sed -E "/$usual/d")
        [[ -z $others ]] || result=FAIL
        ;;
      *) result=FAIL ;;
    esac
    [[ $result == ok ]] || all=FAIL
    name=${line#\'}
    say "$result" proof "$(basename "$1" .lean)" "${name%%\'*}" proven - - -
  done <<<"$out"
  [[ $all == ok ]]
}

if [[ ${1:-} == --one ]]; then
  NUMBER=$2
  case $3 in *.lean) proof "$3" ;; *) model "$3" "$4" ;; esac
  exit
fi

record=
[[ ${1:-} != --record ]] || { record=yes && shift; }
OUT=$(mktemp -d) && export OUT
trap 'rm -rf "$OUT"' EXIT

# The first use of lean downloads the version in lean-toolchain, and that has to happen only once.
lean --version >/dev/null

# Every check has a number, so that the table has the same order each time.
number=100
job() { printf '%s\0' "$((number++))" "$1" "$2"; }
{
  # The long ones first, so that nothing has to wait for them at the end.
  for settings in models/*.cfg; do job "$settings" "all rules"; done
  for file in proofs/*.lean; do job "$file" ""; done
  for settings in models/*.cfg; do
    while IFS= read -r rule; do job "$settings" "$rule"; done \
      < <(sed '1,/^\\\* Rules/d; s/^ *\([A-Za-z]*\) = TRUE$/\1/' "$settings")
    [[ $settings == *-* ]] || job "$settings" "the case comes up"
  done
} | xargs -0 -n 3 -P "${1:-2}" "$PWD/tools/check.sh" --one

if [[ -n $record ]]; then
  {
    printf 'kind\tpart\tchecked\tresult\tclaim\tsteps\tstates\n'
    cat "$OUT"/[0-9]*
  } >results/checks.tsv
fi
echo "All of it holds."
