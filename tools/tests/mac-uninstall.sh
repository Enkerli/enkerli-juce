#!/bin/bash
# Tests for tools/mac-uninstall that run anywhere (Linux too): fake bundles in
# a fake home and a fake root (MTILT_ROOT), a folder as the Trash (MTILT_TRASH).
#   tools/tests/mac-uninstall.sh
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
U="$HERE/../mac-uninstall"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
fails=0
ok() { printf 'ok    %s\n' "$1"; }
bad() { printf 'FAIL  %s\n' "$1"; fails=$((fails + 1)); }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }

bundle() {   # path id version mtime(YYYYmmddHHMM)
  mkdir -p "$1/Contents/MacOS"
  cat > "$1/Contents/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
	<key>CFBundleIdentifier</key>
	<string>$2</string>
	<key>CFBundleShortVersionString</key>
	<string>$3</string>
</dict></plist>
PL
  printf 'bin' > "$1/Contents/MacOS/$(basename "${1%.*}")"
  touch -t "$4" "$1/Contents/MacOS/$(basename "${1%.*}")"
}
setup() {
  rm -rf "$T/home" "$T/root" "$T/trash"
  H="$T/home" R="$T/root"
  # Consort: VST3 in both places, the system one newer by version.
  bundle "$H/Library/Audio/Plug-Ins/VST3/Consort.vst3" com.enkerli.consort 1.2.0 202612100000
  bundle "$R/Library/Audio/Plug-Ins/VST3/Consort.vst3" com.enkerli.consort 1.10.0 202612010000
  # Flue: AU in both places, same version, the home one built later.
  bundle "$H/Library/Audio/Plug-Ins/Components/Flue.component" com.enkerli.flue 1.0.0 202612190000
  bundle "$R/Library/Audio/Plug-Ins/Components/Flue.component" com.enkerli.flue 1.0.0 202612050000
  # Flue app only for everyone; someone else's plug-in in both.
  bundle "$R/Applications/Flue.app" com.enkerli.flue.app 1.0.0 202612050000
  bundle "$H/Library/Audio/Plug-Ins/VST3/Other.vst3" com.example.other 9.0 202612200000
  bundle "$R/Library/Audio/Plug-Ins/VST3/Other.vst3" com.example.other 1.0 202601010000
}
run() { HOME="$T/home" MTILT_ROOT="$T/root" MTILT_TRASH="$T/trash" "$U" "$@"; }

setup
out="$(run --list)"
check "list names both places" 'grep -q "Consort  *for you only" <<< "$out" && grep -q "Consort  *for everyone" <<< "$out"'
check "list flags duplicates" 'grep -q "Installed twice" <<< "$out" && grep -q "Consort VST3" <<< "$out" && grep -q "Flue AU" <<< "$out"'
check "list ignores other vendors" '! grep -q Other <<< "$out"'
tsv="$(run --tsv)"
check "tsv: higher version kept (1.10.0 over 1.2.0)" 'awk -F"\t" "\$1==\"Consort\" && \$8==1 {print \$3}" <<< "$tsv" | grep -qx system'
check "tsv: same version, later build kept" 'awk -F"\t" "\$1==\"Flue\" && \$2==\"AU\" && \$8==1 {print \$3}" <<< "$tsv" | grep -qx home'
check "tsv: single copy kept, count 1" 'awk -F"\t" "\$2==\"app\" {print \$8 \$9}" <<< "$tsv" | grep -qx 11'

out="$(run --duplicates --dry-run)"
check "dry run moves nothing" '[ ! -d "$T/trash" ] && [ -d "$T/home/Library/Audio/Plug-Ins/VST3/Consort.vst3" ]'
check "dry run names the older copies" 'grep -q "would move $T/home/Library/Audio/Plug-Ins/VST3/Consort.vst3" <<< "$out" && grep -q "would move $T/root/Library/Audio/Plug-Ins/Components/Flue.component" <<< "$out"'

