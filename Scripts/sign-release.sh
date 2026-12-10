#!/usr/bin/env bash
# Signs the built app for a release.
#
# Usage: Scripts/sign-release.sh <path-to-app>
#
# QN_SIGN_IDENTITY가 비어 있거나 "-"이면 ad-hoc 서명한다(현재 기본값).
# "Developer ID Application: ..."가 설정되어 있으면 hardened runtime으로 서명하고,
# 공증은 워크플로의 별도 단계(notarytool)가 담당한다.
set -euo pipefail

APP="${1:?usage: sign-release.sh <path-to-app>}"
IDENTITY="${QN_SIGN_IDENTITY:--}"

if [[ -z "$IDENTITY" || "$IDENTITY" == "-" ]]; then
  echo "No Developer ID configured; ad-hoc signing $APP"
  codesign --force --deep --sign - "$APP"
else
  echo "Signing $APP with $IDENTITY"
  codesign --force --deep --options runtime --timestamp --sign "$IDENTITY" "$APP"
fi

codesign --verify --deep --strict --verbose=2 "$APP"
