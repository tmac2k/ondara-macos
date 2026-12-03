#!/bin/zsh
# Renders the launcher offscreen for each theme and state into .build/shots.
#   tools/snap.sh                       all themes, all states
#   THEMES=ondara-dark STATES=home,apps tools/snap.sh
# Uses a throwaway config dir, never your real ~/.config/ondara-menu.
set -euo pipefail
here=${0:A:h:h}
bin=${BIN:-$here/.build/direct/debug/OndaraMenu}
out=$here/.build/shots
tmp=${TMPDIR:-/tmp}/ondara-menu-snap
rm -rf "$out"; mkdir -p "$out" "$tmp"
export ONDARA_MENU_THEME_SET= ONDARA_MENU_CONFIG_DIR=$tmp/config ONDARA_MENU_STATE_DIR=$tmp/state ONDARA_MENU_SOCKET=$tmp/s.sock ONDARA_MENU_SNAPSHOT=$out
[[ -n ${THEMES:-} ]] && export ONDARA_MENU_SNAPSHOT_THEMES=$THEMES
[[ -n ${STATES:-} ]] && export ONDARA_MENU_SNAPSHOT_STATES=$STATES
ONDARA_MENU_GUI=1 "$bin"