run --duplicates --yes > /dev/null
check "duplicates: older Consort VST3 gone, newer stays" '[ ! -e "$T/home/Library/Audio/Plug-Ins/VST3/Consort.vst3" ] && [ -d "$T/root/Library/Audio/Plug-Ins/VST3/Consort.vst3" ]'
check "duplicates: older Flue AU gone, newer stays" '[ ! -e "$T/root/Library/Audio/Plug-Ins/Components/Flue.component" ] && [ -d "$T/home/Library/Audio/Plug-Ins/Components/Flue.component" ]'
check "duplicates: single copies and others untouched" '[ -d "$T/root/Applications/Flue.app" ] && [ -d "$T/home/Library/Audio/Plug-Ins/VST3/Other.vst3" ] && [ -d "$T/root/Library/Audio/Plug-Ins/VST3/Other.vst3" ]'
check "duplicates: moved into the Trash" '[ -d "$T/trash/Consort.vst3" ] && [ -d "$T/trash/Flue.component" ]'
check "nothing left to clean" 'run --duplicates --yes | grep -q "No piece is installed twice"'

setup
run --duplicates --keep home --yes > /dev/null
check "keep home: home copies stay even when older" '[ -d "$T/home/Library/Audio/Plug-Ins/VST3/Consort.vst3" ] && [ ! -e "$T/root/Library/Audio/Plug-Ins/VST3/Consort.vst3" ] && [ ! -e "$T/root/Library/Audio/Plug-Ins/Components/Flue.component" ]'

setup
run --where system --yes flue > /dev/null
check "where system: only everyone's Flue goes" '[ ! -e "$T/root/Library/Audio/Plug-Ins/Components/Flue.component" ] && [ ! -e "$T/root/Applications/Flue.app" ] && [ -d "$T/home/Library/Audio/Plug-Ins/Components/Flue.component" ]'

setup
run --yes consort > /dev/null
check "by name: both places" '[ ! -e "$T/home/Library/Audio/Plug-Ins/VST3/Consort.vst3" ] && [ ! -e "$T/root/Library/Audio/Plug-Ins/VST3/Consort.vst3" ]'

setup
run --yes --path "$T/root/Applications/Flue.app" > /dev/null
check "by path: just that bundle" '[ ! -e "$T/root/Applications/Flue.app" ] && [ -d "$T/root/Library/Audio/Plug-Ins/Components/Flue.component" ]'
check "by path: refuses someone else's bundle" '! run --yes --path "$T/home/Library/Audio/Plug-Ins/VST3/Other.vst3" 2>/dev/null && [ -d "$T/home/Library/Audio/Plug-Ins/VST3/Other.vst3" ]'

setup
mkdir -p "$T/home/Library/Application Support/MTILT/Library" "$T/home/Music/MTILT/Takes" "$T/root/Applications/MTILT Suite"
run --yes --all > /dev/null
check "all: library stays" '[ -d "$T/home/Library/Application Support/MTILT/Library" ] && [ -d "$T/root/Applications/MTILT Suite" ]'
run --yes --everything > /dev/null
check "everything: library and uninstaller go" '[ ! -e "$T/home/Library/Application Support/MTILT/Library" ] && [ ! -e "$T/root/Applications/MTILT Suite" ]'

# Gathering: Vane split (plug-ins mine, app everyone's, an older VST3 everyone's too).
setup
bundle "$T/home/Library/Audio/Plug-Ins/Components/Vane.component" com.enkerli.vane 0.1.1 202612190000
bundle "$T/home/Library/Audio/Plug-Ins/VST3/Vane.vst3" com.enkerli.vane 0.1.1 202612190000
bundle "$T/root/Library/Audio/Plug-Ins/VST3/Vane.vst3" com.enkerli.vane 0.1.1 202612010000
bundle "$T/root/Applications/Vane.app" com.enkerli.vane.app 0.1.1 202612190000
out="$(run --list)"
check "list: split pieces named" 'grep -q "In both places" <<< "$out" && grep -qx "  Vane" <<< "$out"'
plan="$(run --gather home --tsv)"
check "gather plan: app copied home" 'grep -q "^copy	Vane	app	$T/root/Applications/Vane.app	$T/home/Applications/Vane.app$" <<< "$plan"'
check "gather plan: everyone's older VST3 to the Trash" 'grep -q "^trash	Vane	VST3	$T/root/Library/Audio/Plug-Ins/VST3/Vane.vst3$" <<< "$plan"'
run --gather home --dry-run > /dev/null
check "gather dry run: nothing moved" '[ -d "$T/root/Applications/Vane.app" ] && [ ! -e "$T/home/Applications/Vane.app" ]'
run --gather home --yes vane > /dev/null
check "gather home: Vane all mine" '[ -d "$T/home/Applications/Vane.app" ] && [ ! -e "$T/root/Applications/Vane.app" ] && [ ! -e "$T/root/Library/Audio/Plug-Ins/VST3/Vane.vst3" ] && [ -d "$T/home/Library/Audio/Plug-Ins/VST3/Vane.vst3" ]'
check "gather home: copy keeps the date" '[ "$(HOME="$T/home" MTILT_ROOT="$T/root" "$U" --tsv | awk -F"\t" "\$1==\"Vane\" && \$2==\"app\" {print \$7}")" = 2026-12-19 ]'
check "gather by name: Flue left alone" '[ -d "$T/root/Applications/Flue.app" ]'
run --gather system --yes > /dev/null
check "gather system: everything everyone's" '[ -z "$(ls -A "$T/home/Library/Audio/Plug-Ins/VST3" | grep -v Other)" ] && [ -d "$T/root/Library/Audio/Plug-Ins/VST3/Consort.vst3" ] && [ -d "$T/root/Applications/Vane.app" ] && [ -d "$T/root/Library/Audio/Plug-Ins/Components/Vane.component" ]'
check "gather system: the newer copy won (Flue AU from home, built later)" '[ "$(HOME="$T/home" MTILT_ROOT="$T/root" "$U" --tsv | awk -F"\t" "\$1==\"Flue\" && \$2==\"AU\" {print \$7}")" = 2026-12-19 ]'
check "gather: nothing left to do" 'run --gather system --yes | grep -q "Nothing to gather"'

