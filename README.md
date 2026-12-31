<div align="center">
<img src="docs/icon.png" width="112" alt="">

# Citofono

**A notch on the side of your Mac's screen for Claude Code: this week's usage, and your sessions.**

Native Swift, for macOS 26 and later on Apple silicon. No permissions needed.
</div>

Closed, it is a small piece of glass beside the edge of the screen: a ring that fills with this week's usage of your plan, around Claude's icon, with the percentage under it. A mark on the ring says what your sessions are doing: a raised hand when one asks you something, three dots while they work, a tick when they wait for you.

Move the pointer onto it and it opens. At the top is the week: how much is used, when it starts again, and the five hour limit. Under it, each session with the icon of the app it runs in, its project, what you asked and for how long, and how full its context is. Click a session to bring its app forward.

When a session starts to ask you something, the notch opens by itself for a few seconds and a notification arrives; a click on the notification brings the session's app forward. macOS asks once whether Citofono may notify.

Right-click the notch to turn the notifications off, to move it to the other edge, nearer the top or the bottom, to open it at login, or to quit.

## Where the numbers come from

- **Sessions:** the files that Grafite's hooks keep in `~/Library/Application Support/Grafite/Claude`. Citofono reads them and never changes them.
- **Usage and context:** Claude Code tells its status line the context of the session and the limits of the plan. A few lines in the status line script save them in `~/Library/Application Support/Citofono/Status`, one small file for each session:

      (
        dir="$HOME/Library/Application Support/Citofono/Status"
        id=$(echo "$input" | jq -r '.session_id // empty' | tr -cd 'A-Za-z0-9-')
        [ -n "$id" ] && mkdir -p "$dir" && echo "$input" | jq -c '{id: .session_id, context: .context_window, limits: .rate_limits, model: .model.display_name, at: now}' > "$dir/.$id.tmp" && mv "$dir/.$id.tmp" "$dir/$id.json"
      ) >/dev/null 2>&1

  Here `$input` is what the script read from its standard input. A number is as old as the last time a session drew its status line, and a session shows no context until it has drawn one.
- **Claude's icon:** taken from the Claude app on this Mac while Citofono runs. Without the app there is a spark in its place.

## What it does not do

- It does not take clicks meant for the window beside it: the window of the notch ignores the mouse until the pointer is on the glass.
- It does not show over a full screen app.
- It does not answer a session for you. A click brings the app forward; the terminal's own tab is yours to pick.

## Build it

Needs Xcode and XcodeGen (`brew install xcodegen`).

    ./scripts/test.sh       # the tests of Sources/Core; they never launch the app
    ./scripts/install.sh    # builds, installs in /Applications and opens it

`Sources/Core` holds the logic with no interface code: reading a session, the order of the list, the limits and the context, the sizes of the notch and where it sits. `Sources/Notch` draws it, and `Ink.swift` has every colour on it in one place.
