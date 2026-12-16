# Builds the CurseForge gallery pictures and the summary banner from images.html with headless Edge.
# Run render-tv.ps1 first when the addon's look has changed.
# -Frame <picture>: a 2000 x 868 shot of the YouTube page with the video in the middle, shown on the screen instead of the
# painting. The result holds other people's work, so it goes to curseforge/local (git-ignored), never into the repository.
param([string]$Frame)
$ErrorActionPreference = 'Stop'
$edge = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"
$out = Split-Path $PSScriptRoot
if ($Frame) { $out = Join-Path $out 'local'; New-Item -ItemType Directory (Join-Path $out 'screenshots') -Force | Out-Null }
$page = "file:///$((Join-Path $PSScriptRoot 'images.html').Replace('\', '/'))"
if ($Frame) { $page += "?frame=file:///$((Resolve-Path $Frame).Path.Replace('\', '/'))" }
$cards = [ordered]@{
    'summary'  = 'summary.png', '2000,568'
    'tv'       = 'screenshots\01-tv-playing.png', '1600,900'
    'controls' = 'screenshots\02-controls.png', '1600,900'
    'settings' = 'screenshots\03-settings-drawer.png', '1600,900'
    'plain'    = 'screenshots\04-plain-frame.png', '1600,900'
}
$temp = Join-Path ([IO.Path]::GetTempPath()) "ftv-cf-$PID"
try {
    foreach ($id in $cards.Keys) {
        $file = Join-Path $out $cards[$id][0]
        $arguments = '--headless=new', '--disable-gpu', '--hide-scrollbars', '--allow-file-access-from-files', "--window-size=$($cards[$id][1])",
            "--user-data-dir=$temp", "--screenshot=`"$file`"", "`"$page#$id`""
        Start-Process $edge $arguments -Wait -WindowStyle Hidden
        "$file"
    }
}
finally { Remove-Item $temp -Recurse -Force -ErrorAction SilentlyContinue }
