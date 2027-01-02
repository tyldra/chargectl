# Contributing to Chargectl

Chargectl runs a root service that decides when a MacBook charges, so a mistake
can leave a battery past its limit or draining on the charger. Changes to how
charging is controlled must be tried on a real MacBook, not only in the tests.

The [Code of Conduct](CODE_OF_CONDUCT.md) applies everywhere the project
operates. Report security problems privately through [SECURITY.md](SECURITY.md).

## Before you start

- Search [existing issues](https://github.com/tyldra/chargectl/issues) first. If
  yours is there, add what you saw to it.
- A small fix can go straight to a pull request. For anything larger, find or
  open an issue and agree on the approach there before writing code.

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

`./scripts/check.sh` is what CI runs; `--list` shows the stages and
`./scripts/check.sh test` runs one. A stage whose tool is missing (`shellcheck`,
`actionlint`, `zizmor`, `brew`) is skipped and named here, and fails in CI. Fix
formatting with
`xcrun swift-format format --in-place --recursive App Daemon Shared Tests Widgets`.

`./scripts/install.sh` installs your build with its root service in place of the
Chargectl you have, and that build then controls how your Mac charges.
`./scripts/uninstall.sh` removes it with its settings and history.

[docs/development.md](docs/development.md) has the rest: how local builds are
signed, what CI runs for a change, measuring CPU use and retaking the README's
pictures.

## Make a change

- Fork the repository, branch from `main` and keep to one purpose.
- Add a test that fails without the change. Charging decisions live in
  `Shared/Control/ChargePolicy.swift` and are tested without hardware in `Tests/`.
- If the change stops using a file, folder, preference key or launchd label that
  a released version created, add it to `Leftovers.retired` in
  `Shared/Leftovers.swift` with the version that dropped it. Updates then remove
  it, and Uninstall and the cask's zap must cover it too.
- New text needs every language; [Translations](docs/development.md#translations) says
  how, and how to correct a word.
- After a dashboard or menu bar change, [measure the CPU use](docs/development.md#cpu-use)
  and compare it with `main`.
- Update the documentation. When users will notice, add a small file to
  [`changelog.d/`](changelog.d/README.md) that says what they now see: "Widgets
  no longer go blank after an update", not "kill the stale extension process".
  End it with `by @your-handle`, so the release credits you, and leave
  `CHANGELOG.md` alone. CI asks for the file on every `feat`, `fix` and `perf`; if users will not
  notice, put `No changelog:` and the reason on a line of the description instead.

## Open a pull request

Pull requests are squash merged and the title becomes the commit subject. Write
it as a [Conventional Commit](https://www.conventionalcommits.org/) that names
one change by its effect: `fix(helper): reconnect wall power on stop`, not
`fix: update helper code`. Keep it lowercase after the colon, with no period, and
under 64 characters where you can. The types are `feat`, `fix`, `docs`, `style`,
`refactor`, `perf`, `test`, `build`, `ci`, `chore` and `revert`. Mark a breaking
change with `!` and explain the migration in the description.

Fill in the template. For a charging change, say which Mac and macOS version you
used and what you saw. Link the issue with `Closes #<number>`, or `Refs` when you
fix part of it. If you continue someone else's pull request, say
`Based on #<number>` (or `Supersedes` or `Replaces`): the release credits people
from these links.

Every required check must pass. A maintainer will review, usually within a few
working days; after a week without an answer, a polite ping is welcome. Answer
review comments with new commits.

You are responsible for every line you submit, whatever tools you used: read it,
test it, and be able to explain it. Unreviewed generated output is closed. Remove
the `Co-authored-by` lines and "Generated with" notes that tools add.

## Files only maintainers change

A pull request from anyone not in [`.github/MAINTAINERS`](.github/MAINTAINERS)
fails the `protected-files` check when it touches one of these. Open an issue
describing the change instead.

- `.github/`, the license and the policy files, this one included, and the
  development and release notes in `docs/`.
- Agent instructions and settings, such as `AGENTS.md`.
- `project.yml`, the `.entitlements` files, and the scripts that check, build,
  sign and release.
- `packaging/` and `feed/`, which installs and updates read.

[`pull-requests.yml`](.github/workflows/pull-requests.yml) has the exact list.

## License

Contributions are under the project's [Apache-2.0 license](LICENSE), without
additional terms. Submit only work you have the right to license that way.
