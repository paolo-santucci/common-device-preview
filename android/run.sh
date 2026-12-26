#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-only
#
# android/run.sh — on the runner: gives the project's development container
# KVM, bootstraps it and runs android/in-container.sh in it.
#
# Reads PROJECT, IMAGE, BOOTSTRAP_ARGS, CONTAINER_ENV, HOOK, FLOW, APP_ID,
# MEMORY, ATTEMPTS, and what lib/prepare.sh exported.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
die() { printf 'device-preview: %s\n' "$*" >&2; exit 1; }

[[ "$PROJECT" =~ ^[a-z0-9][a-z0-9-]*$ ]] || die "project is not a container project name"
[[ "$ATTEMPTS" =~ ^[1-9]$ ]] || die "attempts must be a number from 1 to 9"
[[ "$MEMORY" =~ ^[1-9][0-9]{3,4}$ ]] || die "memory must be a number of MB, such as 4096"
image="${IMAGE:-ghcr.io/paolo-santucci/$PROJECT:latest}"

# Room for the image, the SDK and the system image.
sudo rm -rf /usr/share/dotnet /usr/local/lib/android /opt/ghc /opt/hostedtoolcache/CodeQL

echo 'KERNEL=="kvm", GROUP="kvm", MODE="0666", OPTIONS+="static_node=kvm"' \
    | sudo tee /etc/udev/rules.d/99-kvm4all.rules >/dev/null
sudo udevadm control --reload-rules
sudo udevadm trigger --name-match=kvm
sudo udevadm settle || true
[[ -c /dev/kvm ]] || die "this runner has no /dev/kvm"

docker pull --quiet "$image"

env_args=()
while IFS= read -r line; do
    [[ -n "$line" ]] || continue
    [[ "$line" =~ ^[A-Za-z_][A-Za-z0-9_]*= ]] || die "container-env needs NAME=VALUE lines"
    env_args+=(-e "$line")
done <<<"$CONTAINER_ENV"

in_box() {
    docker run --rm --init --device /dev/kvm \
        -v device-preview-home:/home/dev \
        -v "$GITHUB_WORKSPACE:/workspace" \
        -v "$root:/opt/device-preview:ro" \
        -v "$MAESTRO_HOME_DIR:/opt/maestro:ro" \
        -e MAESTRO_CLI_NO_ANALYTICS \
        -e MAESTRO_CLI_ANALYSIS_NOTIFICATION_DISABLED \
        -e MAESTRO_DISABLE_UPDATE_CHECK \
        -e HOOK -e FLOW -e APP_ID -e MEMORY -e ATTEMPTS \
        -e DEVICE_PREVIEW_OUT=/workspace/.device-preview-out/android \
        "${env_args[@]}" -w /workspace "$image" "$@"
}

# The image's development user is uid 1000; the runner gets its files back
# whatever happens.
trap 'sudo chown -R "$(id -u):$(id -g)" "$GITHUB_WORKSPACE"' EXIT
sudo chown -R 1000:1000 "$GITHUB_WORKSPACE"

# The licences are accepted in this throwaway container only.
read -r -a extra_args <<<"$BOOTSTRAP_ARGS"
echo "::group::$PROJECT-bootstrap"
in_box "$PROJECT-bootstrap" --non-interactive --accept-android-licenses \
    --skip-smoke-test "${extra_args[@]}"
echo "::endgroup::"

# A login shell for the image's profile; exec, so that its ~/.bash_logout
# cannot replace the exit status.
in_box bash -lc 'exec bash /opt/device-preview/android/in-container.sh'
