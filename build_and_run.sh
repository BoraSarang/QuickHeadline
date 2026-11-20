#!/usr/bin/env bash
# Build, install, and launch QuickHeadline.
#
# Usage:
#   ./build_and_run.sh debug macos            # Debug build -> ~/Applications -> launch
#   ./build_and_run.sh release macos          # Release build -> ~/Applications -> launch
#   ./build_and_run.sh build macos            # Debug build only
#   ./build_and_run.sh test macos [smoke|unit|full]
#
# Options:
#   --no-run    Install the app but do not launch it.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_NAME="QuickHeadline"
INSTALL_DIR="$HOME/Applications"
INSTALLED_APP="$INSTALL_DIR/$APP_NAME.app"

ACTION="${1:-debug}"
PLATFORM="${2:-macos}"
SUITE="${3:-unit}"
NO_RUN=0

for arg in "$@"; do
  if [[ "$arg" == "--no-run" ]]; then
    NO_RUN=1
  fi
done

usage() {
  sed -n '3,12p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

if [[ "$PLATFORM" != "macos" ]]; then
  echo "error: unsupported platform '$PLATFORM' (expected macos)" >&2
  exit 2
fi

build_app() {
  local config="$1"
  "$ROOT/Scripts/build.sh" "$config"
  local app="$ROOT/build/Build/Products/$config/$APP_NAME.app"
  if [[ ! -d "$app" ]]; then
    echo "error: build product not found: $app" >&2
    exit 1
  fi
  echo "Built: $app"
}

stop_running_app() {
  if ! pgrep -x "$APP_NAME" >/dev/null 2>&1; then
    return 0
  fi
  pkill -x "$APP_NAME" 2>/dev/null || true
  for _ in {1..20}; do
    pgrep -x "$APP_NAME" >/dev/null 2>&1 || return 0
    sleep 0.1
  done
  pkill -9 -x "$APP_NAME" 2>/dev/null || true
}

install_app() {
  local config="$1"
  local src="$ROOT/build/Build/Products/$config/$APP_NAME.app"
  mkdir -p "$INSTALL_DIR"
  stop_running_app
  # Only this app bundle is replaced. ~/Applications/$APP_NAME.app is the
  # single path where replacement without extra confirmation is allowed.
  rm -rf "$INSTALLED_APP"
  ditto "$src" "$INSTALLED_APP"
  echo "Installed: $INSTALLED_APP"
}

run_app() {
  open "$INSTALLED_APP"
  for _ in {1..50}; do
    local pid
    pid="$(pgrep -x "$APP_NAME" | head -1 || true)"
    if [[ -n "$pid" ]]; then
      echo "Running: $APP_NAME (pid $pid)"
      return 0
    fi
    sleep 0.1
  done
  echo "warning: $APP_NAME did not report a running process" >&2
  return 1
}

case "$ACTION" in
  debug|release)
    CONFIG="Debug"
    [[ "$ACTION" == "release" ]] && CONFIG="Release"
    build_app "$CONFIG"
    install_app "$CONFIG"
    if [[ "$NO_RUN" -eq 0 ]]; then
      run_app
    else
      echo "Skipped launch (--no-run)"
    fi
    ;;
  build)
    build_app "Debug"
    ;;
  test)
    case "$SUITE" in
      smoke|unit|full) ;;
      *)
        echo "error: unsupported test suite '$SUITE' (smoke|unit|full)" >&2
        exit 2
        ;;
    esac
    cd "$ROOT/QuickHeadlineCore"
    swift test
    ;;
  -h|--help|help)
    usage
    ;;
  *)
    echo "error: unknown action '$ACTION'" >&2
    usage
    exit 2
    ;;
esac
