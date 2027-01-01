# Security policy

## Supported versions

Security fixes go into the newest release only. Chargectl checks for one every
hour and offers to install it; `brew upgrade --cask tyldra/tools/chargectl`
works too.

## Reporting a vulnerability

Do not report security vulnerabilities through public issues, discussions or
pull requests.

Report privately through
[GitHub private vulnerability reporting](https://github.com/tyldra/chargectl/security/advisories/new).
If you cannot use GitHub, email yogeshprasad098@gmail.com.

Include as much of the following as you can:

- The Chargectl version, or the commit you built.
- The type of issue and its impact.
- Step-by-step reproduction, proof of concept, or exploit code.
- Any known workaround.

## What to expect

- Acknowledgement within 7 days.
- An initial assessment, including severity, within 14 days.
- Progress updates until resolution.
- A fix and a GitHub Security Advisory. You are credited in the advisory
  unless you ask not to be.

This is a volunteer-maintained project; these are targets, not guarantees.

## Disclosure policy

The project follows coordinated disclosure. Please give maintainers a
reasonable time to release a fix, normally up to 90 days, before public
disclosure. Maintainers will agree a disclosure date with you.

## Verifying releases

Each release has build provenance attestations, signed by its release
workflow, and a SHA-256 checksum for each zip (`Chargectl-<version>.zip.sha256`,
`Chargectl.zip.sha256`). Releases after 0.3.12 also have `SHA256SUMS`, which
lists every file the release publishes, the disk image included. In the folder with the download:

```sh
shasum -a 256 --check --ignore-missing SHA256SUMS   # 0.3.12 and older: shasum -a 256 --check Chargectl.zip.sha256
gh attestation verify Chargectl.zip --repo tyldra/chargectl \
  --signer-workflow tyldra/chargectl/.github/workflows/release.yml
```

## What the helper can do

The helper, `Chargectl Service` (built from the `chargectld` target), ships inside
`Chargectl.app`. For builds without an Apple team, Install Helper copies it to
`/Library/PrivilegedHelperTools/Chargectl Service`, owned by root, and
installs a launchd daemon that runs that copy, with your administrator password.
launchd never runs the copy inside the app, because the app belongs to the user
who installed it and anything running as that user could replace it. Builds
signed with a team register the helper with SMAppService instead. Either way
launchd runs it as root. It can:

- switch wall power on and off and set the MagSafe LED through SMC keys;
- set macOS's charge limit, including writing PowerUIAgent's preferences;
- keep the Mac awake with a power assertion;
- read and write its own files in `/Library/Application Support/Chargectl`.

The app checks where `github.com/tyldra/chargectl/releases/latest` points for new
releases every hour. It offers or
installs only the release listed in `app.json` on the `feed` branch. The release
workflow signs that file only after a maintainer approves the run and after
checking the release's build provenance attestation (`scripts/sign-release.sh`).
The private key is stored only in the `feed` environment, which only `v*`
tags reach and which waits for that approval, and in the maintainer's
Keychain, so a pull request, a release page or another workflow can't give the
app a new version. Each signed file has a higher
number than the last and the app keeps the highest it has seen, so an older file
served again can't bring back a release that was withdrawn. Before installing, it
checks the zip against the SHA-256 in that file, verifies its code signature,
and requires the bundle identifier `com.tyldra.chargectl` and the expected
version. Releases signed with Chargectl's release certificate
(a self-signed code-signing certificate whose SHA-1 is built into the app and the
helper) must be signed with that certificate. Releases signed ad hoc prove only
that the app is intact, not who built it; for those, the signed checksum does.

When the app is updated, the helper copies the new helper over its root-owned
copy only if the new one is signed with the release certificate; the copy is
checked after it is made, in the root-owned folder. Otherwise the old helper keeps
running and the app asks to install the new one with the administrator password.

While its launchd plist is installed, the helper keeps a sudoers rule in
`/private/etc/sudoers.d/chargectl`, checked with `visudo` before it is moved in
place. It lets members of `admin` run exactly `launchctl enable` for the
helper's label and `launchctl bootstrap` for its root-owned plist without a
password, so the app can start the helper after a macOS update has moved it
aside. Removing the helper or uninstalling deletes the rule.

It accepts XPC connections only from the Chargectl app. When the build is signed
with a team, the app must carry the same team identifier; with the release
certificate, that certificate. Ad-hoc builds can only require the identifier
`com.tyldra.chargectl`, so any local process signed ad hoc with that identifier
can change charging behavior. Release builds carry no `get-task-allow`
entitlement, so other processes cannot attach to the app and speak as it. Clients cannot make the service run
commands or read other files. Reports that widen this boundary are in scope.
