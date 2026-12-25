#!/usr/bin/env bash
# device-preview/ios.sh — called by the Device preview workflow on the macOS
# runner, with `build`, then (simulator booted, DEVICE_PREVIEW_UDID set) with
# `install`.
set -euo pipefail

case "${1:-}" in
    build)
        flutter pub get --enforce-lockfile
        flutter build ios --simulator --debug
        ;;
    install) xcrun simctl install "$DEVICE_PREVIEW_UDID" build/ios/iphonesimulator/Runner.app ;;
    *) echo "usage: $0 build|install" >&2; exit 2 ;;
esac
