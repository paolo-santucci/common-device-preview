#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-only
#
# ios/run.sh build|flow — on the macOS runner. `build` boots a throwaway
# simulator, builds and installs; `flow` runs the flow and looks at the
# screen.
#
# Reads HOOK, FLOW, APP_ID, XCODE and what lib/prepare.sh exported.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
die() { printf 'device-preview: %s\n' "$*" >&2; exit 1; }
out="$DEVICE_PREVIEW_OUT"
cd "$GITHUB_WORKSPACE"

# select_xcode: the newest installed Xcode whose version starts with XCODE.
# DEVELOPER_DIR selects it for this job without changing the runner.
select_xcode() {
    local app
    [[ -n "$XCODE" ]] || return 0
    [[ "$XCODE" =~ ^[0-9]+(\.[0-9]+)*$ ]] || die "xcode must be a version such as 26 or 26.2"
    app=$(find /Applications -maxdepth 1 \( -name "Xcode_$XCODE.app" -o -name "Xcode_$XCODE.*.app" \) \
        | sort -V | tail -n 1)
    [[ -n "$app" ]] || die "no Xcode $XCODE on this runner"
    DEVELOPER_DIR="$(cd "$app/Contents/Developer" && pwd -P)"
    export DEVELOPER_DIR
    echo "DEVELOPER_DIR=$DEVELOPER_DIR" >> "$GITHUB_ENV"
}

boot_simulator() {
    local sdk runtime device
    sdk=$(xcrun --sdk iphonesimulator --show-sdk-version)
    xcrun simctl list runtimes --json > "$out/runtimes.json"
    read -r runtime device < <(python3 "$root/ios/pick-simulator.py" "$sdk" < "$out/runtimes.json")
    [[ -n "${device:-}" ]] || die "no usable simulator"
    printf 'device-preview: %s on %s (SDK %s)\n' "$device" "$runtime" "$sdk"
    DEVICE_PREVIEW_UDID=$(xcrun simctl create device-preview "$device" "$runtime")
    export DEVICE_PREVIEW_UDID
    echo "DEVICE_PREVIEW_UDID=$DEVICE_PREVIEW_UDID" >> "$GITHUB_ENV"
    xcrun simctl boot "$DEVICE_PREVIEW_UDID"
    xcrun simctl bootstatus "$DEVICE_PREVIEW_UDID" -b
}

case "${1:-}" in
    build)
        select_xcode
        xcodebuild -version
        boot_simulator
        bash "$HOOK" build
        bash "$HOOK" install
        ;;
    flow)
        # shellcheck source=lib/flow.sh
        . "$root/lib/flow.sh"
        export PATH="$MAESTRO_HOME_DIR/bin:$PATH"
        # Milliseconds. Maestro starts its driver with xcodebuild, which on a
        # loaded hosted Mac can outlast the default two minutes.
        export MAESTRO_DRIVER_STARTUP_TIMEOUT="${MAESTRO_DRIVER_STARTUP_TIMEOUT:-300000}"
        status=0
        dp_maestro_test "$DEVICE_PREVIEW_UDID" "$out" "$FLOW" "$APP_ID" || status=$?
        echo "device-preview: flow exit status $status"
        maestro --device "$DEVICE_PREVIEW_UDID" hierarchy > "$out/hierarchy.json" || true
        xcrun simctl io "$DEVICE_PREVIEW_UDID" screenshot "$out/final-screen.png" || true
        exit "$status"
        ;;
    *) die "usage: ios/run.sh build|flow" ;;
esac
