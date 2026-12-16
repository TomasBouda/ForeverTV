# Changelog

## 0.4.0 — 2026-12-16

### Features
- Skip keys on the TV: back or forward 10 seconds or 1 minute. They are on the casing's bottom rail and in the plain
  frame's footer; quick presses add up, and the app shows the skip and the new time over the video. Also
  `/ftv skip 30` and `/ftv skip -30`.
- Key bindings (Options, Keybindings, Gazzik's TV): turn the TV on or off, play or pause, and the four skips.
- A minimap button: click turns the TV on or off, right click plays or pauses, drag moves it. `/ftv minimap` or the
  plain frame's settings hide it.

### Changes
- This addon needs app 0.4.0 or newer; an older app says so over the video.

### Bug fixes
- The video no longer disappears and pauses when you hover the volume knob, or another control, with the TV near the
  edge of the screen. The tooltip covered one of the TV's corner markers; tooltips now always stay off the TV.

## 0.3.0 — 2026-12-08

### Features
- Tray menu: **Subtitles** switches YouTube subtitles on or off; they are off by default.
- A **CC** switch on the TV's settings board, a Subtitles row in the plain frame's settings and `/ftv cc` turn
  subtitles on or off from the game.
- The addon and the app check that they fit together. If one of them is too old, the TV shows which one to update
  and the app sends a notification. The NO SIGNAL screen names the app version the addon needs.

### Changes
- Videos no longer show subtitles unless you turn them on.
- The TV casing no longer has thick brass strips inside above and below the picture; the TV is 48 pixels lower.
  The smallest picture is a little taller so the controls still fit.

### Bug fixes
- None.

## 0.2.0 — 2026-11-30

### Features
- ForeverTV is now **Gazzik's TV**, a Gazzik Industries Telecom device. It keeps the narrow brass casing; the
  nameplate says Gazzik's TV and a new hand crank resizes it (`/ftv tv`).
- The model plate on the casing shows the TV's own serial number and maker in its tooltip.
- With the TV on and no picture yet, the screen says NO SIGNAL in green phosphor.
- A latch on the control column slides out a drawer with the TV's settings: LOCK, antenna, tooltips and casing
  switches, a SIZE jumper (S, M, L picture) and a RESET pad.
- Under the settings board lives the rat that powers the TV. He runs while it plays; click him to make him sprint.
- A copper volume knob under TUNE: left click or wheel up is louder, right click or wheel down quieter; its
  pointer shows the volume and a `VOL` bar shows over the video. The plain frame has a Vol button;
  `/ftv vol 0-10` works everywhere.
- `/ftv reset` puts the TV back to its default size in the middle of the screen; the RESET pad does the same.
- A gear in the plain frame opens its settings: lock, tooltips, picture size, reset and the TV casing.

### Changes
- The addon, the tray app, its windows and notifications and the browser extension are called Gazzik's TV.
  `/ftv`, the addon folder, saved settings and the app's data folder stay the same.

### Bug fixes
- The frame can no longer be resized past the screen; a frame saved too large is cut down at login, so its resize
  corner is reachable again.

## 0.1.0 — 2026-11-15

### Features
- Releases: the app updates itself from GitHub Releases (tray menu, Update and restart); the addon goes to CurseForge and the extension to the Chrome Web Store from the same version tag.
- Browser extension for Edge and Chrome: Play in WoW from a button in the YouTube player bar, the toolbar icon or the right-click menu; continues from the same second and pauses the browser tab.
- Extension options page to pair with the tray app and test the connection.
- Tray app instead of the console: Paste YouTube link, Recent videos, Play/Pause, Mute, Logs and an optional Start with Windows.
- Local API on 127.0.0.1 for the browser extension: play, pause, resume and status, protected by a pairing token (tray menu, Pair browser); open `/health`.
- A second start or a link argument hands the video to the running app.
- Shows the video title and explains YouTube errors (embedding not allowed, video not found) in a notification.
- Painted app and extension icon: the golden TV in a gold frame on a blue background.
- Integrated TV controls with hover tooltips: TUNE plays/pauses with two painted pointer states, the power switch
  hides the frame, and a bottom-right brass crank resizes it.
- Optional goblin TV casing for the addon, toggled with `/ftv tv` and remembered between sessions.
- Prototype: a video window that follows a frame in WoW Forever and lets clicks through to it.
- Play/pause from the addon: a title bar button and `/ftv pause | play`, also in combat.
- `--mute` starts the video muted.

### Changes
- The plain frame shows "ForeverTV" in its title bar instead of the prototype click counters.
- Renamed from ForeverScreen to ForeverTV: addon ForeverTV with `/ftv`, app ForeverTV.exe, extension ForeverTV - Play in WoW. Settings and the pairing token move over on the first start.
- The video stays visible when WoW is not the active window (for example a browser on another monitor); windows over WoW cover it, and it hides with a minimized WoW.
- TV mode hides the plain controls, counters, help and waiting text, filling title/footer interiors with brass
  bezel art. Turning TV mode off restores the original UI.
- Repainted the optional BILGEBOX TV casing in warm golden brass and copper, with sculpted bevels, gears, dials,
  speaker grille, green jewel and orange-bulb antenna. Fixed details and uniform edge slices preserve resizing.

### Bug fixes
- Repainted complete circular TV knobs with clear margins and removed overlapping TUNE/GAIN labels; the upper
  control column now joins its stretchable middle continuously.
- Hiding the frame or switching skins during resizing releases and saves the size.
- `--video` crashed on start (wrong thread mode for WebView2).
- (Console era) Closing the console no longer leaves the browser holding the profile, which stopped the next start from showing video.
