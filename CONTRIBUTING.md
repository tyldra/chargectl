# Contributing to Chargectl

## Before you start

- Read the [Code of Conduct](CODE_OF_CONDUCT.md). It applies everywhere the
  project operates.
- Search [existing issues](https://github.com/tyldra/chargectl/issues) first.
- For anything larger than a small fix, find or open an issue and agree on the
  approach there before writing code.
- Report security problems privately through [SECURITY.md](SECURITY.md), never
  in a public issue.
- Issues labelled `good first issue` and `help wanted` are ready for outside
  contributors.

## Set up

You need an Apple silicon Mac on macOS 27, Xcode 27 and XcodeGen. CI builds with
the Xcode and XcodeGen versions [`scripts/env.sh`](scripts/env.sh) names, and the
build scripts say when yours differ.

```sh
brew install xcodegen
git clone https://github.com/tyldra/chargectl.git
cd chargectl
./scripts/check.sh
```

`./scripts/install.sh` installs your build with its root service, so you can
try it on your own Mac. `./scripts/uninstall.sh` removes it again.

### Signing

`install.sh` signs with a Developer ID or Apple Development certificate when one
is in your keychain (see [`scripts/signing.sh`](scripts/signing.sh)); otherwise
the build is signed ad hoc. Releases are signed with the release certificate.

- **Ad hoc or release certificate:** Install Helper copies the helper to
  `/Library/PrivilegedHelperTools` and writes a launchd job to
  `/Library/LaunchDaemons` that runs that root-owned copy, with your
  administrator password. Without an Apple team, macOS ties a background
  item's approval to one build, so the Login Items route would stop the helper
  after every update; a
  launchd job keeps working. Login Items lists it as "Chargectl Service", the
  copy's file name, apart from Chargectl: macOS ties a launchd job to its app
  (`AssociatedBundleIdentifiers`) only when both are signed by the same Apple
  team. An update replaces the copy only when the new helper is signed with the
  release certificate; otherwise the app asks to install it again.
- **Release certificate:** `./scripts/make-release-certificate.sh <folder>`
  creates a self-signed code-signing certificate and prints the commands that
  store it as secrets of the `release` environment, which only `v*` tags may
  use. Releases are then signed with it,
  its SHA-1 is built into the app and the helper, and updates replace the helper
  without a password. Keep the `.p12` and its password private and backed up:
  a new certificate makes everyone update by hand once. The release
  workflow fails in this repository when the secrets are missing or hold a
  different certificate (the `sign` job in
  [`release.yml`](.github/workflows/release.yml)).
- **With a team:** Install Helper registers the helper with SMAppService. It is
  listed under Chargectl in Login Items, you turn it on once, and the approval
  carries over to updates. The helper only accepts the Chargectl app signed by
  the same team.

## Make a change

1. Fork the repository and create a branch from `main`.
2. Keep the change focused on one purpose. Split unrelated work into separate
   pull requests.
3. Add or update tests that prove the change. Charging decisions live in
   `Shared/Control/ChargePolicy.swift` and are tested without hardware in
   `Tests/`.
   If the change stops using a file, folder, preference key or launchd label that
   a released version created, add it to `Leftovers.retired` in
   `Shared/Leftovers.swift` with the version that dropped it. Updates then remove
   it, and Uninstall and the cask's zap must cover it too (`UninstallCleanupTests`
   checks).
4. Update documentation, and add a line to `CHANGELOG.md` under `Unreleased`
   when behavior visible to users changes. Write what a user now sees, not how
   the code changed: "Widgets no longer go blank after an update", not "kill the
   stale extension process". End it with your pull request link and
   `by @your-handle`, so the release credits you in its Contributors list.
