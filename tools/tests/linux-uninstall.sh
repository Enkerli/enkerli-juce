#!/bin/bash
# Tests for tools/linux-uninstall with fake plug-ins in a fake home and a fake
# /usr (MTILT_ROOT), a folder as the Trash (MTILT_TRASH).
#   tools/tests/linux-uninstall.sh
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
U="$HERE/../linux-uninstall"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
fails=0
check() { if eval "$2"; then printf 'ok    %s\n' "$1"; else printf 'FAIL  %s\n' "$1"; fails=$((fails + 1)); fi; }
mk() {   # path maker stamp
  case "$1" in
    *.clap) mkdir -p "$(dirname "$1")"; printf 'clap %s' "$2" > "$1"; touch -t "$3" "$1" ;;
    *) mkdir -p "$1/bin"; printf 'so %s' "$2" > "$1/bin/x.so"; touch -t "$3" "$1/bin/x.so" ;;
  esac
}
setup() {
  rm -rf "$T/h" "$T/r" "$T/trash"; H="$T/h" R="$T/r"
  mk "$H/.clap/Flue.clap" Enkerli 202612190000
  mk "$R/usr/local/lib/clap/Flue.clap" Enkerli 202612010000
  mk "$H/.vst3/Consort.vst3" Enkerli 202612010000
  mk "$R/usr/lib/vst3/Consort.vst3" Enkerli 202612150000
  mk "$H/.clap/Other.clap" SomeoneElse 202612200000
  mkdir -p "$H/.local/lib/enkerli/vane-fx" "$H/.local/bin" "$H/.local/share/applications"
  printf 'x' > "$H/.local/lib/enkerli/vane-fx/Vane FX"; chmod +x "$H/.local/lib/enkerli/vane-fx/Vane FX"
  ln -s "$H/.local/lib/enkerli/vane-fx/Vane FX" "$H/.local/bin/vane-fx"
  touch "$H/.local/share/applications/com.enkerli.vane-fx.desktop"
}
run() { HOME="$T/h" MTILT_ROOT="$T/r" MTILT_TRASH="$T/trash" MTILT_NO_DPKG=1 "$U" "$@"; }

setup
out="$(run --list)"
check "list: all three places" 'grep -q "Flue  *for you " <<< "$out" && grep -q "Flue  *for everyone" <<< "$out" && grep -q "Consort  *with apt" <<< "$out"'
check "list: app named in its capitals" 'grep -q "Vane FX" <<< "$out"'
check "list: someone else's plug-in left out" '! grep -q Other <<< "$out"'
check "list: duplicates flagged" 'grep -q "more than once" <<< "$out"'
out="$(run --duplicates --dry-run)"
check "dry run: nothing moved" '[ -e "$T/h/.vst3/Consort.vst3" ] && [ ! -d "$T/trash" ]'
check "dry run: the older copies named" 'grep -q "would remove $T/h/.vst3/Consort.vst3" <<< "$out"'
out="$(run --duplicates --yes)"
check "duplicates: older home Consort gone, apt one stays" '[ ! -e "$T/h/.vst3/Consort.vst3" ] && [ -e "$T/r/usr/lib/vst3/Consort.vst3" ]'
if [ "$(id -u)" = 0 ]; then
  check "duplicates: older Flue for everyone gone (as root), mine stays" '[ ! -e "$T/r/usr/local/lib/clap/Flue.clap" ] && [ -e "$T/h/.clap/Flue.clap" ]'
fi
setup
out="$(run --yes --where home flue vane-fx)"
check "where home: my Flue and app go, everyone's stays" '[ ! -e "$T/h/.clap/Flue.clap" ] && [ -e "$T/r/usr/local/lib/clap/Flue.clap" ] && [ ! -e "$T/h/.local/lib/enkerli/vane-fx" ]'
check "app: command and menu entry go too" '[ ! -L "$T/h/.local/bin/vane-fx" ] && [ ! -e "$T/h/.local/share/applications/com.enkerli.vane-fx.desktop" ]'
check "unknown name refused" '! run --yes nosuchthing 2>/dev/null'
[ "$fails" = 0 ] && printf 'all passed\n' || { printf '%d failed\n' "$fails"; exit 1; }
