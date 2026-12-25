# Instructions for coding agents

[README.md](README.md) says what this repository is and how a project adopts
it. When you change it:

- Work on a branch and open a pull request; never push to `main`.
- Keep what is common here and what is specific in the project's hooks and
  workflow. Inputs, hook arguments, environment variables and the
  `DEVICE PREVIEW PNG` log markers are an interface: projects use them.
- Scripts that run on macOS (`lib/prepare.sh`, `lib/report.sh`, `lib/flow.sh`,
  `ios/`) must work with Bash 3.2 and BSD tools.
- Never interpolate `${{ }}` inside a `run` step: pass values through `env`.
- Pin downloads by version and SHA-256, third-party actions by commit.
- Before committing: `bash tests/run.sh` and shellcheck on every script.
- The two self-test jobs of `CI` are the proof that the actions work; then
  update the pinned commit in one project and look at its screenshots. Never
  claim a check you did not run.
- Update the templates and README.md in the same commit.
