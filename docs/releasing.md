# Releasing

For maintainers. Only they can push a release tag and approve the `feed` job.

1. Set `MARKETING_VERSION` in [`project.yml`](../project.yml) and move the
   `Unreleased` entries in [`CHANGELOG.md`](../CHANGELOG.md) under the new version.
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
5. Point the README's download links at the new version, in a pull request
   titled `docs: link the <version> downloads`. Not earlier: the files don't
   exist until the release is out.

The [release workflow](../.github/workflows/release.yml) runs on GitHub's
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
Running the workflow by hand from the Actions tab is a dry run: the same checks,
build, signing and end-to-end test, without publishing. It signs with a
certificate made for that run and never uses the `release` or `feed` environment,
so it runs on any branch. `./scripts/package.sh` builds the same
zip locally, and `./scripts/e2e-test.sh dist/Chargectl-<version>.zip` runs the
unpacked checks on it. The install, open and uninstall part runs only on a
GitHub Actions runner: on your Mac it would replace your copy of Chargectl and
delete its settings and history.

## The release certificate

`./scripts/make-release-certificate.sh <folder>` creates a self-signed
code-signing certificate and prints the commands that store it as secrets of the
`release` environment, which only `v*` tags may use. Releases are then signed
with it, its SHA-1 is built into the app and the helper, and updates replace the helper
without a password. Keep the `.p12` and its password private and backed up:
a new certificate makes everyone update by hand once. The release
workflow fails in this repository when the secrets are missing or hold a
different certificate (the `sign` job in
[`release.yml`](../.github/workflows/release.yml)).

## Maintainer commands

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
  ([`feed/README.md`](../feed/README.md)).
- To approve the release run's `feed` job from the command line, call
  `gh api -X POST repos/tyldra/chargectl/actions/runs/<run>/pending_deployments`
  with the `feed` environment's id and `state=approved`.
- To take a release back, run
  `./scripts/sign-release.sh <previous version> <feed checkout>/app.json`, then
  push the `feed` branch.
- `./scripts/screenshots.sh` retakes the README screenshots after
  `./scripts/build.sh Debug` ([development.md](development.md#screenshots)).
- `gh workflow run release.yml --ref <branch>` dry-runs the release workflow:
  everything but publishing, signed with a certificate made for that run.
