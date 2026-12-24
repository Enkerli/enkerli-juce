#!/bin/bash
# Tests for tools/third-party: every piece the installers carry has a row in
# pieces.tsv, every notice file named exists, and make-notices writes a file
# that names each piece and, for a JUCE piece, JUCE's licences.
#   tools/tests/third-party.sh
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TP="$HERE/../third-party"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
fails=0
check() { if eval "$2"; then printf 'ok    %s\n' "$1"; else printf 'FAIL  %s\n' "$1"; fails=$((fails + 1)); fi; }

pieces="$("$HERE/../ci-builds" --list | tr -d '[]"' | tr ',' '\n' | sed 's/^ *//;s/ *$//' | sed '/^$/d')"
missing=""
while IFS= read -r p; do
  cut -f1 "$TP/pieces.tsv" | grep -qxF "$p" || missing="$missing $p"
done <<< "$pieces"
check "every installer piece is in pieces.tsv${missing:+ (missing:$missing)}" '[ -z "$missing" ]'

absent=""
for t in $(grep -v '^#' "$TP/components.tsv" | cut -f6) $(grep -v '^#' "$TP/texts/juce/INDEX.tsv" | cut -f5); do
  [ -f "$TP/texts/$t" ] || absent="$absent $t"
done
check "every notice file named exists${absent:+ (absent:$absent)}" '[ -z "$absent" ]'

"$TP/make-notices" "$T/all.txt" >/dev/null 2>"$T/err"
check "make-notices writes the whole suite's file" '[ -s "$T/all.txt" ]'
check "it names every piece" 'ok=1; while IFS= read -r p; do grep -q "^$p: own code" "$T/all.txt" || ok=0; done <<< "$pieces"; [ $ok = 1 ]'
"$TP/make-notices" "$T/vane.txt" Vane >/dev/null
check "a JUCE piece carries JUCE's terms and the AGPL text" 'grep -q "Raw Material Software" "$T/vane.txt" && grep -q "GNU AFFERO GENERAL PUBLIC LICENSE" "$T/vane.txt"'
"$TP/make-notices" "$T/flue.txt" Flue >/dev/null
check "Flue carries the GPL text" 'grep -q "^GNU GENERAL PUBLIC LICENSE V3" "$T/flue.txt"'
"$TP/make-notices" "$T/twirl.txt" Twirl >/dev/null
check "a DPF piece carries DPF and no JUCE" 'grep -q "DISTRHO" "$T/twirl.txt" && ! grep -q "Raw Material Software" "$T/twirl.txt"'
"$TP/make-notices" "$T/case.txt" "vane-fx" takeplayer >/dev/null
check "names match without regard to case or spaces" 'grep -q "^Vane FX: own code" "$T/case.txt" && grep -q "^TakePlayer: own code" "$T/case.txt"'
"$TP/make-notices" "$T/x.txt" Nope >/dev/null 2>"$T/warn"
check "an unknown piece is listed with a warning, not dropped" 'grep -q "^Nope: " "$T/x.txt" && grep -q "not in pieces.tsv" "$T/warn"'

printf 'Enkerli/Flue  Flue-Linux  run 1, abc1234, 2026-12-24, main\n' > "$T/S.txt"
"$TP/make-notices" --sources "$T/S.txt" "$T/src.txt" Flue >/dev/null
check "--sources lists the commit each build came from" 'grep -q "abc1234" "$T/src.txt"'
check "a JUCE build says it uses JUCE under the AGPLv3" 'grep -q "These builds use JUCE under the" "$T/vane.txt"'
check "a DPF piece's file carries no AGPL text" '! grep -q "GNU AFFERO GENERAL PUBLIC LICENSE" "$T/flue.txt"'
: > "$T/empty.txt"
"$TP/make-notices" --sources "$T/empty.txt" "$T/nosrc.txt" Twirl >/dev/null
check "with no build records it points to the published ones" 'grep -q "mtilt.ca/downloads/" "$T/nosrc.txt"'
[ "$fails" = 0 ] && echo "all third-party tests pass" || { echo "$fails failed"; exit 1; }
