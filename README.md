<p align="center">
  <img src="docs/assets/icon.png" alt="Chargectl" width="128" height="128">
</p>

<h1 align="center">Chargectl</h1>

<p align="center">
  <strong>Battery management for MacBooks with charge limits below 80%, alternative to AlDente</strong>
</p>

<p align="center">
  <a href="https://github.com/tyldra/chargectl/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/tyldra/chargectl/actions/workflows/ci.yml/badge.svg?branch=main"></a>
  <a href="https://github.com/tyldra/chargectl/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/tyldra/chargectl"></a>
  <a href="LICENSE"><img alt="License: Apache-2.0" src="https://img.shields.io/badge/license-Apache--2.0-blue.svg"></a>
  <a href="CONTRIBUTING.md"><img alt="Contributions welcome" src="https://img.shields.io/badge/contributions-welcome-brightgreen.svg"></a>
</p>

<p align="center">
  <a href="#install">Install</a> ·
  <a href="#how-it-works">How it works</a> ·
  <a href="CHANGELOG.md">Changelog</a> ·
  <a href="https://github.com/tyldra/chargectl/releases">Releases</a> ·
  <a href="CONTRIBUTING.md">Contributing</a>
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/screenshots/overview-dark.png">
    <img alt="Chargectl's Overview page: the charge against the limit, power flowing from the charger to the Mac and the battery, battery health, the charge over the last 6 hours and recent activity" src="docs/assets/screenshots/overview-light.png" width="880">
  </picture>
</p>

---

Chargectl manages your MacBook's battery better than macOS does. macOS can hold the
charge at 80%, no lower, and still goes to 100% now and then. Chargectl holds any
limit from 20% to 100% and brings the battery back down when macOS charges past it.
Leave the charger plugged in, and the Mac runs from it while the battery rests.

It's free and open source, and includes what AlDente charges for, such as pausing
when the battery gets hot and calibrating it. It can have the battery full by the
time you need to leave, shows what the charger, the Mac and the battery are doing
each second, and keeps working while the app is closed.

If all you want is a stop at 80%, you don't need it: that setting is already in
System Settings › Battery.

