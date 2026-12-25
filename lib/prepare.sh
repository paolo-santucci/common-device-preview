#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-only
#
# lib/prepare.sh PLATFORM — first step of both actions, on the runner.
# Validates the inputs, creates the output directory (kept out of `git
# status`, whatever the project ignores) and installs the pinned Maestro.
#
# Reads HOOK, FLOW, APP_ID, GITHUB_WORKSPACE, RUNNER_TEMP, GITHUB_ENV.
# Exports DEVICE_PREVIEW_OUT (absolute) and MAESTRO_HOME_DIR to later steps.
set -euo pipefail

# The release tag and the SHA-256 of its maestro.zip: update both together.
MAESTRO_VERSION=2.12.0
MAESTRO_SHA256=a6044a84542f522f434c5dc3d609e60c7446d423f3ed1b2ae513f5c48663ec5e

die() { printf 'device-preview: %s\n' "$*" >&2; exit 1; }

# in_project PATH: a plain relative path without a parent reference.
in_project() { [[ "$1" =~ ^[A-Za-z0-9._][A-Za-z0-9._/-]*$ && "$1" != *..* ]]; }

platform="${1:?platform}"
[[ "$platform" == android || "$platform" == ios ]] || die "unknown platform: $platform"
[[ "$FLOW" =~ ^\.maestro/[A-Za-z0-9._/-]+\.yaml$ && "$FLOW" != *..* ]] \
    || die "the flow must be a .yaml file under .maestro/"
in_project "$HOOK" || die "the hook must be a path inside the project"
[[ "$APP_ID" =~ ^[A-Za-z0-9._-]+$ ]] || die "app-id is not an application id"

cd "$GITHUB_WORKSPACE"
[[ -f "$FLOW" ]] || die "$FLOW does not exist in this checkout"
[[ -f "$HOOK" ]] || die "$HOOK does not exist in this checkout"

out="$GITHUB_WORKSPACE/.device-preview-out/$platform"
mkdir -p "$out"
echo '/.device-preview-out/' >> "$(git rev-parse --git-path info/exclude)"

archive="$RUNNER_TEMP/maestro.zip"
curl --fail --silent --show-error --location --retry 3 \
    "https://github.com/mobile-dev-inc/maestro/releases/download/cli-$MAESTRO_VERSION/maestro.zip" \
    --output "$archive"
printf '%s  %s\n' "$MAESTRO_SHA256" "$archive" | shasum -a 256 --check --strict
rm -rf "$RUNNER_TEMP/maestro-cli"
unzip -q "$archive" -d "$RUNNER_TEMP/maestro-cli"
chmod -R a+rX "$RUNNER_TEMP/maestro-cli"

{
    echo "DEVICE_PREVIEW_OUT=$out"
    echo "MAESTRO_HOME_DIR=$RUNNER_TEMP/maestro-cli/maestro"
    echo "MAESTRO_CLI_NO_ANALYTICS=true"
    echo "MAESTRO_CLI_ANALYSIS_NOTIFICATION_DISABLED=true"
    echo "MAESTRO_DISABLE_UPDATE_CHECK=true"
} >> "$GITHUB_ENV"
