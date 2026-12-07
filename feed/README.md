# Remote config

Chargectl reads `app.json` from the `feed` branch with every update check: hourly, on
wake and 10 seconds after launch. It keeps the last copy whose signature
checked out, so its prompts show right after a restart or an update.

What it can change without a release:

- **items:** a `prompt` (the card in the middle of the dashboard, like the
  update prompt) or a `banner` (top of every page), with a title, body,
  optional commands to copy or a link, and `later` or `done` dismissal.
- **flags:** `{"name": {"on": true}}`, read in code with
  `RemoteContent.shared.flag("name", default: false)`.
- **values:** `{"name": {"number": 30}}`, read with
  `RemoteContent.shared.value("name", default: 5)`.

- **release:** the version, and its zip's SHA-256, that the app offers and
  installs; it ignores any other. The release workflow's `feed` job writes and
  signs it once the maintainer approves the run; don't edit it by hand.

Items, flags and values can take `when`: `below` and `atLeast` (versions), `tapped` (a
Homebrew tap on the Mac), `installedFrom` (the tap Homebrew installed
Chargectl from) and `homebrew` (true or false). Items also take `until`.
Target narrowly, so people who already did the thing never see it.

Nothing in the file runs. A new kind of block or action needs a release.

The file's `serial` goes up with every signature, and `app` is "chargectl": the app
keeps the file with the highest number, so an older one served again changes
nothing. Going back to an earlier file takes a new signature; a revert alone
does nothing. `sign` raises `serial`. A file without either needs
`"serial": 0, "app": "chargectl",` first; `sign-release.sh` adds them.

Edits go to the `feed` branch, which takes pushes but no force push or
deletion. After any edit, sign it and push both files:

```sh
git worktree add ../chargectl-feed feed
swift scripts/remote-config.swift sign ../chargectl-feed/app.json
git -C ../chargectl-feed add app.json app.json.sig
git -C ../chargectl-feed commit -m "feed: <what changed>"
git -C ../chargectl-feed push origin feed
```

This folder on `main` is the copy versions up to 0.4.0 read. The release that
moves them to the `feed` branch is signed into it once by hand
(`./scripts/sign-release.sh <version>`); after that it stays as it is.

The test `theRepositorysFileIsSigned` fails when this folder's two files don't match. The
private key lives in the maintainer's login Keychain (service
`tyldra.remote-config`) and in the `release` environment as `FEED_SIGNING_KEY`; the app carries the public key in
`Shared/Remote/RemoteConfig.swift`.
