# Shared helpers for disable.sh and restore.sh. Not meant to be run directly.

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DO_NOT_TOUCH="$REPO_DIR/packages/do-not-touch.txt"

# Print the package names in a list file: strip comments and blank lines.
read_list() {
  sed -e 's/#.*//' -e 's/[[:space:]]*$//' -e 's/^[[:space:]]*//' "$1" | grep -v '^$'
}

# Return 0 if the package is on the do-not-touch list or matches one of its patterns.
is_protected() {
  local pkg="$1" entry
  while IFS= read -r entry; do
    case "$entry" in
      pattern:*) [[ "$pkg" == *"${entry#pattern:}"* ]] && return 0 ;;
      *) [[ "$pkg" == "$entry" ]] && return 0 ;;
    esac
  done < <(read_list "$DO_NOT_TOUCH")
  return 1
}

# Run adb against the device in $ADB_SERIAL if set (for example 192.168.1.50:5555).
adb_cmd() {
  if [[ -n "${ADB_SERIAL:-}" ]]; then adb -s "$ADB_SERIAL" "$@"; else adb "$@"; fi
}

check_device() {
  command -v adb >/dev/null || { echo "adb not found. Install it with: brew install --cask android-platform-tools" >&2; exit 1; }
  local state
  state="$(adb_cmd get-state 2>/dev/null || true)"
  if [[ "$state" != "device" ]]; then
    echo "No TV connected. Run: adb connect <tv-ip>:5555 (and accept the prompt on the TV)." >&2
    echo "With more than one device, set ADB_SERIAL=<tv-ip>:5555." >&2
    exit 1
  fi
}
