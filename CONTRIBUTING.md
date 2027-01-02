# Contributing to Chargectl

Chargectl runs a root service that decides when a MacBook charges. A mistake can
leave a battery past its limit, or draining on the charger, so a change to
charging must be tried on a real MacBook.

## Bug reports help most

Use the [bug form](https://github.com/tyldra/chargectl/issues/new/choose) and
include your settings and the lines from the Logs page around the time it
happened. One problem per issue. If it is already reported, add what you saw
there instead.

## Pull requests

Send one for a bug you hit, or for a word that reads wrong in your language.
Open an issue and wait for a yes before a new feature, a new dependency, or
changing how something already behaves.

A pull request can follow every rule here and still be closed.

## Write it yourself

Use whatever tools you like. You answer for every line: read it, run it and be
able to explain it. Write the issue, the description and your replies yourself,
and keep them short; translation help is fine. These are closed without a long
explanation: a problem you never hit or reproduced, code you can't explain, and
anything an unattended agent opened.

## Set up

You need an Apple silicon Mac on macOS 27, Xcode 27 and XcodeGen.

```sh
brew install xcodegen
git clone https://github.com/tyldra/chargectl.git
cd chargectl
./scripts/check.sh
```

`./scripts/check.sh` runs what CI runs; `--list` shows the stages.

### Try it on your Mac

`./scripts/install.sh` puts your build and its root service in place of the
Chargectl you have, and that build then controls how your Mac charges.
`./scripts/uninstall.sh` removes it with its settings and history.

## The change

- Branch from `main`, one purpose.
- Add a test that fails without the change, or say why there is none. Charging
  decisions are in `Shared/Control/ChargePolicy.swift` and are tested without
  hardware.
- For a charging change, say which Mac and macOS you tried it on and what you
  saw.
- New text, a file or setting the app no longer uses, and dashboard changes each
  need [one more step](docs/development.md#when-you-change-the-app).
- If users will notice, add a line to `CHANGELOG.md` under Unreleased: what they
  now see ("Widgets no longer go blank after an update", not "kill the stale
  process"), ending in the pull request link and `by @your-handle`. CI asks for
  it on every `feat`, `fix` and `perf`; if users won't notice, write
  `No changelog: <reason>` in the description.
- Title it `type(scope): summary`, such as
  `fix(helper): reconnect wall power on stop`: one change by its effect,
  lowercase, at most 64 characters. It becomes the commit. The types are `feat`,
  `fix`, `docs`, `style`, `refactor`, `perf`, `test`, `build`, `ci`, `chore` and
  `revert`; `!` marks a breaking change
  ([Conventional Commits](https://www.conventionalcommits.org/)).
- Link the issue with `Closes #<number>`, `Refs` for part of it, or `Based on`
  when you continue someone's pull request. The release credits people from
  these links.

## Files only maintainers change

The `protected-files` check fails a pull request from anyone not in
[`.github/MAINTAINERS`](.github/MAINTAINERS) that touches `.github/`, the
license and policy files, agent instructions, `project.yml`, the entitlements,
or the scripts that check, build and release. Open an issue instead. The exact
list is in [`pull-requests.yml`](.github/workflows/pull-requests.yml).

## Conduct, security, license

The [Code of Conduct](CODE_OF_CONDUCT.md) applies. Report security problems as
[SECURITY.md](SECURITY.md) says. Contributions are under [Apache-2.0](LICENSE);
send only work you have the right to license that way.