5. Run the full local check, which is the same entry point CI runs:

   ```sh
   ./scripts/check.sh
   ```

   `./scripts/check.sh --list` shows the stages and `./scripts/check.sh test`
   runs one. A stage whose tool is missing (`shellcheck`, `actionlint`,
   `zizmor`, `brew`) is skipped and named; CI runs `--all`, where a skip
   fails. The commands behind the stages:

   | Stage | Command |
   | --- | --- |
   | Format | `xcrun swift-format lint --strict --recursive App Daemon Shared Tests Widgets` |
   | Build | `./scripts/build.sh Release` |
   | Test | `./scripts/test.sh` |
   | Shell | `scripts/ci-scope.test.sh`, then `shellcheck` on every tracked `*.sh` file |
   | Workflows | `actionlint` and `zizmor` |
   | Cask | `./scripts/check-cask.sh`: the Homebrew tap's `brew style` and `brew audit` on the cask |

   Fix formatting with `xcrun swift-format format --in-place --recursive App Daemon Shared Tests Widgets`.

   CI runs only what your change needs (`scripts/ci-scope.sh` decides). A
   docs-only pull request skips the macOS build. A Swift change runs only the
   test suites it reaches: the suites that name a type it declares, directly or
   through the Shared and Daemon files that use it. App and widget code isn't
   in the test target, so changing only that builds the tests without running
   them. Changes to `project.yml`, the test scripts or the CI wiring run
   everything, and so does every push to `main`. So does a file in none of the
   script's lists: when you add a new kind of file, add it to the list for what
   reads it, with a case in `scripts/ci-scope.test.sh`. To see what CI will pick
   for your branch, run `./scripts/ci-scope.sh areas origin/main` and
   `./scripts/ci-scope.sh tests origin/main`.

Changes to how charging is controlled must also be tried on a real MacBook.
Say in the pull request which Mac and macOS version you used and what you saw.

Changes to the dashboard or the menu bar panel should not raise the app's CPU
use. `./scripts/measure-cpu.sh` builds the Debug app and measures it with
sample data whose watts and temperature change every second, as a real Mac's
do: each dashboard page in front, the window in the background, and the window
closed. It takes about two minutes and never takes the keyboard or moves the
mouse. The window comes forward without focus, on the Mac's own screen when
another display is connected; keep it uncovered while it runs. Compare the
Chargectl column with a run on `main`. The WindowServer column also counts
every other app on screen, so read it only as a rough guide.

### Screenshots

The README's pictures come from a Debug build with sample data, so they need no
helper. Update them when the app's look changes:

- **Pages and setup:** `./scripts/build.sh Debug`, then
  `./scripts/screenshots.sh`. It writes every dashboard page and the first
  setup step, in dark and light, to `docs/assets/screenshots`. Windows open on
  your sharpest screen, so use a Retina display.
- **Widgets:** `"$TMPDIR/Chargectl-DerivedData/Build/Products/Debug/Chargectl.app/Contents/MacOS/Chargectl" --render-design <folder> --only readme-widgets`,
  then copy `readme-widgets-dark.png` and `readme-widgets-light.png` to
  `docs/assets/screenshots/widgets-dark.png` and `widgets-light.png`.
- **Menu bar panel:** run the Debug build with `--demo`, open the panel, press
  ⌘⇧4 then Space, and click the panel. Save it as `menu-bar.png`.
- **App icon:** after editing `App/Resources/AppIcon.icon` in Icon Composer,
  export the README's copy with Icon Composer's `ictool`, then pad it to the
  macOS icon grid:

  ```sh
  "$(xcode-select -p)/../Applications/Icon Composer.app/Contents/Executables/ictool" \
    App/Resources/AppIcon.icon --export-image --output-file /tmp/icon.png \
    --platform macOS --rendition Default --width 103 --height 103 --scale 2
  magick /tmp/icon.png -background none -gravity center -extent 256x256 docs/assets/icon.png
  ```

## Commit messages and pull request titles

