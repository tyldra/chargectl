### Fixed

- Removing the helper or uninstalling stops when wall power cannot be reconnected, and says what to do. Before, both went on and left the Mac running on its battery with nothing to reconnect it. `scripts/uninstall.sh` does the same. ([#224](https://github.com/tyldra/chargectl/pull/224), [#227](https://github.com/tyldra/chargectl/pull/227))
- Uninstalling puts your own macOS charge limit back even when the helper is not running. ([#224](https://github.com/tyldra/chargectl/pull/224))
