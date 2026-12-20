#!/usr/bin/env bash
# Bring back every package in a list file, whether it was disabled or
# uninstalled for user 0. Harmless if the app is already installed and enabled.
#
#   scripts/restore.sh [-n] packages/keep.txt
#
#   -n  dry run: print what would happen, change nothing.
set -euo pipefail
source "$(dirname "$0")/common.sh"

dry=0
while getopts "n" opt; do
  case "$opt" in
    n) dry=1 ;;
    *) sed -n '2,7p' "$0"; exit 2 ;;
  esac
done
shift $((OPTIND - 1))
[[ $# -eq 1 && -f "$1" ]] || { sed -n '2,7p' "$0"; exit 2; }

[[ $dry -eq 1 ]] || check_device

while IFS= read -r pkg; do
  if [[ $dry -eq 1 ]]; then
    echo "DRY   adb shell cmd package install-existing $pkg"
    echo "DRY   adb shell pm enable --user 0 $pkg"
  else
    adb_cmd shell cmd package install-existing "$pkg" 2>&1 | tr -d '\r'
    adb_cmd shell pm enable --user 0 "$pkg" 2>&1 | tr -d '\r'
  fi
done < <(read_list "$1")
