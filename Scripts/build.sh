#!/usr/bin/env bash
# Builds QuickHeadline without opening Xcode.
# Usage: Scripts/build.sh [Debug|Release] [--run]
set -euo pipefail

CONFIG="${1:-Debug}"
RUN="${2:-}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "xcodegen is required: brew install xcodegen" >&2
  exit 1
fi

xcodegen generate

xcodebuild \
  -project QuickHeadline.xcodeproj \
  -scheme QuickHeadline \
  -configuration "$CONFIG" \
  -destination 'platform=macOS' \
  -derivedDataPath build \
  build

APP="build/Build/Products/$CONFIG/QuickHeadline.app"
echo "Built $APP"

if [[ "$RUN" == "--run" ]]; then
  open "$APP"
fi
