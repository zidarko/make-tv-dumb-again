#!/usr/bin/env bash
# Disable (or uninstall for user 0) every package in a list file.
#
#   scripts/disable.sh [-u] [-n] packages/disabled.txt
#
#   -u  uninstall for user 0 instead of disabling (pm uninstall -k --user 0).
#       The APK stays on the system partition; scripts/restore.sh brings it back.
#   -n  dry run: print what would happen, change nothing.
#
# Packages on packages/do-not-touch.txt are always skipped.
set -euo pipefail
source "$(dirname "$0")/common.sh"

mode=disable dry=0
while getopts "un" opt; do
  case "$opt" in
    u) mode=uninstall ;;
    n) dry=1 ;;
    *) sed -n '2,10p' "$0"; exit 2 ;;
  esac
done
shift $((OPTIND - 1))
[[ $# -eq 1 && -f "$1" ]] || { sed -n '2,10p' "$0"; exit 2; }

[[ $dry -eq 1 ]] || check_device

while IFS= read -r pkg; do
  if is_protected "$pkg"; then
    echo "SKIP  $pkg (on the do-not-touch list)"
    continue
  fi
  if [[ $mode == uninstall ]]; then
    cmd=(shell pm uninstall -k --user 0 "$pkg")
  else
    cmd=(shell pm disable-user --user 0 "$pkg")
  fi
  if [[ $dry -eq 1 ]]; then
    echo "DRY   adb ${cmd[*]}"
  else
    echo "$pkg: $(adb_cmd "${cmd[@]}" 2>&1 | tr -d '\r')"
  fi
done < <(read_list "$1")

[[ $dry -eq 1 ]] || echo "Done. Check with: adb shell pm list packages -d"
