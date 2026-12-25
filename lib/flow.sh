# shellcheck shell=bash
# SPDX-License-Identifier: AGPL-3.0-only
#
# lib/flow.sh — sourced by android/in-container.sh and ios/run.sh.

# dp_maestro_test DEVICE OUT FLOW APP_ID: run the flow once. The flow reads
# the application id as ${APP_ID}, so one file serves both platforms.
dp_maestro_test() {
    maestro --device "$1" test -e "APP_ID=$4" \
        --format junit --output "$2/report.xml" \
        --test-output-dir "$2/maestro" \
        --debug-output "$2/debug" --flatten-debug-output \
        "$3"
}
