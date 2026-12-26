# shellcheck shell=bash
# SPDX-License-Identifier: AGPL-3.0-only
#
# lib/flow.sh — sourced by android/in-container.sh and ios/run.sh.

# dp_maestro_test DEVICE OUT FLOW APP_ID: run the flow once. The flow reads
# the application id as ${APP_ID}, so one file serves both platforms. When it
# fails, print the reasons Maestro only writes to its debug log, which every
# attempt appends to.
dp_maestro_test() {
    local log="$2/debug/maestro.log" before=0 status=0
    if [[ -f "$log" ]]; then before=$(wc -l < "$log"); fi
    maestro --device "$1" test -e "APP_ID=$4" \
        --format junit --output "$2/report.xml" \
        --test-output-dir "$2/maestro" \
        --debug-output "$2/debug" --flatten-debug-output \
        "$3" || status=$?
    if ((status != 0)) && [[ -f "$log" ]]; then
        echo "device-preview: why the flow failed, from maestro.log:"
        tail -n "+$((before + 1))" "$log" | grep -E 'ERROR|FAILED|Caused by' | cut -c1-400 | tail -n 20 || true
    fi
    return "$status"
}
