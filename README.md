# ForeverTV (Gazzik's TV)

Prototype. Shows a video in a Windows window that follows a frame drawn by an addon in WoW Forever, so it looks like
part of the game. Players see it as **Gazzik's TV**, a device of the Gazzik's line
([ADR 0011](docs/decisions/0011-gazziks-tv-rebrand.md)). See [ADR 0001](docs/decisions/0001-video-window-follows-addon-markers.md).

| Part | Where |
|---|---|
| Addon, `/ftv` | `addon/ForeverTV` |
| Marker detection and tracking | `src/ForeverTV.Core` |
| Tray app, video window and local API | `src/ForeverTV.App` |
| Browser extension, Play in WoW | `extension` |

The game must run windowed or maximized (not exclusive fullscreen).

The addon sends a protocol number to the app; if one of the two is too old, the TV says which one to update
([ADR 0016](docs/decisions/0016-addon-app-protocol-check.md)).

```powershell
dotnet test ForeverTV.slnx
```

```powershell
node --test extension/test/extension.test.mjs
```

```powershell
dotnet run --project src/ForeverTV.App
```

```powershell
dotnet run --project src/ForeverTV.App -- --video https://youtu.be/dQw4w9WgXcQ
```

The app sits in the tray (see [ADR 0006](docs/decisions/0006-tray-app-with-local-api.md)). Tray menu: Play/Pause,
Mute, Subtitles (off by default), Paste YouTube link (takes the clipboard or asks), Recent videos, Pair browser, Start with Windows (off by
default), Logs, Exit. A left click on the icon toggles pause. Starting the app again with a link hands the link to
the running app. A video sent while the TV frame is hidden waits paused until you open it with `/ftv`.

In game: TUNE in the TV casing, the Pause/Play button in the plain frame, or `/ftv pause` and `/ftv play`.
Volume: click the copper knob under TUNE in the casing or the Vol button in the plain frame (left louder, right quieter), turn
the mouse wheel over it, or `/ftv vol 0-10` (`+` and `-` step). The app shows a VOL bar over the video. Until you set
it, the video keeps YouTube's own volume.

Skip: the keys on the casing's bottom rail or in the plain frame's footer go back or forward 10 seconds or 1 minute;
`/ftv skip 30` and `/ftv skip -30` take any number of seconds, rounded to tens. The app shows the new time over the video.

Keys: Options, Keybindings, Gazzik's TV has the TV on/off, play/pause and the four skips; none is bound at first. The
minimap button turns the TV on or off (left click) and plays or pauses (right click); `/ftv minimap` hides it.

Subtitles: the CC switch on the casing's settings board, the Subtitles row in the plain frame's settings, `/ftv cc`
(`on`, `off`) or the tray menu. They are off by default.

