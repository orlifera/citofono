#!/bin/bash
# Builds the release app into ./dist.
#   ./scripts/build.sh [version]        needs Xcode and XcodeGen (brew install xcodegen)
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION="${1:-}"
rm -rf dist && mkdir -p dist
xcodegen generate --quiet
xcodebuild -project Citofono.xcodeproj -scheme Citofono -configuration Release -derivedDataPath build -destination 'generic/platform=macOS' \
  ARCHS=arm64 ${VERSION:+MARKETING_VERSION="$VERSION"} -quiet build
APP=dist/Citofono.app
ditto build/Build/Products/Release/Citofono.app "$APP"
# Ad-hoc unless CITOFONO_SIGN names a certificate (scripts/install.sh does that for this Mac only).
codesign --force --options runtime --sign "${CITOFONO_SIGN:--}" "$APP"
codesign --verify --deep --strict "$APP"
ditto -c -k --keepParent "$APP" dist/Citofono.zip
echo "Citofono $(defaults read "$PWD/$APP/Contents/Info" CFBundleShortVersionString)"
