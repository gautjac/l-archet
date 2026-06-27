#!/usr/bin/env bash
# Regenerate LArchet.xcodeproj from project.yml. Requires XcodeGen: brew install xcodegen
set -euo pipefail
cd "$(dirname "$0")"
xcodegen generate
echo "Generated LArchet.xcodeproj — build with:"
echo "  xcodebuild -project LArchet.xcodeproj -scheme LArchet -destination 'generic/platform=iOS Simulator' build CODE_SIGNING_ALLOWED=NO"
