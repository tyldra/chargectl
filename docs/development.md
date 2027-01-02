# Development notes

How local builds are signed, what CI runs for a change, and how to measure the
app and retake the README's pictures. Start with
[CONTRIBUTING.md](../CONTRIBUTING.md); [releasing.md](releasing.md) covers
releases.

## Signing

`install.sh` signs with a Developer ID or Apple Development certificate when one
is in your keychain (see [`scripts/signing.sh`](../scripts/signing.sh)); otherwise
the build is signed ad hoc. Releases are signed with the
[release certificate](releasing.md#the-release-certificate).

- **Ad hoc or release certificate:** Install Helper copies the helper to
  `/Library/PrivilegedHelperTools` and writes a launchd job to
  `/Library/LaunchDaemons` that runs that root-owned copy, with your
  administrator password. Without an Apple team, macOS ties a background
  item's approval to one build, so the Login Items route would stop the helper
  after every update; a launchd job keeps working. Login Items lists it as "Chargectl Service", the
  copy's file name, apart from Chargectl: macOS ties a launchd job to its app
  (`AssociatedBundleIdentifiers`) only when both are signed by the same Apple
  team. An update replaces the copy only when the new helper is signed with the
  release certificate; otherwise the app asks to install it again.
- **With a team:** Install Helper registers the helper with SMAppService. It is
  listed under Chargectl in Login Items, you turn it on once, and the approval
  carries over to updates. The helper only accepts the Chargectl app signed by
  the same team.

## What CI runs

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

The commands behind the stages of `./scripts/check.sh`:

| Stage | Command |
| --- | --- |
| Format | `xcrun swift-format lint --strict --recursive App Daemon Shared Tests Widgets` |
| Build | `./scripts/build.sh Release` |
| Test | `./scripts/test.sh` |
| Shell | The scripts' own tests (`scripts/*.test.sh`), then `shellcheck` on every tracked `*.sh` file |
| Workflows | `actionlint` and `zizmor` |
| Cask | `./scripts/check-cask.sh`: the Homebrew tap's `brew style` and `brew audit` on the cask |

Dependabot's pull requests merge by themselves once the checks pass, except a
major update, which a maintainer takes over: the auto-merge workflow comments
once on Dependabot's pull request, and the maintainer merges it or opens their
own pull request from that commit when the update needs more changes.
Dependabot is exempt from `protected-files` only while
every commit is its own signed one; once anyone else pushes to its pull
request, the exemption ends.

## When you change the app

- **A file, folder, preference key or launchd label it no longer uses:** if a
  released version created it, add it to `Leftovers.retired` in
  `Shared/Leftovers.swift` with the version that dropped it. Updates then
  remove it, and Uninstall and the cask's zap must cover it too.
- **New text:** it needs every language ([Translations](#translations)).
- **The dashboard or the menu bar:** [measure the CPU use](#cpu-use) and compare
  it with `main`.
- **Formatting:** `xcrun swift-format format --in-place --recursive App Daemon Shared Tests Widgets`
  fixes it.

`./scripts/check.sh` skips a stage whose tool is missing (`shellcheck`,
`actionlint`, `zizmor`, `brew`) and names it; in CI it fails.

## CPU use

Changes to the dashboard or the menu bar panel should not raise the app's CPU
use. `./scripts/measure-cpu.sh` builds the Debug app and measures it with
sample data whose watts and temperature change every second, as a real Mac's
do: each dashboard page in front, the window in the background, and the window
closed. It takes about two minutes and never takes the keyboard or moves the
mouse. The window comes forward without focus, on the Mac's own screen when
another display is connected; keep it uncovered while it runs. Compare the
Chargectl column with a run on `main`. The WindowServer column also counts
every other app on screen, so read it only as a rough guide.

## Screenshots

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

## Translations

The text lives in `App/Resources/*.xcstrings`, which Xcode opens as a table with a
column for each language. To correct a word, change it there and open a pull
request, or open an issue with the screen, the current words and better ones.

- Use the words macOS uses in that language, such as its names for System
  Settings and Login Items.
- Keep placeholders such as `%@` and `%lld`, and the `**` marks around figures.
- New text in the code needs every language. `TranslationTests` fails on a missing
  one.
- The helper writes English. `Shared/HelperText.swift` lists its messages, so the
  app can show them translated; add a new one there.
- To see a language without changing your Mac, run the debug app with
  `--demo -AppleLanguages "(de)"`.
