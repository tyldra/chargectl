# AGENTS.md

Instructions for AI coding agents working in Chargectl. Humans should read
[CONTRIBUTING.md](CONTRIBUTING.md); this file is the agent-facing summary.
The user's instructions in the conversation override this file.

## Project

A macOS menu bar app and root service that keep a MacBook's battery at a
charge limit.

Stack: Swift 5 language mode, SwiftUI and AppKit, XcodeGen, Swift Testing.
Default actor isolation is `MainActor` with complete strict concurrency.
macOS 27 and Xcode 27 only (`scripts/env.sh` refuses any other Xcode).

Profile: public, collaboration on, a Mac app. Release channels: a Homebrew
cask, `install.sh` for `curl | sh` (`packaging/install.sh`, filled in by
`scripts/install-script.sh`) and the zip on each release, also as
`Chargectl.zip`, whose link always gets the newest. The app updates itself.

## Skills

Before working in an area below, load the matching skill if your setup has it.
Everyday skills (Git, GitHub, CI and releases, writing, this file) come from
your own setup, not this table. Human contributors do not need them.

| Work | Skill |
| --- | --- |
| Any non-trivial code change: design, implementation, debugging | `engineering-judgment` |
| Swift, SwiftUI, AppKit, XPC, concurrency, Xcode and XcodeGen | `swift-development` |
| Dashboard, menu bar panel and widgets: look, layout, color, wording | `design` plus `swift-development` |
| Reviewing a diff, branch or pull request | `code-review` plus `swift-development` |

## Commands

