#!/usr/bin/env bash
# The self-test's hook: the system Settings app is already installed.
set -euo pipefail
case "${1:-}" in
    build)   echo "nothing to build" ;;
    install) echo "nothing to install on ${ANDROID_SERIAL:-${DEVICE_PREVIEW_UDID:?}}" ;;
    *)       exit 2 ;;
esac
