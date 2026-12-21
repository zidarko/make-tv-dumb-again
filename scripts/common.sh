# Shared helpers for disable.sh and restore.sh. Not meant to be run directly.

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DO_NOT_TOUCH=""   # set by resolve_target

# Print the TV folders under packages/.
list_tvs() {
  local d
  for d in "$REPO_DIR"/packages/*/; do echo "  packages/$(basename "$d")"; done
}

# resolve_target <tv-folder-or-list-file> <default-list-name>
# Sets LIST to the list file to apply, and DO_NOT_TOUCH to the do-not-touch list beside it.
resolve_target() {
  local target="$1" default="$2"
  if [[ -d "$target" ]]; then
    LIST="${target%/}/$default"
  else
    LIST="$target"
  fi
  [[ -f "$LIST" ]] || { echo "No such list: $LIST" >&2; echo "TVs in this repo:" >&2; list_tvs >&2; exit 2; }
  DO_NOT_TOUCH="$(dirname "$LIST")/do-not-touch.txt"
  [[ -f "$DO_NOT_TOUCH" ]] || { echo "Missing $DO_NOT_TOUCH: refusing to run without a do-not-touch list." >&2; exit 2; }
}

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

# Run adb against $ADB_SERIAL if set; otherwise adb honours its own ANDROID_SERIAL.
adb_cmd() {
  if [[ -n "${ADB_SERIAL:-}" ]]; then adb -s "$ADB_SERIAL" "$@"; else adb "$@"; fi
}

check_device() {
  command -v adb >/dev/null || { echo "adb not found. Install it with: brew install --cask android-platform-tools" >&2; exit 1; }
  local state
  state="$(adb_cmd get-state 2>/dev/null || true)"
  if [[ "$state" != "device" ]]; then
    echo "No TV connected. Run: adb connect <tv-ip>:5555 (and accept the prompt on the TV)." >&2
    echo "With more than one device, set ANDROID_SERIAL=<tv-ip>:<port>." >&2
    exit 1
  fi
}
