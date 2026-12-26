#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-only
#
# tests/run.sh — checks that need no device: syntax, input validation, the
# simulator choice and the screenshots' round trip through a job log.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }

find . -name '*.sh' -not -path './.git/*' -print0 | xargs -0 -n1 bash -n
python3 - <<'PY'
import glob, yaml
for path in ["android/action.yml", "ios/action.yml", *glob.glob("templates/*.y*ml"),
             *glob.glob(".github/workflows/*.yml"), *glob.glob(".maestro/*.yaml")]:
    # The templates' unquoted placeholder cannot start a YAML token.
    documents = list(yaml.safe_load_all(open(path)))
    assert documents, path
    for step in (documents[0].get("runs") or {}).get("steps", []):
        assert "${{" not in step.get("run", ""), f"{path}: expression in a run step"
print("ok: YAML")
PY

# Bad inputs stop lib/prepare.sh before it downloads anything.
mkdir -p "$work/repo/.maestro"
git -C "$work/repo" init -q
touch "$work/repo/.maestro/a.yaml" "$work/repo/hook.sh"
refused() {
    local message="$1"
    shift
    if env GITHUB_WORKSPACE="$work/repo" RUNNER_TEMP="$work" GITHUB_ENV="$work/env" \
        HOOK=hook.sh FLOW=.maestro/a.yaml APP_ID=a.b "$@" \
        bash lib/prepare.sh ios >"$work/log" 2>&1; then
        fail "accepted: $*"
    fi
    grep -qF -- "$message" "$work/log" || fail "wrong message for $*: $(<"$work/log")"
}
refused 'under .maestro/' FLOW=../a.yaml
refused 'under .maestro/' FLOW=.maestro/../a.yaml
refused 'does not exist' FLOW=.maestro/b.yaml
refused 'inside the project' HOOK=/etc/passwd
refused 'does not exist' HOOK=other.sh
refused 'application id' 'APP_ID=a b'
echo "ok: input validation"

# A failed flow says why, once per attempt, and keeps Maestro's exit status.
mkdir -p "$work/bin" "$work/flow/debug"
cat > "$work/bin/maestro" <<'SH'
#!/usr/bin/env bash
printf '10:00 [ERROR] reason %s\n10:00 [INFO ] noise\n' "$REASON" >> "$FLOW_OUT/debug/maestro.log"
exit 3
SH
chmod +x "$work/bin/maestro"
flow() {
    REASON="$1" FLOW_OUT="$work/flow" PATH="$work/bin:$PATH" \
        bash -euc '. lib/flow.sh; dp_maestro_test dev "$FLOW_OUT" a.yaml a.b || exit $?'
}
for reason in first second; do
    status=0
    flow "$reason" > "$work/log" || status=$?
    [[ "$status" == 3 ]] || fail "flow exit status $status"
    [[ "$(grep -c 'reason' "$work/log")" == 1 ]] || fail "reasons: $(<"$work/log")"
    grep -q "reason $reason" "$work/log" || fail "wrong reason: $(<"$work/log")"
    if grep -q noise "$work/log"; then fail "prints more than errors"; fi
done
echo "ok: why a flow failed"

pick() { python3 ios/pick-simulator.py "$1" < tests/runtimes.json; }
[[ "$(pick 18.5)" == "rt.18-5 dt.iPhone-16" ]] || fail "SDK 18.5: $(pick 18.5)"
[[ "$(pick 26.2)" == "rt.26-2 dt.iPhone-17" ]] || fail "SDK 26.2: $(pick 26.2)"
if pick 17.0 2>/dev/null; then fail "SDK 17.0 has no runtime"; fi
echo "ok: simulator choice"

# The awk of the AGENTS.md template reads what lib/report.sh prints.
mkdir -p "$work/out/maestro" "$work/read"
printf '\x89PNG\r\n\x1a\nnot really a picture' > "$work/out/maestro/01 start.png"
DEVICE_PREVIEW_OUT="$work/out" bash lib/report.sh screenshots ios \
    | sed 's/^/2026-01-01T00:00:00.0000000Z /' > "$work/read/job.log"
sed -n "/^   awk '/,/^   for f/p" templates/AGENTS.device-preview.md > "$work/extract.sh"
(cd "$work/read" && bash "$work/extract.sh")
cmp "$work/out/maestro/01 start.png" "$work/read/maestro_01 start.png" || fail "screenshot round trip"
echo "ok: screenshots through the log"
