# common-device-preview

What `paolo-santucci`'s projects share to look at their mobile apps without a
device: two GitHub Actions that build an app on GitHub-hosted runners, run a
[Maestro](https://maestro.dev) flow on it and return the screenshots.

| Action | Runner | Where the app runs |
| --- | --- | --- |
| [`android`](android/action.yml) | `ubuntu-24.04` (KVM) | the headless emulator of the project's development container ([common-container](https://github.com/paolo-santucci/common-container), `stacks/android-emulator`) |
| [`ios`](ios/action.yml) | `macos-15` | a throwaway simulator, the highest-numbered plain iPhone of the newest iOS the selected Xcode supports |

Projects reference them by commit, and Dependabot proposes updates. The
project keeps only what is its own:

```text
.github/workflows/device-preview.yml   triggers, toolchain, application ids
.maestro/preview.yaml                  the default flow
device-preview/android.sh              how to build and install the APK
device-preview/ios.sh                  how to build and install the .app
```

## Add it to a project

The project needs a container with the `android-emulator` stack for Android.
From the project's root, with this repository cloned in `$C`:

```bash
mkdir -p .github/workflows .maestro device-preview
cp $C/templates/device-preview.yml .github/workflows/
cp $C/templates/preview.yaml .maestro/
cp $C/templates/hooks/flutter-android.sh device-preview/android.sh   # or gradle-android.sh
cp $C/templates/hooks/flutter-ios.sh device-preview/ios.sh           # or kmp-ios.sh
```

1. Replace `@PROJECT@` (the container's name), `@ANDROID_APP_ID@`,
   `@IOS_APP_ID@`, `@READY_TEXT@` and `@COMMIT@` (the full commit of this
   repository's `main`), and resolve every `TODO`.
2. Adapt the two hooks.
3. Merge [`templates/dependabot.yml`](templates/dependabot.yml) into
   `.github/dependabot.yml`.
4. Paste [`templates/AGENTS.device-preview.md`](templates/AGENTS.device-preview.md)
   into `AGENTS.md`.
5. Open a pull request: it runs the preview. Look at the screenshots before
   you call it done. Manual runs work once the workflow is on the default
   branch.

## The hooks

A hook is a Bash script called from the project's root, first with `build`,
then with `install`. It exits non-zero on failure. `*.log` files it leaves in
`$DEVICE_PREVIEW_OUT` are printed when the job fails and kept in the artifact.

| | `device-preview/android.sh` | `device-preview/ios.sh` |
| --- | --- | --- |
| Runs in | the development container, after `<project>-bootstrap` | the macOS runner |
| `build` | before the emulator starts | the simulator is booted, `DEVICE_PREVIEW_UDID` set |
| `install` | `ANDROID_SERIAL` set, `adb` on `PATH` | `DEVICE_PREVIEW_UDID` set |

The flow launches the app itself (`launchApp`) and gets its id as `${APP_ID}`,
so one flow serves both platforms even when the ids differ.

## Inputs

Each `action.yml` documents its inputs. The ones a project may need beyond the
template: `bootstrap-args` and `container-env` (Android), `xcode` (iOS, a
version prefix such as `26`), `memory` and `attempts` (Android).

## What to know

- **Android memory.** The emulated phone gets 4 GB (`memory`). With the
  default of its AVD, minima's emulator dropped its adb connection a few
  seconds into almost every flow ("device offline"); with 4 GB it stopped.
- **Android retries.** The flow gets three attempts and every one is logged. A
  flow that keeps passing only on a later attempt has a cause: look for it.
- **Why a flow failed.** After each failed attempt the job log prints the
  errors of Maestro's debug log.
- **iOS driver start.** Maestro gets five minutes to start its iOS driver, not
  its default two: a loaded hosted Mac can need more ("iOS driver not ready in
  time"). `MAESTRO_DRIVER_STARTUP_TIMEOUT` in the job's `env` overrides it.
- **Licences.** The Android action accepts the Android SDK licences inside its
  throwaway container. Nothing is published from it.
- **Secrets.** The actions need none. Do not pass any: screenshots and logs of
  a public repository are public.
- **Screenshots in the log.** They are also printed as base64, for sessions
  whose network cannot reach the artifact store.
- **macOS runners can be scarce.** GitHub cancels a job that no runner has
  picked up after about 15 minutes: the job shows as cancelled with no steps.
  Re-run it later; it says nothing about the app.
- **Not a device.** Gestures, performance and hardware features still need a
  real phone.

## Changing this repository

Every change is a pull request with a green
[CI](.github/workflows/ci.yml): it lints the scripts, tests them, and runs both
actions against the system Settings app. Renaming an input, a hook argument or
an environment variable breaks the projects at their next update: say so in the
pull request. Used by `foglietto`, `metra` and `minima`.

## Licence

[AGPL-3.0](LICENSE). Projects that use the actions keep their own licence.