This project uses [Conventional Commits](https://www.conventionalcommits.org/).
Pull requests are squash merged and the pull request title becomes the commit
subject, so the title should follow the format:

```text
type(optional-scope): short imperative description
```

Name one change by its effect: `fix(helper): reconnect wall power on stop`,
not `fix: update helper code`. A title with two actions describes two
changes; split them. Keep it lowercase after the colon, with no period, and
under 64 characters where you can.

Allowed types: `feat`, `fix`, `docs`, `style`, `refactor`, `perf`, `test`,
`build`, `ci`, `chore`, `revert`. Mark breaking changes with `!` after the type
or scope and explain the migration in the body.

## Files only maintainers change

Only the maintainers in [`.github/MAINTAINERS`](.github/MAINTAINERS) change
these. A pull request from anyone else that
touches one fails the `protected-files` check and cannot merge, whatever its
review says. Open an issue describing the change instead.

- `.github/`: workflows, issue forms, the pull request template and Dependabot.
- `LICENSE`, `SECURITY.md`, `CODE_OF_CONDUCT.md`, `CONTRIBUTING.md` and other
  policy files, also under `docs/`.
- `AGENTS.md`, `CLAUDE.md`, `GEMINI.md`, `.claude/`, `.agents/`, `.cursor/` and
  `.mcp.json`, in any folder: agent instructions and settings.
- `scripts/check.sh`, `scripts/ci-scope.*` and the scripts they run
  (`build.sh`, `test.sh`, `env.sh`, `generate.sh`), which decide what CI
  checks, and `project.yml`, which sets how the app is built and signed.
- The release and signing scripts: `package.sh`, `signing.sh`, `version.sh`,
  `make-release-certificate.sh`, `cask.sh`,
  `check-cask.sh`, `release-notes.sh`, `credits.sh`, `e2e-test.sh`,
  `disk-image.sh`, `sign-release.sh`, `install-script.sh` and `remote-config.swift` in `scripts/`.
- `packaging/`, the installer that `curl | sh` installs run and the look of the
  disk image.
- `feed/`, which says what versions up to 0.4.0 show and install. Newer
  versions read the `feed` branch, which only maintainers can push to.
- The `.entitlements` files, which set what the app and widgets may do.

## Pull requests

- Name the issue your change resolves, if there is one, in the description:
  `Closes #<number>`. For anything beyond a small fix, open or find the issue
  first, so the change is agreed before you build it.
- Dependabot's pull requests merge by themselves once the checks pass, except a
  major update, which a maintainer takes over: the auto-merge workflow comments
  once on Dependabot's pull request, and the maintainer merges it or opens their
  own pull request from that commit when the update needs more changes.
  Dependabot is exempt from `protected-files` only while
  every commit is its own signed one; once anyone else pushes to its pull
  request, the exemption ends.
- Maintainers link issues too, and use `Refs #<number>` for an issue a change
  fixes only in part. If a change continues someone else's pull request, say
  `Based on #<number>` (or `Supersedes` or `Replaces`). The release uses
  these links to credit whoever reported the problem or started the work.
- Fill in the pull request template, including how you verified the change.
- Keep pull requests small; they are reviewed faster and more thoroughly.
- All required checks must pass before merge.
- A maintainer will review, usually within a few working days. If there is no
  response after a week, a polite ping on the pull request is welcome.
- Answer review comments with new commits; the history is squashed on merge.

## Releasing

1. Set `MARKETING_VERSION` in [`project.yml`](project.yml) and move the
   `Unreleased` entries in [`CHANGELOG.md`](CHANGELOG.md) under the new version.
   Add a one-sentence summary in bold, and keep `### Action needed` ("None.
   This release needs no changes from you." when there is nothing to do).
2. Open that as a pull request titled `chore: release <version>`, merge it, and
   once `ci` passes on `main`, run the release workflow by hand on `main` (a
   dry run).
3. Tag the merged `chore: release <version> (#N)` commit, signed. The release
   stops on a tag GitHub doesn't show as Verified, on any other commit, or on a
   commit whose `ci` check has not passed:

   ```sh
   git tag -s v0.2.0 -m "Chargectl 0.2.0" && git tag -v v0.2.0 && git push origin v0.2.0
   ```
4. Approve the release run's `feed` job (Review deployments on the run's page
   or in GitHub Mobile), the only step that waits. It signs the release into
   `app.json` on the `feed` branch; until then apps don't offer it.
5. Once, for the first release after 0.4.0: 0.4.0 and older read
   `feed/app.json` on `main`, so sign the published release into it too with
   `./scripts/sign-release.sh <version>` and land the two files by pull request.

The [release workflow](.github/workflows/release.yml) runs on GitHub's
runners, Linux for everything that doesn't need a Mac. On Linux it checks that
the tag matches `project.yml`, the release notes and credits, and the cask; on
macOS it runs the tests and builds `Chargectl-<version>.zip` without any secret.
A separate macOS job in the `release` environment checks out
nothing and signs that zip with the release certificate. Then, in a job with no
secrets, `scripts/disk-image.sh` makes the disk image from that zip and
`scripts/e2e-test.sh` tests both as users get them:
it checks the signatures, versions and certificate of the app, its helper and
its widgets, then installs the zip through the cask, opens the app, and
uninstalls it with `--zap`, checking nothing is left. Then it installs it again
and runs the cleanup Settings › Uninstall Chargectl starts after the app quits,
detached as the app starts it, checking that it outlives the app and leaves
nothing behind. A separate Linux job,
which runs no project code, checks `SHA256SUMS` and attests every file. Then
the workflow publishes the release with notes from the changelog, downloads it
again to check the checksums and that each attestation comes from this
workflow on this tag, and opens a pull request that updates the cask in
[tyldra/homebrew-tools](https://github.com/tyldra/homebrew-tools).
Running the workflow by hand from the Actions tab is a dry run: the same checks
build, signing and end-to-end test, without publishing. It signs with a
certificate made for that run and never uses the `release` or `feed` environment,
so it runs on any branch. `./scripts/package.sh` builds the same
zip locally, and `./scripts/e2e-test.sh dist/Chargectl-<version>.zip` runs the
unpacked checks on it. The install, open and uninstall part runs only on a
GitHub Actions runner: on your Mac it would replace your copy of Chargectl and
delete its settings and history.

### Maintainer commands

Run these only for a release, and only when asked.

- `./scripts/package.sh` builds the release zip;
  `./scripts/e2e-test.sh dist/Chargectl-<version>.zip` checks its signatures,
  versions and certificate.
- `./scripts/disk-image.sh dist/Chargectl-<version>.zip` makes the disk image
  beside the zip. Its window is drawn in `packaging/dmg/background.html`; after a
  change there, `./scripts/dmg-background.sh` (needs Chrome) redraws
  `background.tiff`.
- `./scripts/credits.sh <version>` checks that the version's changelog entries
  credit everyone who did real work: authors, reporters, co-authors, earlier
  pull requests.
- `swift scripts/remote-config.swift sign <feed checkout>/app.json` signs
  `app.json` on the `feed` branch after an edit, with the key in the
  maintainer's login Keychain; pushing that branch publishes
  ([`feed/README.md`](feed/README.md)).
- To approve the release run's `feed` job from the command line, call
  `gh api -X POST repos/tyldra/chargectl/actions/runs/<run>/pending_deployments`
  with the `feed` environment's id and `state=approved`.
- To take a release back, run
  `./scripts/sign-release.sh <previous version> <feed checkout>/app.json`, then
  push the `feed` branch.
- `./scripts/screenshots.sh` retakes the README screenshots after
  `./scripts/build.sh Debug` (see Screenshots above).
- `gh workflow run release.yml --ref <branch>` dry-runs the release workflow:
  everything but publishing, signed with a certificate made for that run.

## Licensing

Contributions are licensed under the project license, Apache-2.0 (see
[LICENSE](LICENSE)), without additional terms. Submit only work you have the
right to license that way.

## Your responsibility

Whatever tools you use, you are responsible for every line you submit: read it,
test it, and be able to explain it. Unreviewed generated output is closed.
Commits and pull requests carry no tool credit: remove the `Co-authored-by`
lines, "Generated with" notes and similar that tools add by default. Coding
agents follow [AGENTS.md](AGENTS.md).
