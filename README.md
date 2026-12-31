<div align="center">
<img src="docs/icon.png" width="112" alt="">

# Citofono

**A notch on the side of your Mac's screen for Claude Code sessions.**

Native Swift, for macOS 26 and later on Apple silicon. No permissions needed.
</div>

Closed, it is a small black tab on the edge of the screen with one icon: a raised hand when a session asks you something, three dots while sessions work, a tick when they wait for you. Move the pointer onto it and it opens into the list of sessions, each with the icon of the app it runs in, its project, what you asked, and for how long. Click a session to bring its app forward. Without sessions it shrinks to a sliver.

Right-click the notch to move it to the other edge, nearer the top or the bottom, to open it at login, or to quit.

## Where the sessions come from

Citofono reads the session files that Grafite's hooks keep in `~/Library/Application Support/Grafite/Claude`, and never changes them. Without those files it says so and shows nothing else.

## What it does not do

- It does not take clicks meant for the window beside it: the window of the notch ignores the mouse until the pointer is on the black shape.
- It does not show over a full screen app.
- It does not answer a session for you. A click brings the app forward; the terminal's own tab is yours to pick.

## Build it

Needs Xcode and XcodeGen (`brew install xcodegen`).

    ./scripts/test.sh       # the tests of Sources/Core; they never launch the app
    ./scripts/install.sh    # builds, installs in /Applications and opens it

`Sources/Core` holds the logic with no interface code: reading a session, the order of the list, the sizes of the notch and where it sits. `Sources/Notch` draws it, and `Ink.swift` has every colour on it in one place.
