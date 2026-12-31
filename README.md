<div align="center">
<img src="docs/icon.png" width="112" alt="">

# Citofono

**A notch on the side of your Mac's screen for Claude Code: this week's usage, and your sessions.**

Native Swift, for macOS 26 and later on Apple silicon. No permissions needed. [citofono-app.netlify.app](https://citofono-app.netlify.app) has the download.

[![Tests](https://raw.githubusercontent.com/orlifera/citofono/badges/tests.svg)](https://github.com/orlifera/citofono/actions/workflows/tests.yml) [![Core coverage](https://raw.githubusercontent.com/orlifera/citofono/badges/coverage.svg)](#build-it) [![Version](https://raw.githubusercontent.com/orlifera/citofono/badges/version.svg)](https://github.com/orlifera/citofono/releases/latest)
</div>

Closed, it is a small piece of glass beside the edge of the screen: a ring that fills with this week's usage of your plan, around Claude's icon, with the percentage under it. A mark on the ring says what your sessions are doing: a raised hand when one asks you something, three dots while they work, a tick when they wait for you.

Move the pointer onto it and it opens. At the top is the week: how much is used, when it starts again, and the five hour limit. Under it, each session with the icon of the app it runs in, its project, what you asked and for how long, and how full its context is. Click a session to bring its app forward.

When a session starts to ask you something, the notch opens by itself for a few seconds and a notification arrives; a click on the notification brings the session's app forward. macOS asks once whether Citofono may notify.

Right-click the notch for Settings: the edge and the height it sits at, whether it notifies and opens by itself, whether it opens at login.

## Turn it on

Open Settings with a right click on the notch. Under **Claude Code** there are two switches, and the first time Citofono opens the window by itself:

- **Follow the sessions** has Claude Code run Citofono at each event of a session: when it starts, when you ask, when it needs your permission or an answer, when it finishes and when it ends. Citofono keeps one small file for each session in `~/Library/Application Support/Citofono/Sessions`.
- **Read usage and context** puts Citofono in front of your status line. Claude Code tells a status line how full the context is and how much of the plan's limits is used; Citofono keeps those numbers in `~/Library/Application Support/Citofono/Status`, then lets your own status line draw as before. Without a status line of yours it prints the model and the context.

Both add a line of Citofono's to `~/.claude/settings.json`, and Turn Off takes it out again. The file is copied to `settings.json.before-citofono` before the first change. The lines run Citofono only if the app is still where it was, so removing the app leaves nothing broken. A number is as old as the last time a session drew its status line, and sessions that were already open show up at their next message.

`Citofono --citofono-setup on` (or `off`) does the same from a script.

If [Grafite](https://github.com/filippogiovannoni/grafite) is on the Mac, Citofono also shows the sessions it records, and only reads its files. Claude's icon is taken from the Claude app on the Mac while Citofono runs; without the app there is a spark in its place.

## What it does not do

- It does not take clicks meant for the window beside it: the window of the notch ignores the mouse until the pointer is on the glass.
- It does not show over a full screen app.
- It does not answer a session for you. A click brings the app forward; the terminal's own tab is yours to pick.

## Build it

Needs Xcode and XcodeGen (`brew install xcodegen`).

    ./scripts/test.sh       # the tests of Sources/Core; they never launch the app
    ./scripts/install.sh    # builds, installs in /Applications and opens it

Pushing a tag like `v1.0.0` has GitHub build the app and publish it as a release. `scripts/deploy-site.sh` then publishes `site/` with it. The download is not notarized, so macOS asks you to allow it in System Settings the first time.

`scripts/pictures.sh` takes the pictures on the page: the real notch with invented sessions, over a plain wall.

`Sources/Core` holds the logic with no interface code: reading a session, the order of the list, the limits and the context, the sizes of the notch and where it sits. `Sources/Notch` draws it, and `Ink.swift` has every colour on it in one place.

## License

[MIT](LICENSE).
