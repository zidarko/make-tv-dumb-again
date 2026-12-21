#!/usr/bin/env bash
# Bring back every package in a list, whether it was disabled or uninstalled
# for user 0. Harmless if the app is already installed and enabled.
#
#   scripts/restore.sh [-n] packages/<tv>            # restores packages/<tv>/keep.txt
#   scripts/restore.sh [-n] packages/<tv>/<list>.txt # e.g. disabled.txt to undo everything
#
#   -n  dry run: print what would happen, change nothing.
set -euo pipefail
source "$(dirname "$0")/common.sh"

dry=0
while getopts "n" opt; do
  case "$opt" in
    n) dry=1 ;;
    *) sed -n '2,8p' "$0"; exit 2 ;;
  esac
done
shift $((OPTIND - 1))
[[ $# -eq 1 ]] || { sed -n '2,8p' "$0"; echo "TVs in this repo:"; list_tvs; exit 2; }
resolve_target "$1" keep.txt

[[ $dry -eq 1 ]] || check_device

while IFS= read -r pkg; do
  if [[ $dry -eq 1 ]]; then
    echo "DRY   adb shell cmd package install-existing $pkg"
    echo "DRY   adb shell pm enable --user 0 $pkg"
  else
    adb_cmd shell cmd package install-existing "$pkg" 2>&1 | tr -d '\r'
    adb_cmd shell pm enable --user 0 "$pkg" 2>&1 | tr -d '\r'
  fi
done < <(read_list "$LIST")