# Strays: a test build, an old name, a retired name; Frankensax is a piece.
setup
bundle "$T/home/Library/Audio/Plug-Ins/Components/Vane Test NoMidiOut.component" com.enkerli.vanetest 0.1.0 202612010000
bundle "$T/home/Library/Audio/Plug-Ins/VST3/ProgGeny.vst3" com.enkerli.proggeny 0.1.0 202612010000
bundle "$T/root/Library/Audio/Plug-Ins/VST3/Consort Next.vst3" com.enkerli.consortnext 0.1.0 202612010000
bundle "$T/home/Library/Audio/Plug-Ins/VST3/Frankensax.vst3" com.enkerli.frankensax 0.1.1 202612010000
out="$(run --list)"
check "list: strays named with what they are" 'grep -q "Vane Test NoMidiOut  *a test build" <<< "$out" && grep -q "ProgGeny  *not one of" <<< "$out" && grep -q "Consort Next  *a name the suite no longer ships" <<< "$out"'
check "list: Frankensax is a piece" '! grep -q "Frankensax  *not" <<< "$out"'
printf 'tests\n' | run --strays > /dev/null
check "strays, tests only: the test build goes, the rest stays" '[ ! -e "$T/home/Library/Audio/Plug-Ins/Components/Vane Test NoMidiOut.component" ] && [ -d "$T/home/Library/Audio/Plug-Ins/VST3/ProgGeny.vst3" ]'
printf 'proggeny\n' | run --strays > /dev/null
check "strays by name" '[ ! -e "$T/home/Library/Audio/Plug-Ins/VST3/ProgGeny.vst3" ] && [ -d "$T/root/Library/Audio/Plug-Ins/VST3/Consort Next.vst3" ]'
run --strays --yes > /dev/null
check "strays --yes: all of them, pieces untouched" '[ ! -e "$T/root/Library/Audio/Plug-Ins/VST3/Consort Next.vst3" ] && [ -d "$T/home/Library/Audio/Plug-Ins/VST3/Frankensax.vst3" ] && [ -d "$T/home/Library/Audio/Plug-Ins/VST3/Consort.vst3" ]'
check "nothing says Logic" '! grep -q Logic "$U"'

# The known pieces cover everything CI builds for the Mac.
if [ -x "$HERE/../ci-builds" ] && command -v jq >/dev/null; then
  missing=""
  while IFS= read -r p; do grep -q "\"$p\"" "$U" || missing="$missing $p"; done < <("$HERE/../ci-builds" --list --platform mac | jq -r '.[]')
  check "KNOWN lists every piece in ci-builds${missing:+ (missing:$missing)}" '[ -z "$missing" ]'
fi

check "bad --where refused" '! run --where nowhere --list 2>/dev/null'
check "--keep needs --duplicates" '! run --keep home --all 2>/dev/null'

[ "$fails" = 0 ] && printf 'all passed\n' || { printf '%d failed\n' "$fails"; exit 1; }
