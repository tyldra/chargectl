# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/),
and this project adheres to [Semantic Versioning](https://semver.org/).
Each version's section is that release's notes on GitHub.

<!--
Section order: a one-sentence summary in bold that a user would repeat, with up
to two sentences of context, then Action needed (always there; "None. This
release needs no changes from you." when there is nothing to do), Security,
Highlights (3 to 5, only for large releases), then Added, Changed, Deprecated,
Removed, Fixed. Each entry is what a user now sees, with its pull request link
and then its credits, which list people under Contributors on the release: "by
@handle" for an outside author, "reported by @handle in #N" for whoever opened
the issue it fixes, "with @handle" for anyone else who did real work in it (10
or more changed lines outside merge commits, or a Co-authored-by line), and
"based on #N by @handle" for an earlier pull request it says it is based on,
supersedes or replaces. Maintainers, bots and AI tools' accounts get none.
scripts/credits.sh checks all four before a release; where it misjudges, add
<!-- credits: skip @handle --> to the entry. scripts/release-notes.sh refuses a
section after 0.3.12 without Action needed.
-->

## [Unreleased]

## [0.6.1] - 2027-01-02

**The release page lists only the files people use, and the `curl` install command is gone.**

### Action needed

- The `curl` install command no longer works. Use Homebrew or the disk image for
  a new install. Copies it installed keep updating themselves.

### Changed

- A release has the disk image, the zip and `SHA256SUMS`, each once, with the
  version in the downloads' names. `Chargectl.dmg` and `Chargectl.zip` are gone,
  and links to them no longer work. ([#241](https://github.com/tyldra/chargectl/pull/241), [#243](https://github.com/tyldra/chargectl/pull/243))

### Removed

- `install.sh`, the script behind the `curl` command. ([#243](https://github.com/tyldra/chargectl/pull/243))

## [0.6.0] - 2027-01-02

**Chargectl now speaks eight more languages, from Simplified Chinese to Brazilian Portuguese, and comes as a disk image too.**

### Action needed

None. This release needs no changes from you.

### Added

- A disk image, `Chargectl.dmg`: open it and drag Chargectl into Applications. The zip, `install.sh` and Homebrew stay as they are. ([#220](https://github.com/tyldra/chargectl/pull/220))
- Chargectl speaks Simplified and Traditional Chinese, Japanese, Korean, German, French, Spanish and Brazilian Portuguese. It follows your Mac's language, or the one you pick in **Settings › Appearance › Language**. ([#231](https://github.com/tyldra/chargectl/pull/231), reported by @JohnnyCccF in #218)
- What’s New: the first time Chargectl opens after an update, it says what the new version brings. ([#232](https://github.com/tyldra/chargectl/pull/232))

### Changed

- The update prompt lists what the new version brings and shows how much of it is downloaded, also in Settings and the menu bar panel. **Cancel** stops the download. ([#232](https://github.com/tyldra/chargectl/pull/232))
- The smart limit recognizes travel words in calendar events in these languages too. ([#231](https://github.com/tyldra/chargectl/pull/231), reported by @JohnnyCccF in #218)

### Fixed

- Switches work with the keyboard and VoiceOver, and the limit and time sliders show when they have focus. ([#226](https://github.com/tyldra/chargectl/pull/226))
- ⌘, opens Settings from the app’s menu. ([#226](https://github.com/tyldra/chargectl/pull/226))
- Explanations under settings are easier to read: their text is darker in light mode and lighter in dark mode. ([#226](https://github.com/tyldra/chargectl/pull/226))
- Stopping `install.sh` while it replaces your copy, with Ctrl-C or by closing Terminal, no longer leaves the Mac without Chargectl: the copy you had goes back. ([#221](https://github.com/tyldra/chargectl/pull/221))
- Removing the helper or uninstalling stops when wall power cannot be reconnected, and says what to do. Before, both went on and left the Mac running on its battery with nothing to reconnect it. `scripts/uninstall.sh` does the same. ([#224](https://github.com/tyldra/chargectl/pull/224), [#227](https://github.com/tyldra/chargectl/pull/227))
- Uninstalling puts your own macOS charge limit back even when the helper is not running. ([#224](https://github.com/tyldra/chargectl/pull/224))
- Top Up, Discharge and Calibrate no longer appear to start while charge control is off: their buttons are unavailable, and Shortcuts tells you to turn charge control on first. ([#225](https://github.com/tyldra/chargectl/pull/225))
- Two problems that last at the same time no longer fill the log with the same two lines every five seconds, and the notice about a problem goes away once it is solved. ([#225](https://github.com/tyldra/chargectl/pull/225))

## [0.5.1] - 2026-12-27

**Removing Chargectl with Homebrew no longer leaves its icon in the Dock.**

### Action needed

None. This release needs no changes from you.

### Fixed

- `brew uninstall --zap --cask chargectl` also takes Chargectl out of the Dock, as **Settings › Uninstall Chargectl** already did. ([#211](https://github.com/tyldra/chargectl/pull/211))

## [0.5.0] - 2026-12-20

**Choose what Chargectl shows in the menu bar: the ring, percentage, watts, time left or temperature, in any order.**

### Action needed

None. This release needs no changes from you.

### Added

- **Choose what the menu bar item shows.** In Settings › Menu bar, turn the charge ring, percentage, power in watts, time left and battery temperature on and off, drag them into any order, and make the item compact. The preview above shows the result as you go. Time left reads `28m` or `1h 20m`. Your current choice of ring and percentage carries over. ([#199](https://github.com/tyldra/chargectl/pull/199), reported by @jkowall in #196)

## [0.4.3] - 2026-12-20

**Chargectl no longer asks you to install its helper again just after your Mac starts up.**

### Action needed

None. This release needs no changes from you.

### Fixed

- Just after the Mac starts up, Chargectl no longer says the helper stopped and asks you to install it again while the helper is still starting. It now waits up to three minutes for a helper that macOS reports as running. ([#197](https://github.com/tyldra/chargectl/pull/197))

## [0.4.2] - 2026-12-08

### Action needed

None. This release needs no changes from you.

### Added

- **Install with one command.** `curl -fsSL https://github.com/tyldra/chargectl/releases/latest/download/install.sh | sh` checks the download against the release's checksum and Chargectl's signing certificate, puts Chargectl in Applications and opens it, without the **Open Anyway** step a downloaded zip needs. Run it again to install the newest version over your copy; it never replaces a newer copy, and leaves a copy Homebrew installed to Homebrew. ([#181](https://github.com/tyldra/chargectl/pull/181))

## [0.4.1] - 2026-12-07

**Updates are now signed by the release itself, and only after a maintainer approves it.**

### Action needed

None. This release needs no changes from you.

### Security

- Updates are now signed by the release workflow, only after a maintainer approves each release, and Chargectl reads them from the repository's `feed` branch. ([#176](https://github.com/tyldra/chargectl/pull/176))

## [0.4.0] - 2026-12-06

**Releases have a new signing certificate, so this one update needs installing by hand.**
It also adds Skip This Version and a link to the release notes after each update, and Chargectl now reconnects the charger and keeps your limit when it can't read the hardware or its settings.

### Action needed

- **Update by hand once if you have 0.3.12 or older.** Releases are now signed with a new certificate, so the app can't install this update by itself. Run `brew upgrade --cask tyldra/tools/chargectl`, or download [Chargectl.zip](https://github.com/tyldra/chargectl/releases/latest/download/Chargectl.zip) and replace the app, then approve the helper when Chargectl asks. Later updates install by themselves again.

### Added

- **Skip This Version.** The update prompt can put a version away: Chargectl stops offering it and won't install it on its own. Check for Updates in Settings still shows it, and the next version is offered as usual. ([#163](https://github.com/tyldra/chargectl/pull/163))
- **See what changed after an update.** The first time the dashboard opens on a new version, it says which version you updated from and links to that version's release notes. ([#163](https://github.com/tyldra/chargectl/pull/163))

### Fixed

- **The charger always comes back when Chargectl stops.** If the helper can't read whether wall power is cut, it now reconnects it anyway when it stops, sleeps, uninstalls or can't read the battery, and logs it if that fails. ([#159](https://github.com/tyldra/chargectl/pull/159))
- **Damaged settings no longer reset your limit.** If the settings file can't be read, Chargectl keeps it aside, starts from the defaults and says so in the log, instead of taking macOS's limit as your new one. ([#159](https://github.com/tyldra/chargectl/pull/159))
- **Updates and Uninstall leave nothing behind.** After an update, Chargectl removes what older versions created and it no longer uses, such as the helper copy 0.2.0 to 0.2.4 put in /Library/PrivilegedHelperTools, and keeps only the three newest copies of a damaged file it set aside. Uninstall, dragging Chargectl to the Trash and `brew uninstall --zap` now also remove ~/Library/Application Support/Chargectl, where it keeps the prompts and update information it downloads. ([#173](https://github.com/tyldra/chargectl/pull/173))
- **Shortcuts and the dashboard no longer undo each other's changes.** A setting changed from Shortcuts, Control Center or the dashboard while another one was being changed now keeps both changes, with a helper from this release. ([#167](https://github.com/tyldra/chargectl/pull/167))
- **Shortcuts say what went wrong.** When the helper doesn't answer in time or refuses a change, Shortcuts now says so, instead of always saying the helper isn't running. ([#167](https://github.com/tyldra/chargectl/pull/167))
- **Widgets keep their charts when the helper misses an answer.** The last day's chart and recent events stay as they were and refresh a minute later, instead of going empty. ([#167](https://github.com/tyldra/chargectl/pull/167))
- **A slow helper no longer looks like a failure.** When the helper answers late, Chargectl says the command may still have run and checks again, instead of reporting an error. ([#159](https://github.com/tyldra/chargectl/pull/159))
- **Update checks no longer run into GitHub's limit.** Chargectl finds the newest release without GitHub's API, which allows 60 requests an hour for everyone on the same network, so Macs in an office or school keep getting updates. ([#163](https://github.com/tyldra/chargectl/pull/163))

## [0.3.12] - 2026-12-02

**Chargectl installs only updates its maintainers signed, and one link always downloads the newest version.**

### Security

- **Updates are signed.** Chargectl installs only a zip whose checksum is in the file its maintainers sign with a key kept off GitHub. An older signed file served again changes nothing, so it can't bring back a withdrawn release. Until now the checksum came from the same release page as the zip. ([#148](https://github.com/tyldra/chargectl/pull/148), [#150](https://github.com/tyldra/chargectl/pull/150))

### Added

- **One download link for the newest version.** Each release also has `Chargectl.zip`, so `https://github.com/tyldra/chargectl/releases/latest/download/Chargectl.zip` always gets the newest one. ([#146](https://github.com/tyldra/chargectl/pull/146))

### Fixed

- **Calibration's "2 months" and "3 months" are no longer cut off** at the window's default width. ([#152](https://github.com/tyldra/chargectl/pull/152))

## [0.3.11] - 2026-11-30

### Fixed

- **Uninstall removes everything again.** Homebrew forgets Chargectl and the Dock tile goes, so installing it again works. ([#140](https://github.com/tyldra/chargectl/pull/140))

## [0.3.10] - 2026-11-30

### Fixed

- **The helper updates with the app.** After an update, the helper moves to the new version by itself instead of asking you to install it again. ([#136](https://github.com/tyldra/chargectl/pull/136))

## [0.3.9] - 2026-11-30

**Chargectl no longer says the helper stopped while it is only starting, after a restart or when the app reopens.**

### Fixed

- **No false "helper stopped" when Chargectl reopens right after Quit.** The helper stays when the app comes back within a second, and the app starts it again within a few seconds otherwise. ([#131](https://github.com/tyldra/chargectl/pull/131))
- **No false "helper stopped" after a restart.** Just after the Mac starts, macOS can take a minute to start the helper; Chargectl now waits for it instead of asking you to install it again. ([#130](https://github.com/tyldra/chargectl/pull/130))

## [0.3.8] - 2026-11-28

### Added

- **Chargectl can show a prompt or a banner from the maintainers without a
  new release,** like the prompt that walks Macs still on the old
  `tyldra-org/tools` tap over to `tyldra/tools`. It reads a signed file
  from this repository with every update check and ignores one whose
  signature doesn't match. The last good copy is kept, so a prompt shows
  again right after a restart or an update.
  ([#125](https://github.com/tyldra/chargectl/pull/125))

## [0.3.7] - 2026-11-28

### Changed

- **Chargectl looks for updates every hour and when your Mac wakes,** not
  every few hours, and its first check comes 10 seconds after it starts.
  Settings shows when it last checked, also after a restart, instead of
  "Not checked yet". ([#123](https://github.com/tyldra/chargectl/pull/123))

## [0.3.6] - 2026-11-28

### Changed

- **Release notes credit everyone behind a change.** Whoever wrote a change,
  reported the issue it fixes or co-wrote it is named in the notes and listed
  under Contributors on the release, and a release can't go out while one of
  them is missing. Only real work earns a credit: a merge of the main branch
  or a one-line touch-up doesn't. ([#120](https://github.com/tyldra/chargectl/pull/120), [#122](https://github.com/tyldra/chargectl/pull/122))

## [0.3.5] - 2026-11-26

**Chargectl moved to github.com/tyldra, and History shows where nothing was recorded.**

### Changed

- **Chargectl moved to github.com/tyldra.** The app checks for updates there,
  and the Homebrew tap is now `tyldra/tools`:
  `brew install --cask tyldra/tools/chargectl`. Installs from the old
  `tyldra-org/tools` tap keep updating, and Uninstall removes either tap.
  ([#115](https://github.com/tyldra/chargectl/pull/115))

### Fixed

- **History no longer draws a line across time nothing was recorded.** While
  Chargectl was quit, which stops the helper, or the Mac slept, the charts
  joined the last reading before to the first one after, and the hover marker
  jumped between them. The charts now leave a gap there, and the marker
  follows the pointer smoothly, saying "Not recorded" inside a gap.
  ([#117](https://github.com/tyldra/chargectl/pull/117))

## [0.3.4] - 2026-11-26

### Added

- **A new version now shows in the middle of the dashboard.** When an update is
  out, every page shows it with Restart to Update and Later. Later puts it away
  and installs the update the next time you close the window, even with Update
  automatically off, and the status island says "Updated to" the version when
  you open Chargectl again. ([#112](https://github.com/tyldra/chargectl/pull/112))

## [0.3.3] - 2026-11-26

### Fixed

- **The open dashboard uses less CPU while it is in front.** The pulsing status
  dots and the moving dashes on the Power card were drawn by Chargectl itself,
  30 times a second, and every frame updated the whole window: 9 to 17% CPU
  while you looked at it. macOS now plays these animations itself, at the same
  speed, so they cost Chargectl almost nothing. They still stop while the window is
  hidden or another app is in front. ([#108](https://github.com/tyldra/chargectl/pull/108), reported by @bortolatto-creator in [#90](https://github.com/tyldra/chargectl/issues/90))

## [0.3.2] - 2026-11-26

### Fixed

- **Chargectl no longer uses CPU while the dashboard is open.** On Overview the
  watts, volts, amps and temperature rolled their digits, and the Mac and
  battery bar eased to its new width, every time a reading changed. Readings
  change every second, so the open window used around half a CPU core, also
  behind other apps. Live readings now change in place, and the open dashboard
  uses about a tenth of what it did. The charge, the cycle count and your
  settings still roll. ([#106](https://github.com/tyldra/chargectl/pull/106), reported by @bortolatto-creator in [#90](https://github.com/tyldra/chargectl/issues/90))

## [0.3.1] - 2026-11-25

### Fixed

- **Chargectl no longer uses CPU with no window open.** A closed dashboard kept
  animating and updating off screen, which held the app at around half a CPU
  core all day and made scrolling lag. Closing the dashboard or the setup window
  now frees its contents. The moving power lines and pulsing dots pause while
  the window is hidden, covered or behind another app, and the numbers only roll
  while you can see them. The menu bar item redraws only when its ring or
  percentage changes, not every second, and pointing at a card redraws only its
  light, not everything inside it. ([#102](https://github.com/tyldra/chargectl/pull/102), reported by @bortolatto-creator in [#90](https://github.com/tyldra/chargectl/issues/90))

## [0.3.0] - 2026-11-25

**Chargectl now estimates the battery ageing it has saved you, and can learn a
limit from how you use your Mac.**

### Added

- **Ageing avoided.** History › Battery health over time estimates how much
  battery ageing Chargectl has saved, from the charge and temperature each
  minute, against macOS charging to 100% whenever it is plugged in. Batteries
  age faster at a high charge and when warm. ([#99](https://github.com/tyldra/chargectl/pull/99))
- **Smart limit (beta).** Off unless you turn it on in Control › Charging.
  Instead of one number for every day, Chargectl records how much charge you
  use each time you unplug, and holds what you use on nine days in ten plus a
  20% reserve, from 50% up to your limit. Weekdays and weekends are counted
  apart. It starts after 5 times unplugged and shows what it would hold before
  you turn it on. ([#100](https://github.com/tyldra/chargectl/pull/100))
- **Charge to your limit before trips.** With the smart limit on, Chargectl can
  look in your calendar for flights, trains and trips in the next day and hold
  your full limit until they start. Calendar access is asked for only when you
  turn this on, and events stay on your Mac. ([#100](https://github.com/tyldra/chargectl/pull/100))
- **Cell balance.** Overview shows how far apart the battery's cells are, and
  Chargectl warns when they stay far apart at rest, which often comes before a
  cell wears out. ([#99](https://github.com/tyldra/chargectl/pull/99))

## [0.2.10] - 2026-11-25

### Changed

- **Top Up, Calibrate and Full by keep your limit in macOS.** To charge to
  100%, Chargectl now asks macOS for a temporary override instead of switching
  macOS's charge limit off. macOS keeps your limit and puts it back by itself
  the next morning, even if Chargectl stops partway through. Where macOS
  refuses the override, Chargectl switches the limit off as before. ([#97](https://github.com/tyldra/chargectl/pull/97))

## [0.2.9] - 2026-11-25

**Chargectl can calibrate the battery gauge on a schedule.**

### Added

- **Automatic calibration every 2 or 3 months.** Control › Calibration can run
  Calibrate on a schedule: the first time the Mac is on the charger once it is
  due, the battery runs down to 15%, charges to 100%, rests for an hour and
  goes back to your limit. It is off unless you turn it on, and counts from
  the last calibration, including one you started yourself. ([#95](https://github.com/tyldra/chargectl/pull/95))
- **A one-time tip for limits below 80%.** Below 80%, the battery's percentage
  can drift from its real charge. The Control page offers automatic
  calibration once, with Not Now to dismiss it for good. ([#95](https://github.com/tyldra/chargectl/pull/95))

## [0.2.8] - 2026-11-25

**Quitting Chargectl now hands charging back to macOS, and a charge no longer
loops between two points at the limit.**

### Changed

- **Quit Chargectl now hands charging back to macOS.** Quitting from the menu
  bar stops the background helper as well: wall power is reconnected and your
  own macOS charge limit and MagSafe light come back. Opening Chargectl again
  starts the helper and takes over. Closing the dashboard, logging out and
  shutting down leave the helper running as before. ([#93](https://github.com/tyldra/chargectl/pull/93))

### Fixed

- **No more 20-minute loop between 70% and 71%.** macOS's charge limit can end
  a charge a point or two past the limit, because it measures against its own
  charge figure rather than the one on screen. Chargectl took that as macOS
  charging past the limit, ran the Mac on battery back to the limit, and macOS
  charged again as soon as wall power came back. Chargectl now lets macOS
  finish a charge up to two points past the limit and keeps the Mac on the
  charger there. Only a charge well past the limit, such as macOS's occasional
  charge to 100%, still cuts wall power. With automatic discharge off, the Mac
  no longer runs on battery for those last points. ([#92](https://github.com/tyldra/chargectl/pull/92))
- **Widgets are no longer empty after an update or a reinstall.** macOS kept
  running the widgets from the copy of Chargectl that was replaced or moved
  to the Trash, so the widget gallery and the widgets on the desktop showed
  blank cards until the Mac restarted. Chargectl now stops that old process
  when it opens, and macOS starts the widgets from the new copy. ([#83](https://github.com/tyldra/chargectl/pull/83))

## [0.2.7] - 2026-11-11

**Updates after this one no longer ask for your password, and the menu bar
offers Restart to Update.**

### Security

- **Releases are signed with Chargectl's own certificate.** The helper now
  replaces itself only with a helper carrying that signature and takes
  commands only from an app carrying it, and the updater accepts only such a
  release. Updates after this one no longer ask for the administrator
  password; this one asks a last time, to install a signed helper. ([#67](https://github.com/tyldra/chargectl/pull/67))

### Added

- **Restart to Update in the menu bar.** When a new version is waiting, the
  menu bar panel shows **Restart to Update** under Settings, and Settings ›
  Updates has the same button. ([#73](https://github.com/tyldra/chargectl/pull/73))

### Fixed

- **Widgets no longer ask to install the helper while it restarts.** A widget
  that refreshed while the helper was restarting, for an update or after a
  macOS update, showed "needs the helper" for up to five minutes. Widgets now
  show the helper's last answer for up to 15 minutes, check again every
  minute meanwhile, and refresh as soon as the app sees the helper again. ([#71](https://github.com/tyldra/chargectl/pull/71))

## [0.2.6] - 2026-11-11

**Plugging in inside the sailing range no longer charges the battery to the
limit and past it.**

### Fixed

- **Changing macOS's limit below 80% no longer starts a charge.** Chargectl
  set such a limit by asking macOS for 80% first, and on the charger that
  started a charge toward 80% that macOS finished after the lower limit was
  set. Limits below 80% are now changed directly. ([#60](https://github.com/tyldra/chargectl/pull/60))
- **Plugging in inside the sailing range no longer charges to the limit.**
  macOS started charging toward the limit the moment the charger was
  connected and kept going after Chargectl lowered its limit, while the
  status said "Sailing on the charger". On battery inside the range, macOS's
  limit now follows the charge, and a charge that starts anyway stops at the
  level Chargectl is holding. ([#55](https://github.com/tyldra/chargectl/pull/55))
- **A charge that runs past the limit is no longer held there.** A moment
  without current in such a charge made Chargectl hold at whatever level it
  had reached, and the hold then rose with the charge. A hold now follows a
  rising charge only after the battery has rested for two minutes; until
  then, charging past the limit cuts wall power. ([#61](https://github.com/tyldra/chargectl/pull/61))

## [0.2.5] - 2026-11-10

### Fixed

- **Login Items lists the helper as "Chargectl Service" again**, instead of
  "com.tyldra.chargectl.daemon" with a blank icon. Since 0.2.0 the helper's
  root-owned copy was named after its launchd label, and Login Items shows that
  file's name. The copy is now `/Library/PrivilegedHelperTools/Chargectl Service`.
  Installing the helper again moves it right away; otherwise the helper moves
  itself, which takes effect when the Mac next restarts. ([#40](https://github.com/tyldra/chargectl/pull/40))

## [0.2.4] - 2026-11-09

**The Full By widget comes in every size, and a skipped full charge no longer
shows as the next one.**

### Added

- **The Full By widget comes in every size.** Large, extra large and extra
  large portrait join small and medium. They show the time left or the next
  full charge, a track of the hours until then (held at your limit, then
  charging), the week, the next few full charges with when each starts, and
  Skip or Stop. ([#33](https://github.com/tyldra/chargectl/pull/33))

### Fixed

- **A skipped full charge no longer shows as the next one.** After Skip or Stop,
  the widgets, the Control Center control and the Control page kept showing the
  skipped time; they now show the one after it, and the widget marks the
  skipped day. ([#33](https://github.com/tyldra/chargectl/pull/33))
- **The Health widget and History's battery health chart work with an older
  helper.** They stayed empty until the helper was updated to the app's
  version; every helper from 0.2.0 on has the daily record they need. ([#33](https://github.com/tyldra/chargectl/pull/33))
- **No history entry is lost after a crash.** An entry written right after a
  line that a crash cut short was skipped together with it. ([#33](https://github.com/tyldra/chargectl/pull/33))
- **macOS's own limit is only reported as draining the battery when it is in
  force.** A policy left from before the last restart could count. ([#33](https://github.com/tyldra/chargectl/pull/33))
- **The Time Left widget no longer says "Until you unplug" on battery** when
  there is no estimate yet. ([#33](https://github.com/tyldra/chargectl/pull/33))
- **The menu bar preview in setup and Settings keeps its clock current**, and
  shows "—" instead of 0% before the battery is read. ([#33](https://github.com/tyldra/chargectl/pull/33))

## [0.2.3] - 2026-11-08

**Uninstalling, or dragging Chargectl to the Trash, leaves nothing behind.**

### Fixed

- **Uninstall leaves nothing behind.** It now also removes the widgets'
  Application Scripts folder, stops the widget extension before deleting its
  data, and makes a second pass after the app quits, because quitting wrote the
  preferences and caches again. If macOS protects the widgets' data, Chargectl
  shows those folders in Finder so you can drag them to the Trash. ([#28](https://github.com/tyldra/chargectl/pull/28))
- **Dragging the app to the Trash cleans up too.** The helper already handed
  charging back and removed itself when the app was deleted; it now also
  removes the app's preferences, caches, widget data, crash reports and Dock
  tile for each user. ([#28](https://github.com/tyldra/chargectl/pull/28))
- **`brew uninstall --zap` removes the widgets' Application Scripts folder and
  the WebKit data too.** ([#28](https://github.com/tyldra/chargectl/pull/28))

## [0.2.2] - 2026-11-08

**Full by is set on a day track, and cards no longer stretch into empty space.**

### Changed

- **Full by is set on a day track.** Drag the time along a 24-hour track, the
  same ruler and knob as the charge limit, or use the arrow keys (15 minutes,
  Shift for an hour). The green stretch before the knob shows when charging
  starts, and the time sits above it in large digits. All seven days are always
  shown, with Weekdays, Every day and Once as shortcuts; this replaces the Days
  option, which jumped back to Weekdays or Every day when the chosen days
  matched one of them. The card's caption shows the next one, such as "Next:
  Tomorrow, 8:00 AM". ([#27](https://github.com/tyldra/chargectl/pull/27))

### Fixed

- **Cards no longer stretch to match their neighbour.** Control and Settings
  stack their cards in two columns, each card as tall as its content, so cards
  like Helper, Updates, Charge control and Heat no longer end in empty space.
  Settings' menu bar card now spans the page. ([#27](https://github.com/tyldra/chargectl/pull/27))
- **The menu bar preview in Settings fits.** It drops menus before it cuts off
  the percentage. ([#27](https://github.com/tyldra/chargectl/pull/27))
- **Overview fits the default window width.** The Top Up, Discharge and
  Calibrate buttons no longer shorten their names, and the summary strip drops
  its last facts instead of wrapping. ([#27](https://github.com/tyldra/chargectl/pull/27))

## [0.2.1] - 2026-11-08

**A new app icon, and the setup window loses its grey strip.**

### Changed

- **A new app icon.** It's the menu bar ring at Dock size: a green charge on a
  glass track that ends at your limit, with no lightning bolt. It's built in
  Icon Composer, so it follows System Settings › Appearance › Icon & widget
  style: Default, Dark, Clear and Tinted. ([#23](https://github.com/tyldra/chargectl/pull/23))

### Fixed

- **The setup window no longer has a grey strip along its bottom.** The window
  was a title bar taller than its content. ([#22](https://github.com/tyldra/chargectl/pull/22))

## [0.2.0] - 2026-11-08

**A redesigned app with widgets, Control Center controls and Full by.** The root
helper now runs from a copy only root can change, and four charging bugs are
fixed.

### Security

- **Other programs can no longer replace the root helper.** launchd ran the
  helper from inside Chargectl.app, which belongs to your user account, so any
  program running as you could replace that file and have it run as root
  without a password. Install Helper now copies the helper to
  `/Library/PrivilegedHelperTools`, owned by root, and launchd runs that copy.
  A helper installed by an earlier version moves itself there; this takes
  effect when the Mac next restarts. ([#20](https://github.com/tyldra/chargectl/pull/20))
- **Releases can be signed with Chargectl's own certificate.** Once they are,
  the updater accepts only that signature, the helper takes commands only from
  an app signed with it, and updates replace the helper without a password.
  Until then, each update asks for the administrator password to update the
  helper. ([#20](https://github.com/tyldra/chargectl/pull/20))
- **Release builds no longer let other processes attach to them** (no
  `get-task-allow` entitlement), so nothing can speak to the helper as the app.
  ([#20](https://github.com/tyldra/chargectl/pull/20))

### Highlights

- **Widgets.** Charge, Power, Health, Today, Full by, Controls, Time left and
  Ring, several with buttons that change the limit or start Top Up without
  opening the app. ([#20](https://github.com/tyldra/chargectl/pull/20))
- **Full by.** Charges to 100% just in time for a time you set, then goes back
  to your limit. ([#20](https://github.com/tyldra/chargectl/pull/20))
- **Control Center controls** for charge control, Top Up, Discharge and Full
  by. ([#20](https://github.com/tyldra/chargectl/pull/20))
- **A redesigned dashboard and menu bar,** with a menu bar ring that ends at
  your limit. ([#20](https://github.com/tyldra/chargectl/pull/20))
- **Other programs can no longer replace the root helper.** ([#20](https://github.com/tyldra/chargectl/pull/20))

### Added

- **Widgets.** Charge comes in every size macOS offers, from Small to Extra
  Large Portrait. Power, Health, Today, Full by, Controls and Time left come in
  Small and Medium, and Ring in Small. Each kind answers one question; Controls,
  Full by and the larger Charge sizes have buttons that change the limit, Top Up,
  Discharge or skip a full charge without opening the app. ([#20](https://github.com/tyldra/chargectl/pull/20))
- **Control Center controls** for charge control (showing your limit), Top Up,
  Discharge and Full by, which can also sit in the menu bar. ([#20](https://github.com/tyldra/chargectl/pull/20))
- **Full by.** Control › Full by charges to 100% just in time for a time you
  set, once, on weekdays, every day or on chosen days, then goes back to your
  limit. Charging starts only as early as the charge needs, so the battery isn't
  kept full for hours. Stopping it skips that time. ([#20](https://github.com/tyldra/chargectl/pull/20))
- **Battery health over time.** History keeps one summary a day for years:
  health, cycles, hours at 90% or more and the warmest moment. A new card shows
  them over a month, three months, a year or everything. ([#20](https://github.com/tyldra/chargectl/pull/20))
- **Shortcuts actions.** Set the limit, turn charge control on or off, Top Up,
  Discharge, stop a job, charge to full by a time, turn Full by off, and get the
  battery's charge. ([#20](https://github.com/tyldra/chargectl/pull/20))
- **Notifications** for problems (on), finished jobs (on) and the limit being
  reached (off); Settings › Notifications. ([#20](https://github.com/tyldra/chargectl/pull/20))
- **A warning when the charger is too weak.** Plugged in, yet the battery runs
  down for a minute: Chargectl says the charger can't keep up. ([#20](https://github.com/tyldra/chargectl/pull/20))
- **A check that charge control works.** If the helper cuts wall power and the
  battery keeps charging for 30 seconds, Chargectl warns that a macOS or firmware
  update may have changed how charging is controlled. ([#20](https://github.com/tyldra/chargectl/pull/20))

### Changed

- **A redesigned dashboard and menu bar.** Every page now uses the same calm
  cards, one green accent and a black status pill at the top that confirms each
  change. Overview shows power flowing from the charger to the Mac and the
  battery, and the charge over the last hour, 6 or 24 hours. Control puts the
  limit first, on a slider with a ruler and the sailing range drawn in, and reads
  the rules back as one sentence; turning charge control off asks first.
  History adds four totals for the range, the charger connection under the
  chart and one crosshair across all charts. Logs groups lines from the same
  second, splits them by day, marks helper restarts and adds search (⌘F) and
  Copy. Settings shows a menu bar preview and appearance as small windows, and
  asks before removing the helper. ([#20](https://github.com/tyldra/chargectl/pull/20))
- **The menu bar ring shows your limit.** Its track ends at the charge limit, so
  a closed ring means the battery is held there, and a small symbol shows
  charging, holding, discharging or a missing helper. ([#20](https://github.com/tyldra/chargectl/pull/20))
- **A calmer setup window.** Each of the four steps shows one picture, a title,
  a sentence and only that step's controls. A diagram shows what the helper
  connects, the install checklist ticks off as it goes, the limit uses the same
  slider as Control, and the last step shows where Chargectl sits in the menu
  bar. ([#20](https://github.com/tyldra/chargectl/pull/20))
- **The helper writes much less to disk and keeps more log.** History and log
  entries are appended one line at a time instead of rewriting the whole file
  every minute (about 280 MB a day at a full day of history), and the log keeps
  the last 2,000 lines instead of 300. Files from older versions are moved over
  on the first start. ([#20](https://github.com/tyldra/chargectl/pull/20))
- **The app keeps hearing from the helper while macOS's battery service is
  slow.** Status, history and logs are answered without waiting for it, and the
  helper asks it for the charge limit once per check instead of up to four
  times plus once for every status request. ([#20](https://github.com/tyldra/chargectl/pull/20))

### Fixed

- **Limits macOS can't hold stay held while the Mac sleeps.** Where macOS's own
  limit can't go as low as yours, or isn't available, the helper used to
  reconnect wall power before sleep, and the Mac could charge to macOS's limit
  or to full overnight. Now wall power stays cut while asleep when the charge is
  at least at the lower bound and 30%, so it only drifts down a little. ([#20](https://github.com/tyldra/chargectl/pull/20))
- **Wall power comes back when the battery cannot be read.** After three failed
  readings in a row the helper reconnects the charger instead of leaving the Mac
  running down its battery. ([#20](https://github.com/tyldra/chargectl/pull/20))
- **A limit below 80% no longer flickers wall power the first time macOS
  refuses it.** The helper now decides again at once, instead of applying the
  old decision after switching to holding the limit with wall power. ([#20](https://github.com/tyldra/chargectl/pull/20))
- **Plugging in inside the sailing range no longer charges.** With a 55% limit
  and 7% sailing, plugging in at 52% started charging to 55%. The charge is now
  held where it is, and charging starts only once it drifts down to 48%, the
  same as after reaching the limit. ([#20](https://github.com/tyldra/chargectl/pull/20))

## [0.1.10] - 2026-10-27

**The helper comes back by itself after a macOS update, and holding above the
limit no longer discharges the battery.**

### Fixed

- **"Install the helper" after a macOS update.** A macOS update moves
  third-party files aside and puts them back after launchd has started the
  system's daemons, so the helper's job was missing until the next restart. The
  helper now keeps a narrow sudoers rule that lets the app start it again
  without a password, and the app does so as soon as it sees the job missing.
  Installs from 0.1.9 get the rule when the helper first runs 0.1.10. ([#15](https://github.com/tyldra/chargectl/pull/15))
- **Discharging while holding above the limit.** After a restart the battery
  gauge can read a percent higher than before. The hold stayed at the old
  reading, so macOS's limit sat below the charge and discharged the battery at
  over 20 W. With macOS's limit available, the hold now follows the reading
  while the battery is not charging, and a starting helper forgets the old
  hold. ([#15](https://github.com/tyldra/chargectl/pull/15))

## [0.1.9] - 2026-10-27

### Fixed

- **Slow reopen after an automatic update.** The updated app now starts right
  away instead of after 30 seconds, and the helper no longer stops a copy that
  started after the update. ([#14](https://github.com/tyldra/chargectl/pull/14))

## [0.1.8] - 2026-10-27

### Added

- **Automatic updates.** Chargectl checks GitHub for a new release a minute
  after it starts and every six hours, and installs it while its windows are
  closed. The helper restarts into the new version and reopens the app. Each
  download is checked against its published SHA-256 and code signature. On by
  default; turn it off, check now or install a waiting version in Settings ›
  Updates. The Homebrew cask is marked as updating itself. ([#13](https://github.com/tyldra/chargectl/pull/13))

## [0.1.7] - 2026-10-27

### Fixed

- **Top Up stopped at 80% and changed the limit.** macOS has no 100% charge
  limit: asking for 100% switches its limit off. Chargectl saw the limit off,
  switched it back on, macOS restored its 80% default, and Chargectl took that
  as a limit you had chosen in System Settings. Charging to 100% (Top Up,
  Calibrate, or a 100% limit) now switches macOS's limit off, and changes made
  while a job runs are no longer taken as yours. ([#12](https://github.com/tyldra/chargectl/pull/12))

## [0.1.6] - 2026-10-21

**Uninstall leaves nothing of Chargectl behind.**

### Fixed

- **Dock tile.** Uninstall removes Chargectl from the Dock, whether pinned or
  under recent apps, instead of leaving a question-mark icon. ([#11](https://github.com/tyldra/chargectl/pull/11))
- **Homebrew leftovers.** Uninstall also removes the cached download and the
  `tyldra/tools` tap when nothing else from it is installed, along with
  Homebrew's record of the cask. ([#11](https://github.com/tyldra/chargectl/pull/11))
- **Crash reports.** Uninstall, `scripts/uninstall.sh` and `brew uninstall
  --zap` remove the crash reports macOS wrote for the helper. ([#11](https://github.com/tyldra/chargectl/pull/11))
- **Homebrew commands.** Homebrew now loads casks from other taps only when they
  are named in full, so the docs and the cask use `tyldra/tools/chargectl`.
  ([#11](https://github.com/tyldra/chargectl/pull/11))

## [0.1.5] - 2026-10-21

**The helper keeps working across updates and restarts, and holds the charge
above the limit as it should.**

### Changed

- **Helper installed with your password.** Install Helper now adds the helper as
  a launchd daemon after asking for your administrator password, instead of
  through Login Items. macOS ties a Login Items approval to the exact build when
  an app has no Team ID, so after every update it refused to start the helper
  ("Launch Constraint Violation") and the app said the helper had stopped. Builds
  signed with a team still use Login Items. ([#10](https://github.com/tyldra/chargectl/pull/10))
- **macOS's limit stays during restarts.** Shutting down, restarting or updating
  reconnects wall power but leaves macOS's charge limit at yours, so it holds
  until the helper runs again. Turning charge control off, removing the helper
  and uninstalling still restore your own limit. ([#10](https://github.com/tyldra/chargectl/pull/10))

### Fixed

- **"The helper stopped" after a restart.** Right after the Mac starts,
  PowerUI can take a minute to answer, and the helper did not accept the app's
  connection until it had. It now answers at once and finishes starting in the
  background. ([#10](https://github.com/tyldra/chargectl/pull/10))
- **Discharging above the limit with automatic discharge off.** After a
  restart, or when macOS stopped charging a percent past the limit, Chargectl
  cut wall power and discharged to the limit. It now holds the charge on the
  charger; only charging past the limit cuts wall power. ([#10](https://github.com/tyldra/chargectl/pull/10))
- **Misleading macOS limit notice.** "macOS's own charge limit is running the Mac
  on battery" appeared while the helper was starting. It now appears only when
  no helper is installed. ([#10](https://github.com/tyldra/chargectl/pull/10))
- **Deleting the app removes the helper.** The helper now hands charging back to
  macOS and deletes its launchd job and data once Chargectl.app has been gone
  for 30 seconds, and `brew uninstall --zap` also removes the launchd job. ([#10](https://github.com/tyldra/chargectl/pull/10))

## [0.1.4] - 2026-10-21

**Updates now restart the helper and reopen Chargectl by themselves.**

### Added

- **Reopen after an update.** When Chargectl was running, the helper stops any
  copy still running old code and reopens the new version once an update
  replaces the app, whether through Homebrew, `scripts/install.sh` or by hand.
  ([#9](https://github.com/tyldra/chargectl/pull/9))
- **Old helper notice.** If the helper keeps running an older version, the app
  says so and opens Login Items, where turning Chargectl off and on restarts
  it. ([#9](https://github.com/tyldra/chargectl/pull/9))

### Fixed

- **The helper follows the app again.** It never restarted into a new version
  and did not remove itself when the app was deleted, because it looked for its
  own executable at a relative path. Updating from 0.1.3 or earlier needs one
  restart of the helper; the app shows how. ([#9](https://github.com/tyldra/chargectl/pull/9))
- **Version in Settings.** It always showed 0.1.0. ([#9](https://github.com/tyldra/chargectl/pull/9))
- **Homebrew stops the app before an upgrade.** Chargectl turns Quit into
  closing its window, so the cask now stops it with a signal. ([#9](https://github.com/tyldra/chargectl/pull/9))

## [0.1.3] - 2026-10-20

**The Estimate shows time to your limit, and a new card lists the apps using
significant energy.**

### Added

- **Using Significant Energy.** A card on the Overview lists the apps using the
  most power, averaged over the last minute. A browser's helpers count for the
  browser, and commands count for the terminal that started them. ([#8](https://github.com/tyldra/chargectl/pull/8))

### Changed

- **Time to where the charge is going.** The Estimate counts to your limit while
  charging to it ("until 70%"), to the lower bound while sailing, to the target
  while discharging, and to empty on battery, instead of always to full. While
  holding, it says so. ([#8](https://github.com/tyldra/chargectl/pull/8))

## [0.1.2] - 2026-10-20

### Fixed

- **Uninstall clears Homebrew's record.** Settings › Uninstall Chargectl and
  `scripts/uninstall.sh` now also remove Homebrew's record of the cask. Before,
  the next `brew install` failed with "It seems the App source
  '/Applications/Chargectl.app' is not there". ([#6](https://github.com/tyldra/chargectl/pull/6))

## [0.1.1] - 2026-10-20

### Fixed

- **Holding above the limit after a change.** With automatic discharge off,
  lowering the limit below the charge or turning automatic discharge off while
  plugged in cut wall power and discharged to the limit. Chargectl now holds the
  current charge on the charger, as it does when you plug in above the limit. ([#5](https://github.com/tyldra/chargectl/pull/5))

## [0.1.0] - 2026-10-20

**The first release of Chargectl: battery charge limits for Apple silicon
MacBooks, from the menu bar.**

### Added

- **Charge limit from 20% to 100%.** Charging stops at the limit and the Mac
  runs on the charger. macOS's own charge limit holds it, also while Chargectl
  is closed, and stays in sync with System Settings › Battery.
- **Sailing.** After reaching the limit, the charge may drift down a few
  percent before charging resumes, so the battery is not topped up all day.
- **Above the limit.** Plugged in above the limit, hold the current charge or
  discharge down to the limit.
- **Overcharge guard.** When macOS charges to 100% anyway, or after "Charge to
  Full Now", wall power is cut until the charge is back at the limit.
- **Jobs.** Top up to 100% once, discharge to the limit, or calibrate the
  battery gauge.
- **Heat, sleep and MagSafe.** Pause charging while the battery is warm, choose
  whether discharging continues during sleep, and turn the MagSafe light off.
- **Live readings.** Charger, Mac and battery power every second, battery
  health, cycles and temperature, time to full or empty, 24 hours of history
  and a log of what the battery and Chargectl did.
- **Menu bar panel and dashboard.** A welcome window installs the helper and
  sets your first limit, and opens again until setup is done.
- **Clean uninstall.** Settings › Uninstall Chargectl or `scripts/uninstall.sh`
  hands charging back to macOS and removes every file Chargectl added.
- **Homebrew.** `brew install --cask tyldra/tools/chargectl`.

[Unreleased]: https://github.com/tyldra/chargectl/compare/v0.6.1...HEAD
[0.6.1]: https://github.com/tyldra/chargectl/compare/v0.6.0...v0.6.1
[0.6.0]: https://github.com/tyldra/chargectl/compare/v0.5.1...v0.6.0
[0.5.1]: https://github.com/tyldra/chargectl/compare/v0.5.0...v0.5.1
[0.5.0]: https://github.com/tyldra/chargectl/compare/v0.4.3...v0.5.0
[0.4.3]: https://github.com/tyldra/chargectl/compare/v0.4.2...v0.4.3
[0.4.2]: https://github.com/tyldra/chargectl/compare/v0.4.1...v0.4.2
[0.4.1]: https://github.com/tyldra/chargectl/compare/v0.4.0...v0.4.1
[0.4.0]: https://github.com/tyldra/chargectl/compare/v0.3.12...v0.4.0
[0.3.12]: https://github.com/tyldra/chargectl/compare/v0.3.11...v0.3.12
[0.3.11]: https://github.com/tyldra/chargectl/compare/v0.3.10...v0.3.11
[0.3.10]: https://github.com/tyldra/chargectl/compare/v0.3.9...v0.3.10
[0.3.9]: https://github.com/tyldra/chargectl/compare/v0.3.8...v0.3.9
[0.3.8]: https://github.com/tyldra/chargectl/compare/v0.3.7...v0.3.8
[0.3.7]: https://github.com/tyldra/chargectl/compare/v0.3.6...v0.3.7
[0.3.6]: https://github.com/tyldra/chargectl/compare/v0.3.5...v0.3.6
[0.3.5]: https://github.com/tyldra/chargectl/compare/v0.3.4...v0.3.5
[0.3.4]: https://github.com/tyldra/chargectl/compare/v0.3.3...v0.3.4
[0.3.3]: https://github.com/tyldra/chargectl/compare/v0.3.2...v0.3.3
[0.3.2]: https://github.com/tyldra/chargectl/compare/v0.3.1...v0.3.2
[0.3.1]: https://github.com/tyldra/chargectl/compare/v0.3.0...v0.3.1
[0.3.0]: https://github.com/tyldra/chargectl/compare/v0.2.10...v0.3.0
[0.2.10]: https://github.com/tyldra/chargectl/compare/v0.2.9...v0.2.10
[0.2.9]: https://github.com/tyldra/chargectl/compare/v0.2.8...v0.2.9
[0.2.8]: https://github.com/tyldra/chargectl/compare/v0.2.7...v0.2.8
[0.2.7]: https://github.com/tyldra/chargectl/compare/v0.2.6...v0.2.7
[0.2.6]: https://github.com/tyldra/chargectl/compare/v0.2.5...v0.2.6
[0.2.5]: https://github.com/tyldra/chargectl/compare/v0.2.4...v0.2.5
[0.2.4]: https://github.com/tyldra/chargectl/compare/v0.2.3...v0.2.4
[0.2.3]: https://github.com/tyldra/chargectl/compare/v0.2.2...v0.2.3
[0.2.2]: https://github.com/tyldra/chargectl/compare/v0.2.1...v0.2.2
[0.2.1]: https://github.com/tyldra/chargectl/compare/v0.2.0...v0.2.1
[0.2.0]: https://github.com/tyldra/chargectl/compare/v0.1.10...v0.2.0
[0.1.10]: https://github.com/tyldra/chargectl/compare/v0.1.9...v0.1.10
[0.1.9]: https://github.com/tyldra/chargectl/compare/v0.1.8...v0.1.9
[0.1.8]: https://github.com/tyldra/chargectl/compare/v0.1.7...v0.1.8
[0.1.7]: https://github.com/tyldra/chargectl/compare/v0.1.6...v0.1.7
[0.1.6]: https://github.com/tyldra/chargectl/compare/v0.1.5...v0.1.6
[0.1.5]: https://github.com/tyldra/chargectl/compare/v0.1.4...v0.1.5
[0.1.4]: https://github.com/tyldra/chargectl/compare/v0.1.3...v0.1.4
[0.1.3]: https://github.com/tyldra/chargectl/compare/v0.1.2...v0.1.3
[0.1.2]: https://github.com/tyldra/chargectl/compare/v0.1.1...v0.1.2
[0.1.1]: https://github.com/tyldra/chargectl/compare/v0.1.0...v0.1.1
[0.1.0]: https://github.com/tyldra/chargectl/releases/tag/v0.1.0
