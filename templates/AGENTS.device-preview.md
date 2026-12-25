## Looking at the app on a device (Device preview)

<!-- Paste this section into the project's AGENTS.md and replace @PROJECT@.
     Source: paolo-santucci/common-device-preview, templates/AGENTS.device-preview.md -->

Without `/dev/kvm` there is no emulator, and iOS builds need macOS. To see or
operate the app, use the `Device preview` workflow
(`.github/workflows/device-preview.yml`): GitHub-hosted runners build the app,
run one [Maestro](https://docs.maestro.dev) flow on the Android emulator and on
an iOS simulator, and return screenshots, the view hierarchy and logs. It is a
batch run, not a live session: write the whole interaction first, then read
what happened. Expect 15 to 30 minutes, so plan a flow that answers several
questions at once.

1. **Write the flow** as a `.yaml` file under `.maestro/`, starting from
   `.maestro/preview.yaml` (keep `appId: ${APP_ID}`). Select elements by
   visible text or accessible name; do not add test hooks to the app for it.
   Add `takeScreenshot: <name>` after every step you want to see. Commit and
   push it. A pull request that changes `.maestro/**`, `device-preview/**` or
   the workflow runs the default flow, `.maestro/preview.yaml`, by itself.
2. **Dispatch** any other flow on your branch (`target`: `both`, `android` or
   `ios`):

   ```sh
   gh api -X POST repos/paolo-santucci/@PROJECT@/actions/workflows/device-preview.yml/dispatches \
     -f ref=<branch> -f 'inputs[target]=both' -f 'inputs[flow]=.maestro/<flow>.yaml'
   ```

3. **Find the run**, and check that `head_sha` is your commit. Look again
   after several minutes; do not poll in a loop.

   ```sh
   gh api 'repos/paolo-santucci/@PROJECT@/actions/workflows/device-preview.yml/runs?branch=<branch>&per_page=1' \
     --jq '.workflow_runs[0] | [.id, .head_sha, .status, .conclusion] | @tsv'
   gh api repos/paolo-santucci/@PROJECT@/actions/runs/<run-id>/jobs \
     --jq '.jobs[] | [.id, .name, .status, .conclusion] | @tsv'
   ```

4. **Extract the screenshots** from the job log, then open and look at them:

   ```sh
   gh api repos/paolo-santucci/@PROJECT@/actions/jobs/<job-id>/logs > job.log
   awk '/^[^ ]+ -----BEGIN DEVICE PREVIEW PNG/ { name = $0; sub(/^.*PNG (android|ios) /, "", name); sub(/-----$/, "", name)
          gsub(/\//, "_", name); out = name ".b64"; next }
        /^[^ ]+ -----END DEVICE PREVIEW PNG/ { close(out); out = ""; next }
        out != "" { sub(/^[^ ]+ /, ""); print > out }' job.log
   for f in *.b64; do openssl base64 -d -in "$f" -out "${f%.b64}"; done
   ```

   The step "Print the accessible text of the last screen" lists the names a
   flow can select. The artifacts `device-preview-android` and
   `device-preview-ios` hold everything.
5. **Report what you saw**, with the run URL and the commit. A failed,
   cancelled or timed-out run is not a look at the app, and a hosted emulator
   or simulator is not a physical device.

The common parts live in
[`paolo-santucci/common-device-preview`](https://github.com/paolo-santucci/common-device-preview):
change them there, then update the commit pinned in the workflow.