| Purpose | Command |
| --- | --- |
| Generate the Xcode project | `./scripts/generate.sh` |
| Build | `./scripts/build.sh Release` |
| Test | `./scripts/test.sh` (some suites: `CHARGECTL_TEST_SUITES='ChargePolicyTests' ./scripts/test.sh`) |
| The jobs and test suites CI picks for your branch | `./scripts/ci-scope.sh areas origin/main`, `./scripts/ci-scope.sh tests origin/main` |
| Everything CI runs | `./scripts/check.sh` (`--list` shows stages; one stage: `./scripts/check.sh test`). A missing tool (`shellcheck`, `actionlint`, `zizmor`, `brew`) is skipped and named; CI runs `--all`, where a skip fails |
| Format check; fix formatting | `xcrun swift-format lint --strict --recursive App Daemon Shared Tests Widgets`; `xcrun swift-format format --in-place --recursive App Daemon Shared Tests Widgets` |
| Package a release zip | `./scripts/package.sh` |
| Check a release zip: signatures, versions, certificate | `./scripts/e2e-test.sh dist/Chargectl-<version>.zip` |
| Check that a version's changelog entries credit everyone who did real work: authors, reporters, co-authors, earlier pull requests | `./scripts/credits.sh <version>` |
| Sign `app.json` on the `feed` branch after editing it, then push it there (key in the maintainer's login Keychain; pushing publishes, so only when the user asks) | `swift scripts/remote-config.swift sign <feed checkout>/app.json` (`feed/README.md`) |
| Let apps update to a release: approve the release run's `feed` job, which signs it into the `feed` branch (a request to release that version covers it) | Review deployments on the run, or `gh api -X POST repos/tyldra/chargectl/actions/runs/<run>/pending_deployments` with the `feed` environment's id and `state=approved`. The first release after 0.4.0 is also signed into `feed/app.json` on `main` once (CONTRIBUTING.md, Releasing) |
| Take a release back (only when the user asks) | `./scripts/sign-release.sh <previous version> <feed checkout>/app.json`, then push the `feed` branch |
| Retake the README screenshots | `./scripts/screenshots.sh` (after `./scripts/build.sh Debug`; see CONTRIBUTING.md) |
| Render the dashboard pages, menu bar panel and widgets to PNG files, light and dark, with sample data | `"${TMPDIR:-/tmp}/Chargectl-DerivedData/Build/Products/Debug/Chargectl.app/Contents/MacOS/Chargectl" --render-design <folder> --only <name prefix>` after `./scripts/build.sh Debug`. It never talks to the helper; shot names are in `App/Debug/DesignRender.swift` |
| Measure the app's CPU with sample data, page by page, without taking the keyboard or mouse | `./scripts/measure-cpu.sh` (or `./scripts/measure-cpu.sh <Chargectl.app>` for another Debug build). Run it after dashboard or menu bar changes |
| Dry-run the release workflow: checks and the unsigned build, nothing signed or published (only when the user asks) | `gh workflow run release.yml --ref <branch>` |

The build and test scripts regenerate the Xcode project from `project.yml`
first, so edit `project.yml`, never the generated `.xcodeproj`.

While iterating, run only the suites your change reaches, as CI does for a pull
request:

```sh
CHARGECTL_TEST_SUITES="$(./scripts/ci-scope.sh tests origin/main | cut -d= -f2)" ./scripts/test.sh
```

A new kind of file goes in a list in `scripts/ci-scope.sh` with a case in
`scripts/ci-scope.test.sh`. A path that no list names makes CI run every check.

Run `./scripts/check.sh` once before saying the work is done.

## Version control and limits

Commits, pushes of a work branch, pull requests, merges through the required
checks and issue work follow the user's git policy, in the conversation or in
their own agent files (for example an automatic mode); where there is none, ask
first. Add no AI attribution anywhere: no `Co-authored-by` or `Assisted-by`
naming a model, no "Generated with" lines. Strip any a tool adds.

Only when the user asks in this conversation:

- Tags and releases. A `v*` tag publishes a release. Tag only the
  `chore: release X.Y.Z (#N)` commit, and never move or delete a published tag.
- Force pushes, rewrites of pushed history and deletions (branches other than
  your own merged one, tags, releases, files you did not create). Undo a merged
  change with `git revert`, a `revert:` subject naming what it undoes and a
  body saying why.
- Repository settings, rulesets, labels, secrets, visibility and other changes
  to GitHub state (`gh repo edit`, `gh label`, `gh release create`,
  `gh secret`, `gh api -X POST|PUT|PATCH|DELETE`).

Never:

- Push straight to `main`: changes land only by pull request, so "push to
  main" means push a branch and open one. A squash merge passes
  `--subject "<title> (#<number>)"` and `--body`.
- Merge a pull request that adds shared workflows, self-hosted runners or new
  release jobs. It is a design and waits for the maintainer's approval.
- Run `./scripts/install.sh`, `./scripts/uninstall.sh` or `./scripts/run.sh`
  unless the user asks. They change how the Mac charges.
- Run `scripts/e2e-test.sh` with `CHARGECTL_E2E_INSTALL=1` and CI variables
  set: its install part replaces `/Applications/Chargectl.app` and its zap
  deletes the user's settings, history and helper. Only the release workflow
  runs it.
- Write SMC keys or PowerUIAgent preferences outside the app.
- Print or upload secrets, such as the release certificate's `.p12` or its
  password.
- Edit the files CONTRIBUTING lists under "Files only maintainers change",
  unless you work for a maintainer: the `protected-files` check fails them.

## Where things live

| Path | Contents |
| --- | --- |
| `App/` | Menu bar app: dashboard pages, menu bar panel, XPC client |
| `App/Resources/AppIcon.icon` | The app icon, an Icon Composer document (Xcode › Open Developer Tool › Icon Composer) with SVG layers |
| `Daemon/` | `Chargectl Service` (target `chargectld`): control loop, SMC and macOS limit adapters, XPC service |
| `Widgets/` | Widget extension: widgets for every size, Control Center controls; `Widgets/Views` is also drawn by the app for design renders |
| `Shared/` | Code built into both: SMC access, battery readings, `ChargePolicy`, XPC models |
| `Tests/` | Swift Testing suites (`ChargectlTests` target). The target builds `Shared` and `Daemon` only; `App` and `Widgets` are not in it, so testable logic belongs in `Shared` |
| `scripts/` | Build, test, install, uninstall and `check.sh` |
| `project.yml` | XcodeGen spec; the `.xcodeproj` is generated and not committed |
| `.github/` | Workflows (CI and tag-triggered release) and templates |

## Conventions

- Charging decisions belong in `ChargePolicy`, which is pure and tested. The
  daemon only reads hardware and applies decisions.
- Helper lifecycle logic that can be tested (when to install, replace, restart
  or remove the helper) belongs in `Shared`, where the test target reaches it.
- Log what the hardware did (`PowerObserver`) separately from what Chargectl
  decided.
- A change that stops using a file, folder, preference key or label a released
  version created adds it to `Leftovers.retired` (`Shared/Leftovers.swift`)
  with the version that dropped it, in the same pull request. Updates remove
  it; Uninstall, `scripts/uninstall.sh` and the cask's zap in `scripts/cask.sh`
  must cover it too.
- Conventional commits: `type(scope?): description`. Pull requests are squash
  merged with the PR title as the commit subject.
- A pull request names the issue it resolves, if there is one, with
  `Closes #<n>`. Open no issue just for a pull request.
- Keep changes focused; do not reformat or refactor unrelated code.
- Pin GitHub Actions to full commit SHAs with the tag in a trailing comment.
- Add a `CHANGELOG.md` entry under `Unreleased` for user-visible changes: what a
  user now sees, not how the code changed, ending with the pull request link.
  The section order is in the comment at the top of `CHANGELOG.md`; it becomes
  the release notes.

## Proving a change

A change is done when:

1. `./scripts/check.sh` passes locally.
2. New behavior has a test that fails without the change, and every fix has a
   regression test, or the pull request says why it cannot.
3. The pull request says what changed, why, and what was tested and not tested
   beyond CI, with the commands and, for charging changes, the Mac and macOS
   version it ran on.
