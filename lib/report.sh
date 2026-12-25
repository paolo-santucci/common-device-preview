#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-only
#
# lib/report.sh logs|text|screenshots PLATFORM — what the job log shows of
# DEVICE_PREVIEW_OUT. The artifact is the complete record; the log is for
# sessions whose network cannot reach the artifact store.
set -euo pipefail

mode="${1:?mode}"
platform="${2:?platform}"
out="${DEVICE_PREVIEW_OUT:-}"
[[ -n "$out" && -d "$out" ]] || exit 0
cd "$out"

case "$mode" in
    # The hook's logs, after a failure.
    logs)
        find . -type f \( -name '*.log' -o -name 'provenance.json' \) -not -path './debug/*' \
            -not -path './maestro/*' | sort | while IFS= read -r file; do
            echo "::group::${file#./}"
            tail -n 150 "$file"
            echo "::endgroup::"
        done
        ;;
    # The names a flow can select: text and accessible text of the last screen.
    text)
        [[ -s hierarchy.json ]] || exit 0
        jq -r '.. | objects | .attributes? // empty
               | [(.text // ""), (.accessibilityText // "")]
               | map(select(. != "")) | unique | join(" | ")
               | select(. != "")' hierarchy.json | head -n 200 || true
        ;;
    # At most eight images of at most 2 MiB each, in a stable order.
    screenshots)
        find . -name '*.png' -size -2048k | sort | head -n 8 | while IFS= read -r file; do
            name="${file#./}"
            echo "::group::screenshot $platform $name"
            echo "-----BEGIN DEVICE PREVIEW PNG $platform $name-----"
            openssl base64 -in "$file"
            echo "-----END DEVICE PREVIEW PNG $platform $name-----"
            echo "::endgroup::"
        done
        ;;
    *)
        echo "device-preview: unknown report: $mode" >&2
        exit 2
        ;;
esac
