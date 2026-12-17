# AGENTS.md

Chargectl: a macOS menu bar app and root service that keep a MacBook's battery
at a charge limit. Humans read [CONTRIBUTING.md](CONTRIBUTING.md). The user's
instructions in the conversation override this file.

Profile: public, collaboration on, a Mac app. Release channels: a Homebrew
cask, `install.sh` for `curl | sh` (`packaging/install.sh`, filled in by
`scripts/install-script.sh`) and the zip on each release, also as
`Chargectl.zip`, whose link always gets the newest. The app updates itself.

Stack: Swift 5 language mode, SwiftUI and AppKit, XcodeGen, Swift Testing.
Default actor isolation is `MainActor` with complete strict concurrency.
macOS 27 and Xcode 27 only (`scripts/env.sh` refuses any other Xcode).

## Commands

- `./scripts/generate.sh`: generate the Xcode project. The build and test
  scripts do it first: edit `project.yml`, never the generated `.xcodeproj`.
- `./scripts/build.sh Release`: build.
- `./scripts/test.sh`: test. One suite:
  `CHARGECTL_TEST_SUITES='ChargePolicyTests' ./scripts/test.sh`. The suites CI
  runs for your branch:
  `CHARGECTL_TEST_SUITES="$(./scripts/ci-scope.sh tests origin/main | cut -d= -f2)" ./scripts/test.sh`.
- `./scripts/ci-scope.sh areas origin/main`: the jobs CI picks for your branch.
  A new kind of file goes in a list in `scripts/ci-scope.sh` with a case in
  `scripts/ci-scope.test.sh`; a path no list names makes CI run every check.
- `./scripts/check.sh`: everything CI runs, once before reporting done
  (`--list` shows stages; one stage: `./scripts/check.sh test`). A missing tool
  (`shellcheck`, `actionlint`, `zizmor`, `brew`) is skipped and named; CI runs
  `--all`, where a skip fails.
- `xcrun swift-format format --in-place --recursive App Daemon Shared Tests Widgets`:
  fix formatting (`lint --strict` checks it).
- `"${TMPDIR:-/tmp}/Chargectl-DerivedData/Build/Products/Debug/Chargectl.app/Contents/MacOS/Chargectl" --render-design <folder> --only <name prefix>`
  after `./scripts/build.sh Debug`: render the dashboard pages, menu bar panel
  and widgets to PNG files, light and dark, with sample data. It never talks to
  the helper; shot names are in `App/Debug/DesignRender.swift`.
- `./scripts/measure-cpu.sh` (or `./scripts/measure-cpu.sh <Chargectl.app>`):
  the app's CPU with sample data, page by page, without taking the keyboard or
  mouse. Run it after dashboard or menu bar changes.

Release-only commands (packaging and checking a zip, credits, signing
`app.json`, approving the feed, rolling a release back, README screenshots,
the release dry run) are in CONTRIBUTING.md, Releasing. Run them only when the
user asks.

## Rules

- Never run `./scripts/install.sh`, `./scripts/uninstall.sh` or
  `./scripts/run.sh` unless the user asks: they change how the Mac charges.
- Never run `scripts/e2e-test.sh` with `CHARGECTL_E2E_INSTALL=1` and CI
  variables set: its install part replaces `/Applications/Chargectl.app` and its
  zap deletes the user's settings, history and helper. Only the release
  workflow runs it.
- Never write SMC keys or PowerUIAgent preferences outside the app.
- Never print or upload secrets, such as the release certificate's `.p12` or its
  password.
- Pushing the `feed` branch publishes to every install: only when the user asks.
- Tag only the `chore: release X.Y.Z (#N)` commit; never move or delete a
  published tag. Undo a merged change with `git revert`, a `revert:` subject
  naming what it undoes and a body saying why.
- A pull request that adds shared workflows, self-hosted runners or new release
  jobs is a design: leave it unmerged until the maintainer approves.
- Do not edit the files CONTRIBUTING lists under "Files only maintainers
  change" unless you work for a maintainer: the `protected-files` check fails
  them.

## Where things live

- `App/`: menu bar app, dashboard pages, menu bar panel, XPC client.
  `App/Resources/AppIcon.icon` is an Icon Composer document with SVG layers.
- `Daemon/`: `Chargectl Service` (target `chargectld`): control loop, SMC and
  macOS limit adapters, XPC service.
- `Widgets/`: widget extension; `Widgets/Views` is also drawn by the app for
  design renders.
- `Shared/`: code built into both: SMC access, battery readings,
  `ChargePolicy`, XPC models.
- `Tests/`: Swift Testing suites. The `ChargectlTests` target builds `Shared`
  and `Daemon` only, not `App` or `Widgets`, so testable logic belongs in
  `Shared`.

## Conventions

- Charging decisions belong in `ChargePolicy`, which is pure and tested. The
  daemon only reads hardware and applies decisions.
- Helper lifecycle logic that can be tested (when to install, replace, restart
  or remove the helper) belongs in `Shared`.
- Log what the hardware did (`PowerObserver`) separately from what Chargectl
  decided.
- A change that stops using a file, folder, preference key or label a released
  version created adds it to `Leftovers.retired` (`Shared/Leftovers.swift`)
  with the version that dropped it, in the same pull request. Updates remove
  it; Uninstall, `scripts/uninstall.sh` and the cask's zap in `scripts/cask.sh`
  must cover it too.
- Conventional commits: `type(scope?): description`. Pull requests are squash
  merged with the PR title as the commit subject, and changes reach `main`
  only that way.
- Keep changes focused; do not reformat or refactor unrelated code.
- Pin GitHub Actions to full commit SHAs with the tag in a trailing comment.
- Add a `CHANGELOG.md` entry under `Unreleased` for user-visible changes: what a
  user now sees, not how the code changed, ending with the pull request link.
  The section order is in the comment at the top of the file.

## Proving a change

`./scripts/check.sh` passes. New behavior has a test that fails without the
change, and every fix has a regression test, or the pull request says why it
cannot. The pull request says what was tested beyond CI, with the commands and,
for charging changes, the Mac and macOS version.

## Skills

| Work | Skills |
| --- | --- |
| Swift, SwiftUI, AppKit, XPC, concurrency, Xcode and XcodeGen | `swift`, `engineering` |
| Dashboard, menu bar panel and widgets: look, layout, color, wording | `design`, `swift` |
| App icon (`App/Resources/AppIcon.icon`), README screenshots (`docs/assets/`) | `brand`, `design` |
| The helper's XPC interface, SMC access, signing keys and release secrets | `security`, `swift` |
| Reviewing a change | `code-review` |
| Commits and branches | `git` |
| Pull requests, issues, Actions runs | `github` |
| Repository settings, README, community files | `github-repo` |
| `scripts/check.sh`, `ci.yml` | `ci` |
| Versions, tags, `release.yml`, the cask, `install.sh`, the `feed` branch | `release` |
| `CHANGELOG.md`, CONTRIBUTING, README, this file | `writing`, `agent-instructions` |

Git, GitHub, releases and attribution: the user's global policy.
