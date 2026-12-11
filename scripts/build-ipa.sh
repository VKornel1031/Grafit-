#!/usr/bin/env bash
# Build a real iPhone/iPad Release archive. No Apple signing credentials are required here.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
if [[ "$(uname -s)" != Darwin ]]; then
    echo 'Building an iOS IPA requires macOS and Xcode.' >&2
    exit 1
fi
mkdir -p dist build
xcodebuild -version | tee dist/xcode-version.txt
set +e
xcodebuild -project Grafit.xcodeproj -scheme Grafit -configuration Release \
    -destination 'generic/platform=iOS' -archivePath "$PWD/build/Grafit.xcarchive" \
    -derivedDataPath "$PWD/build/DerivedData" \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY= DEVELOPMENT_TEAM= \
    COMPILER_INDEX_STORE_ENABLE=NO archive > dist/xcodebuild.log 2>&1
build_status=$?
set -e
if [[ "$build_status" -ne 0 ]]; then
    rg -n -C 3 'error:|BUILD FAILED|ARCHIVE FAILED' dist/xcodebuild.log || tail -n 100 dist/xcodebuild.log
    exit "$build_status"
fi
python3 scripts/package-ipa.py
