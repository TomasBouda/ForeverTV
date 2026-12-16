# CurseForge upload kit: Gazzik's TV (ForeverTV)

The CurseForge project exists (ID **1805915**, in `addon/ForeverTV/ForeverTV.toc`). Paste these into the project's
settings in the CurseForge author console. Files go up through the release workflow on a `v*` tag
([ADR 0010](../docs/decisions/0010-release-pipeline.md)); its changelog comes from `CHANGELOG.md`, and
`changelog-0.4.0.md` is a shorter player-facing version for editing the file afterwards.

| Field | Value |
| --- | --- |
| Project name | Gazzik's TV (ForeverTV); renaming the CurseForge project is Tomáš's call (ADR 0011) |
| Summary | `summary.txt` |
| Description | `description.md` (switch the editor to Markdown, then paste) |
| Main category | Miscellaneous |
| Other categories | Audio & Video |
| License | MIT |
| Logo | `logo.png` (400 x 400, from `tools/Icon/icon-painted.png`) |
| Source / issues | https://github.com/TomasBouda/ForeverTV, https://github.com/TomasBouda/ForeverTV/issues |
| Game version | WoW Forever (1.60.x) |
| Release type | Release (beta only on request) |

## Images

Upload them to the project's Images tab in this order. `logo.png` is the project avatar, not a gallery image.

| File | Title | Description |
| --- | --- | --- |
| `summary.png` | Gazzik's TV | YouTube on a goblin TV inside WoW Forever. |
| `screenshots/01-tv-playing.png` | Your video, right in the game | Put the TV anywhere, at any size. The picture on the screen here is our own painting. |
| `screenshots/02-controls.png` | Real knobs and keys | Play, volume, power, skip keys and the crank that resizes it. |
| `screenshots/03-settings-drawer.png` | The settings drawer | Lock, antenna, tooltips, picture size and subtitles. |
| `screenshots/04-plain-frame.png` | The plain frame | The same controls without the brass. `/ftv tv` switches. |

Delete the old pictures (BILGEBOX on the name plate) from the gallery.

The pictures are not photos of the running game. The TV comes from AddonStudio (the addon's own code and textures);
the picture on its screen is `source/gazzik-workshop.png`, our own painting from the Gazzik's line (WoWAddons,
`design/gazziks-character`), laid where the app puts the video. No real video is shown, because it would not be ours to
publish. Rebuild:

```powershell
pwsh curseforge/source/render-tv.ps1
pwsh curseforge/source/make-images.ps1
```

`make-images.ps1 -Frame <picture>` puts a frame of a real video on the screen instead and writes to `curseforge/local`
(git-ignored). That output holds someone else's video and likeness; it never goes into the repository, and publishing it
is the uploader's call.

Still worth adding by hand: a real in-game shot with a video you may show, the gold TV button in the YouTube player and
the tray menu. Crop away personal names.
