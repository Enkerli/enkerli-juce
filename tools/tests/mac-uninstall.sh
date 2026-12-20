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

check "bad --where refused" '! run --where nowhere --list 2>/dev/null'
check "--keep needs --duplicates" '! run --keep home --all 2>/dev/null'

[ "$fails" = 0 ] && printf 'all passed\n' || { printf '%d failed\n' "$fails"; exit 1; }
