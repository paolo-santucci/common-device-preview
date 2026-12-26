#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-only
#
# android/in-container.sh — in the project's development container: build,
# boot the headless emulator, install, run the flow, look at the screen.
set -euo pipefail

out="$DEVICE_PREVIEW_OUT"
# shellcheck source=lib/flow.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/flow.sh"
export PATH="/opt/maestro/bin:$PATH"
mkdir -p "$out"

# shellcheck disable=SC2317,SC2329 # called by the trap
finish() {
    local status=$?
    if [[ -n "${ANDROID_SERIAL:-}" ]]; then android-headless stop >/dev/null || true; fi
    cp "${XDG_STATE_HOME:-$HOME/.local/state}/android-headless/emulator.log" "$out/emulator.log" 2>/dev/null || true
    exit "$status"
}
trap finish EXIT

# Build before the emulator exists: on a four-core runner the two starve
# each other, and a starved emulator stops answering adb.
bash "$HOOK" build

# minima's emulator, with the memory its AVD gets by default, dropped adb
# ("device offline") in 26 first attempts out of 27; with 4096 MB in none of 5.
ANDROID_SERIAL=$(android-headless start -- -memory "$MEMORY")
export ANDROID_SERIAL
adb="${ANDROID_HOME:-$HOME/Android/Sdk}/platform-tools/adb"
export PATH="${adb%/*}:$PATH"

echo "device-preview: the emulator has $(adb shell grep MemTotal /proc/meminfo || true)"

# A software-rendered emulator on a hosted runner is slow enough for "not
# responding" dialogs, which would cover the application.
adb shell settings put global hide_error_dialogs 1
for scale in window_animation_scale transition_animation_scale animator_duration_scale; do
    adb shell settings put global "$scale" 0
done

bash "$HOOK" install

# settle: adb answers ten times in a row, two seconds apart. A hosted
# emulator drops its connection now and then ("device offline").
settle() {
    local steady=0 i
    for ((i = 0; i < 60; i++)); do
        if [[ "$(adb get-state 2>/dev/null)" == device ]]; then
            steady=$((steady + 1))
        else
            steady=0
        fi
        if ((steady >= 10)); then return 0; fi
        sleep 2
    done
    echo "device-preview: adb did not settle; going on" >&2
}

status=1
for ((attempt = 1; attempt <= ATTEMPTS; attempt++)); do
    settle
    status=0
    dp_maestro_test "$ANDROID_SERIAL" "$out" "$FLOW" "$APP_ID" || status=$?
    echo "device-preview: flow attempt $attempt of $ATTEMPTS, exit status $status"
    if ((status == 0)); then break; fi
    adb logcat -d -b all 2>/dev/null | grep -E ' (adbd|lowmemorykiller|AndroidRuntime) *:' | tail -n 30 || true
done

maestro --device "$ANDROID_SERIAL" hierarchy > "$out/hierarchy.json" || true
android-headless screenshot "$out/final-screen.png" || true
exit "$status"