> [!NOTE]
> Chargectl is before 1.0, so features and settings can still change between
> releases; [CHANGELOG.md](CHANGELOG.md) lists every change. Smart limit is in
> beta. Only Apple silicon MacBooks on macOS 27 are supported, and a macOS
> update can change the private interfaces it relies on
> ([Limitations](#limitations)). New versions appear under
> [Releases](https://github.com/tyldra/chargectl/releases).

## Install

Chargectl needs an Apple silicon MacBook with macOS 27 or later.

> [!IMPORTANT]
> Quit any other charge limiter, such as AlDente, before you install. Two of
> them fight over the same settings.

```sh
curl -fsSL https://github.com/tyldra/chargectl/releases/latest/download/install.sh | sh
```

It checks the download, puts Chargectl in Applications and opens it, with no
**Open Anyway** step. Run it as yourself, without `sudo`. To leave the app
closed, end the line with `| CHARGECTL_NO_OPEN=1 sh`.

Or with Homebrew:

```sh
brew install --cask tyldra/tools/chargectl
```

Or download [Chargectl.zip](https://github.com/tyldra/chargectl/releases/latest/download/Chargectl.zip),
always the newest version, unzip it and move Chargectl to Applications. Releases
are not notarized, so macOS blocks the first launch of a downloaded copy: open it
once, then choose **Open Anyway** in System Settings › Privacy & Security.

However you install it, Chargectl updates itself.

<details>
<summary>Check a download</summary>

Each [release](https://github.com/tyldra/chargectl/releases) has the zip as
`Chargectl-<version>.zip` too, each with its SHA-256 checksum and a build
provenance attestation, and lists every file in `SHA256SUMS`. In the folder
with the download:

```sh
shasum -a 256 -c Chargectl.zip.sha256
gh attestation verify Chargectl.zip --repo tyldra/chargectl \
  --signer-workflow tyldra/chargectl/.github/workflows/release.yml
```

[Verifying releases](SECURITY.md#verifying-releases) checks every file at once.

</details>

## Quick start

Open **Chargectl** from Applications. A short welcome walks you through:

1. **Installing the helper**, the small root service that controls charging.
   macOS asks for your password once. Updates restart the helper and reopen
   Chargectl by themselves.
2. **Choosing a limit.** It starts from the limit already set in System Settings ›
   Battery, so nothing changes until you pick another one.

After that Chargectl lives in the menu bar. Click <img src="docs/assets/screenshots/menu-bar-icon.png" alt="the Chargectl ring" height="20" align="top"> to see your battery,
switch options and drag the white marker to change the limit.

## Features

- **Any limit from 20% to 100%.** Charging stops at the limit and the Mac runs on
  the charger; sailing lets the charge drift down a little before it resumes.
- **It stays at your limit.** When macOS charges past it anyway, Chargectl brings
  the battery back, and the limit syncs both ways with System Settings › Battery.
- **Full when you need it.** Full by charges to 100% in time for a time you set,
  and Top Up does it once.
- **Care for the battery.** Heat protection, automatic calibration and a smart
  limit (beta) that learns how much charge you use.
- **See what's happening.** Live power for the charger, the Mac and the battery,
  24 hours of history, health over years, widgets and Control Center controls.
- **In your language.** English, Simplified and Traditional Chinese, Japanese,
  Korean, German, French, Spanish and Brazilian Portuguese.
- **Updates and removal that leave nothing behind.** Signed automatic updates,
  and Uninstall restores normal charging and removes every file Chargectl added.

<details>
<summary>Every feature</summary>

| Feature | What it does |
| --- | --- |
| **Charge limit, 20% to 100%** | Charging stops at the limit and the Mac runs on the charger. The battery is not used to hold it. |
| **Smart limit (beta)** | Learns how much charge you use each time you unplug, and holds that plus a 20% reserve, from 50% up to your limit. With calendar trips on, holds your full limit before flights, trains and trips in the next day. Off unless you turn it on. |
| **Sailing** | After reaching the limit, the charge may drift down a few percent before charging resumes, so the battery is not topped up all day. |
| **Above the limit** | Plugged in above the limit, either hold the current charge or discharge down to the limit. |
| **Overcharge guard** | When macOS charges past the limit anyway (its occasional charge to 100%, or "Charge to Full Now"), Chargectl brings the battery back. |
| **Two-way sync** | Chargectl's limit shows in System Settings › Battery, and a limit chosen there becomes Chargectl's limit. |
| **Jobs** | Top up to 100% once, discharge to the limit, or calibrate the battery gauge now. |
| **Automatic calibration** | Calibrates every 2 or 3 months: the first time the Mac is on the charger once it is due, the battery runs down to 15%, charges to 100%, rests for an hour and goes back to your limit. Keeps the percentage accurate, most of all with a limit below 80%. Off unless you turn it on. |
| **Full by (scheduled charging)** | Charge to 100% just in time for a time you set, once, on weekdays, every day or on the days you pick, then back to the limit. Skip the next one without losing the schedule. |
| **Heat protection** | Pause charging while the battery is warmer than you allow, from 25 °C to 45 °C. |
| **Sleep** | macOS holds the limit while the Mac sleeps. Choose whether a discharge carries on through sleep. |
| **MagSafe light** | Leave it to macOS, or keep it dark. |
| **Live readings** | Charger, Mac and battery power each second, battery health, cycles and temperature. |
| **Time to the limit** | How long until the charge reaches your limit, the end of sailing or a discharge target, or empty on battery. |
| **Energy by app** | The apps using significant energy, averaged over the last minute, with each app's helpers and commands counted for it. |
| **History and logs** | 24 hours of charge, temperature and power, and a log of what the battery and Chargectl did. |
| **Health over time** | One summary a day, kept for years: health, cycles, hours at 90% or more and the warmest moment. |
| **Ageing avoided** | An estimate of the battery ageing Chargectl saved, from the charge and temperature each minute, against macOS charging to 100% whenever plugged in. |
| **Widgets and controls** | Widgets for the charge, power, health, today, Full by, time left and quick controls; Control Center controls for the charge limit, Top Up, Discharge and Full by. |
| **Shortcuts and notifications** | Shortcuts actions to set the limit, turn charge control on or off, top up, discharge, stop, set, skip or turn off Full by, and read the charge. Notifications for problems, finished jobs and the limit. |
| **Checks** | Warns when the charger is too weak to run the Mac, when cutting wall power stops working after an update, or when the battery's cells stay far apart at rest. |
| **Automatic updates** | New releases install themselves while Chargectl's windows are closed, checked against a checksum the maintainers signed and the app's code signature. On by default; Settings › Updates. |
| **Clean removal** | Uninstall restores normal charging and your macOS limit, and removes every file Chargectl added, including its caches, widget data and Dock tile. Dragging the app to the Trash does the same within a few minutes, through the helper. |

</details>

## Screenshots

Every page comes in light and dark; GitHub shows the one that matches your theme.

<table>
  <tr>
    <td align="center" valign="top">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/assets/screenshots/control-dark.png">
        <img alt="Control page: the charge limit on a slider with the sailing range, discharge to the limit, smart limit, Full by, charge control and heat" src="docs/assets/screenshots/control-light.png" width="420">
      </picture><br>
      <b>Control</b><br>
      <sub>The limit on a slider with the sailing range drawn in, smart limit, Full by and heat; sleep, the MagSafe light and automatic calibration below.</sub>
    </td>
    <td align="center" valign="top">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/assets/screenshots/history-dark.png">
        <img alt="History page: totals for the range, the charge chart, temperature, power and battery health over time" src="docs/assets/screenshots/history-light.png" width="420">
      </picture><br>
      <b>History</b><br>
      <sub>Totals for the range, charge, temperature and power under one crosshair, and health over months.</sub>
    </td>
  </tr>
  <tr>
    <td align="center" valign="top">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/assets/screenshots/logs-dark.png">
        <img alt="Logs page: events grouped by day, with filters for battery, Chargectl and warnings, search and Copy" src="docs/assets/screenshots/logs-light.png" width="420">
      </picture><br>
      <b>Logs</b><br>
      <sub>Every battery change and Chargectl action, by day, with filters, search (⌘F) and Copy.</sub>
    </td>
    <td align="center" valign="top">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/assets/screenshots/settings-dark.png">
        <img alt="Settings page: menu bar, appearance, notifications, the helper and updates" src="docs/assets/screenshots/settings-light.png" width="420">
      </picture><br>
      <b>Settings</b><br>
      <sub>Menu bar, appearance, notifications, the helper and automatic updates.</sub>
    </td>
  </tr>
  <tr>
    <td align="center" valign="top">
      <img alt="Menu bar panel: the charge, the limit, health and live power, quick switches and jobs" src="docs/assets/screenshots/menu-bar.png" width="300"><br>
      <b>Menu bar</b><br>
      <sub>Charge, live power, quick switches and jobs. Drag the marker to change the limit.</sub>
    </td>
    <td align="center" valign="top">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/assets/screenshots/setup-dark.png">
        <img alt="Setup window, first step: Welcome to Chargectl" src="docs/assets/screenshots/setup-light.png" width="380">
      </picture><br>
      <b>Setup</b><br>
      <sub>Four short steps: welcome, install the helper, choose a limit, done.</sub>
    </td>
  </tr>
</table>

## Widgets

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/screenshots/widgets-dark.png">
    <img alt="Chargectl widgets on the desktop: Charge in large and medium, Controls, Full by, Ring, Power, Health, Time left and Today" src="docs/assets/screenshots/widgets-light.png" width="880">
  </picture>
</p>

Right-click the desktop, choose **Edit Widgets** and search for Chargectl. Each
widget answers one question, and clicking one opens the matching page.

| Widget | Sizes | Shows |
| --- | --- | --- |
| Charge | Small to Extra Large Portrait | The charge against your limit; larger sizes add the last hours, live power, and Top Up and Discharge |
| Ring | Small | The charge as a ring that closes at your limit |
| Power | Small, Medium | Watts from the charger, to the Mac and into the battery |
| Health | Small, Medium | Battery health and cycles, and how health changed over months |
| Today | Small, Medium | Time at 90% or more and on the charger, the lowest charge and the warmest moment |
| Full by | Small to Extra Large Portrait | The next full charge and its days, with Skip and Change; larger sizes add a track of the hours until then and the next few full charges |
| Controls | Small, Medium | The limit in 5% steps, Top Up and Discharge; Medium adds the charge control switch |
| Time left | Small, Medium | How long until the limit, full or empty |

Control Center has controls for Charge Limit, Top Up, Discharge and Full By.
Add them in Control Center › Edit Controls; each can also sit in the menu bar.

## How it works

On current Apple silicon firmware, the SMC keys that pause charging (`CH0B`,
`CH0C`, `CHTE`, `bfF0`) are reserved for Apple through a private entitlement, so
no third-party process can pause charging directly. Chargectl uses the two tools
that remain:

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/architecture-dark.svg">
    <img alt="Chargectl.app talks to the root helper over XPC; the helper sets macOS's charge limit through PowerUI and switches wall power with the CHIE SMC key." src="docs/assets/architecture-light.svg" width="900">
  </picture>
</p>

- **macOS's own charge limit.** PowerUIAgent holds the entitlement. At its limit
  the battery holds its charge while the Mac runs on the charger; above it the
  battery discharges to the limit. Limits from 80% to 100% go through
  `PowerUISmartChargeClient`. Lower limits are written to PowerUIAgent's
  preferences (`com.apple.smartcharging.topoffprotection`, `mclLimitValue`)
  after an allowed 80% request, and the `com.apple.smartcharging.defaultschanged`
  notification makes PowerUIAgent reload them. Chargectl reads the limit back and
  falls back to switching wall power if macOS did not take it.
- **Switching wall power** with the `CHIE` SMC key, which runs the Mac on its
  battery while the charger stays plugged in. It is used to discharge to a limit
  below 80%, for heat protection, calibration, the overcharge guard and the
  fallback.

<details>
<summary>What Chargectl does in each situation</summary>

| Situation | What Chargectl does |
| --- | --- |
| Charging to the limit, or at it | Sets macOS's limit to the limit. The Mac holds on the charger. |
| Above the limit, holding | Sets macOS's limit to the current charge. |
| Above the limit, discharging, 80% or more | Sets macOS's limit to the limit; macOS discharges to it. |
| Above the limit, discharging, below 80% | Cuts wall power until the limit, sets macOS's limit, then reconnects. |
| Sailing | macOS's limit follows the charge down until limit minus sailing, then charging resumes. |
| Heat protection | Cuts wall power at the threshold and reconnects 2 °C below it. |
| Calibrating | Cuts wall power down to 15%, then reconnects it and sets macOS's limit to 100% until the battery has been full for an hour, then goes back to the limit. |
| Full by | Sets macOS's limit to 100% in time for the deadline, then goes back to the limit. |
| Sleep | macOS holds the limit while asleep. A discharge in progress reconnects wall power before sleep unless "Sleep discharge" is on. |

</details>

Chargectl saves your own macOS charge limit before its first change and restores
it when it stops, when you turn charge control off and when you uninstall.
Readings come from the `AppleSmartBattery` registry entry and live SMC keys
(`B0AC`, `B0AV`, `PDTR`, `PSTR`, `VD0R`, `ID0R`, `TB0T`) and need no privileges.

## FAQ

### How do I stop my MacBook charging at 80%?

macOS 26.4 and later can do it without an app: open System Settings › Battery,
click the info button next to Charging and choose a Charge Limit from 80% to
100%. Chargectl uses that same setting, so a limit chosen in either place shows
in both. Install Chargectl when you want a limit below 80%, sailing, Full by,
automatic calibration or heat protection.

### Can I set a charge limit below 80%?

Yes. Chargectl takes any limit from 20% to 100%: drag the white marker in its
menu bar panel, or use the Control page. Below 80%, it cuts wall power until the
battery is down to the limit, then holds it there on the charger.

### Why does my Mac still charge to 100% with a charge limit set?

macOS charges to 100% now and then to keep its battery estimate accurate, and
"Charge to Full Now" does the same. Chargectl's overcharge guard notices and
brings the battery back down to your limit.

### Does Chargectl work on macOS 27?

Yes, it requires macOS 27. There, the SMC keys that pause charging are reserved
for Apple's own software, so an app can no longer pause charging by writing them.
Chargectl uses macOS's own charge limit and the wall-power switch instead, as
[How it works](#how-it-works) explains.

### Does limiting the charge help my battery?

Keeping a lithium-ion battery full for long stretches wears it faster. That is
why macOS's Optimized Battery Charging holds at 80% until shortly before you
usually unplug. A limit cuts that wear, though the battery still ages with time
and charge cycles.

### Is Chargectl an alternative to AlDente?

Yes. Both stop a MacBook from charging to 100% and can discharge it to the limit.
AlDente's heat protection, sailing, calibration, top up, MagSafe light control and
Shortcuts need its paid Pro version, and its source is closed. In Chargectl they
are free and the source is open. AlDente runs on macOS 12 and later, so it is the
one to use on a Mac without macOS 27. (Checked against AlDente's website and
GitHub page in January 2027.)

Run one or the other, not both. Two charge limiters fight over the same settings.

### Can it calibrate the battery or charge on a schedule?

Yes, both. **Control › Calibration** runs a calibration every 2 or 3 months, and
Calibrate on Overview runs one now. **Control › Full by** charges to 100% by a time
you set, once or on the days you pick, then goes back to your limit.

### Does it keep working when the app is closed or the Mac is asleep?

Yes. A small helper controls charging in the background, so closing the
dashboard changes nothing. While the Mac sleeps, macOS holds the limit.

**Quit Chargectl** in the menu bar stops the helper too: wall power comes back,
and your own macOS charge limit and MagSafe light settings take over again.
Opening Chargectl starts the helper and takes charging back.

### Does it work on Intel Macs?

No. Chargectl needs an Apple silicon MacBook with macOS 27 or later.

### Does Chargectl collect any data?

No. It has no account, analytics or tracking. It makes network requests only
to GitHub: about once an hour, when it opens and after the Mac wakes, it asks
for the latest release and reads a signed file with the maintainers' messages.
With automatic updates on, it downloads that release from GitHub.

## Limitations

- Chargectl relies on private macOS interfaces: PowerUI, PowerUIAgent's
  preferences and SMC keys. A macOS or firmware update can change them.
- The helper runs as root. [SECURITY.md](SECURITY.md) describes what it can do and
  who can talk to it.
- Releases are signed with Chargectl's own certificate, not an Apple developer
  one, and are not notarized. The Homebrew cask removes the quarantine flag
  after install so the app opens; a downloaded zip needs **Open Anyway** once.
- Only Apple silicon MacBooks on macOS 27 are supported and tested.

## Update and uninstall

Chargectl updates itself while its windows are closed (Settings › Updates). A
copy from Homebrew updates there too:

```sh
brew update && brew upgrade --cask tyldra/tools/chargectl
```

Plain `brew upgrade` updates it as well, when the app on your Mac is older than
the cask. Homebrew loads casks from other taps only once you trust them. Installing
or upgrading by the full name, `tyldra/tools/chargectl`, does that.

**Settings › Uninstall Chargectl** works for every install method and does the
same as `uninstall.sh`. It reconnects wall power, restores your macOS charge
limit, and removes:

- the helper, its launchd job, its sudoers rule, data, caches and crash reports;
- the Login Items entries, preferences, caches and saved state;
- Chargectl's tile in the Dock, pinned or under recent apps;
- Homebrew's record of the cask, its cached download, and the
  `tyldra/tools` tap when nothing else from it is installed.

If the helper is not running, it asks for your password and does the same as an
administrator.

With Homebrew, `brew uninstall --zap --cask tyldra/tools/chargectl` removes the
same things, except its cached download and the tap.

## Development

Needs Xcode 27 and [XcodeGen](https://github.com/yonaskolb/XcodeGen)
(`brew install xcodegen`).

```sh
git clone https://github.com/tyldra/chargectl.git
cd chargectl
./scripts/check.sh             # format, build, test and the other CI checks
./scripts/install.sh           # build and install the app
./scripts/install.sh --logs    # same, then follow the helper's log
./scripts/uninstall.sh         # remove everything Chargectl added
```

`install.sh` replaces the installed app and helper with your build, which then
controls how this Mac charges. Run it again after pulling changes. The helper
notices the new app and restarts into it. If `Chargectl.app` is deleted, the
helper removes itself.
How local builds are signed, and what that changes for the helper, is in
[docs/development.md](docs/development.md#signing).

| Path | Contents |
| --- | --- |
| [`App/`](App) | Menu bar app: welcome, dashboard, menu bar panel, XPC client |
| [`Daemon/`](Daemon) | Chargectl Service: control loop, SMC and macOS limit adapters, XPC service |
| [`Widgets/`](Widgets) | Widget extension: widgets and Control Center controls |
| [`Shared/`](Shared) | Code built into both: SMC access, battery readings, `ChargePolicy`, XPC models |
| [`Tests/`](Tests) | Swift Testing suites for the charging policy and shared models |
| [`scripts/`](scripts) | Build, test, install, uninstall and the CI entry point |

```sh
./scripts/test.sh    # unit tests only
./scripts/run.sh     # install a Debug build
```

Charging decisions live in [`ChargePolicy`](Shared/Control/ChargePolicy.swift),
a pure function tested without hardware. Read [CONTRIBUTING.md](CONTRIBUTING.md)
before opening a pull request, and [AGENTS.md](AGENTS.md) if you work with a
coding agent.

## Contributing

Contributions are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md) and follow the
[Code of Conduct](CODE_OF_CONDUCT.md). Changes to how charging is controlled must
be tried on a real MacBook; say which one in the pull request.

## Security

Report vulnerabilities privately as described in [SECURITY.md](SECURITY.md). Do
not open public issues for security problems.

## License

Chargectl is licensed under the [Apache License 2.0](LICENSE).
Copyright 2026 Yogesh Prasad.