`/ftv reset` (or the RESET pad in the casing's settings drawer) puts the TV back to its default size in the middle of
the screen. The frame never grows larger than the screen, so the resize corner stays reachable.

The gear in the plain frame's title bar opens its settings beside the frame: lock, tooltips, subtitles, minimap icon,
picture size S/M/L, reset and a switch to the TV casing (the casing keeps them in its settings drawer).

### Browser extension

Install once (Edge or Chrome): open `edge://extensions` (or `chrome://extensions`), turn on Developer mode,
Load unpacked, choose the `extension` folder. The options page opens: in the tray menu choose Pair browser, paste
the token, Save and test.

On a YouTube video: the gold TV button in the player bar, the toolbar icon, or right-click the page or any YouTube
link, Play in WoW. The video continues in WoW from the same second and the browser tab pauses. After changing the
extension's files press Reload on its card. See [ADR 0007](docs/decisions/0007-browser-extension.md).

### Local API

Listens on `http://127.0.0.1:5241` only. `GET /health` is open. `POST /play`, `POST /pause`, `POST /resume` and
`GET /status` need the header `X-ForeverTV-Token` (tray menu, Pair browser copies it) and refuse requests with a
web page `Origin`. `/play` takes `{ "url": "<YouTube link>" }` or `{ "videoId": "...", "start": 30, "playlistId": "..." }`.

```powershell
curl.exe -s http://127.0.0.1:5241/health
```

```powershell
curl.exe -s -X POST http://127.0.0.1:5241/play -H "X-ForeverTV-Token: $(Get-Clipboard)" -H "Content-Type: application/json" --data-binary '@play.json'
```

Settings (`port`, `token`, `muted`, recent videos) and logs live in `%LOCALAPPDATA%\ForeverTV`. Set
`FOREVERTV_HOME` to use another folder, for example for a test instance on another port.

`/ftv tv` toggles the optional painted goblin TV casing: golden brass and copper, rivets, gears, orange-bulb
rabbit ears, a TUNE dial, power switch, brass resize crank, speaker grille, green glass jewel and a gold BILGEBOX brand plate. It is off
by default and remembered between sessions. Toggle it at any time, including in combat. Drag the casing to move the
frame. Click TUNE to play/pause, click the power switch to hide the frame, and drag the bottom-right brass crank
to resize. Hover each control for its GameTooltip. `/ftv` turns the frame back on. The dial's painted pointer
changes position with playback, including changes from `/ftv pause` and `/ftv play`.

TV mode hides the title counters, plain Pause/Play and close buttons, footer help, grey resize grip and waiting
message. Brass bezel strips fill only the title area above the top marker row and the footer below the bottom
marker row. Switching TV mode off restores the original UI. Fixed corners and control details surround uniform
stretchable edges. Video and marker geometry follow the existing protocol. See [ADR 0005](docs/decisions/0005-controls-in-the-tv-casing.md).
Painted masters, prompts, slice contracts, a reproducible Python/Pillow build and the offline
[contact sheet](tools/TVArt/preview.png) are in [tools/TVArt](tools/TVArt/README.md). To rebuild the shipped uncompressed
32-bit TGA textures:

```powershell
python tools/TVArt/make-art.py
```

The contact sheet and source tests were checked; actual texture loading and combat interaction in WoW Forever
still require in-game verification.

Measurements go to `%LOCALAPPDATA%\ForeverTV\logs` and to the tray menu's Logs window.

Icons (app `icon.png`/`icon.ico` and `extension/icons`): `py tools/Icon/make-icon.py`. It uses `tools/Icon/icon-painted.png` when that file exists, otherwise the painted TV master.

## Releases

One version for app, addon and extension: `VersionPrefix` in `Directory.Build.props` (see
[ADR 0010](docs/decisions/0010-release-pipeline.md)). Every push to master refreshes the `nightly` pre-release.
To release: rename the CHANGELOG heading to `## x.y.z — date`, set `VersionPrefix`, commit, then push the tag.

```powershell
git tag v0.1.0; git push origin v0.1.0
```

The tag publishes `ForeverTV-win-x64.zip` (portable exe, updates itself), the addon zip to CurseForge and the
extension to the Chrome Web Store, and attaches both zips to the GitHub release. Package locally without uploading:

```powershell
./tools/Publish-CurseForge.ps1 -DryRun; ./tools/Publish-ChromeWebStore.ps1 -DryRun
```

Repository settings: secrets `UPDATE_SIGNING_KEY`, `CURSEFORGE_API_TOKEN`, `CWS_CLIENT_ID`, `CWS_CLIENT_SECRET`,
`CWS_REFRESH_TOKEN`; variables `CWS_PUBLISHER_ID`, `CWS_EXTENSION_ID`. Store listing texts are in
[docs/store](docs/store/chrome-web-store.md); [PRIVACY.md](PRIVACY.md) is the extension's privacy policy.

## License

[MIT](LICENSE). Not affiliated with or endorsed by Blizzard Entertainment. The addon reads nothing from the game and the app sends nothing into it; the video window only follows a frame the addon draws.
