<#
.SYNOPSIS
    Builds addon/ForeverTV/art/keys.tga (the skip keys, ADR 0018) and icon.tga (the minimap icon, ADR 0019).

    keys/make-svg.mjs draws keys/keys.svg; headless Edge renders it at 4x and it is scaled down to 256 x 128.
    The icon is the repository's icon.png at 64 x 64. Both are uncompressed 32-bit bottom-up TGA files, which WoW reads.
#>
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$art = Join-Path $root 'addon\ForeverTV\art'

function Write-Tga($image, [int]$width, [int]$height, [string]$path) {
    $bitmap = [Drawing.Bitmap]::new($width, $height, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $graphics = [Drawing.Graphics]::FromImage($bitmap)
    $graphics.InterpolationMode = 'HighQualityBicubic'
    $graphics.PixelOffsetMode = 'HighQuality'
    $graphics.DrawImage($image, 0, 0, $width, $height)
    $graphics.Dispose()
    $bytes = [byte[]]::new(18 + $width * $height * 4)
    $bytes[2] = 2
    $bytes[12] = $width -band 255; $bytes[13] = $width -shr 8
    $bytes[14] = $height -band 255; $bytes[15] = $height -shr 8
    $bytes[16] = 32; $bytes[17] = 8
    $i = 18
    for ($y = $height - 1; $y -ge 0; $y--) {
        for ($x = 0; $x -lt $width; $x++) {
            $c = $bitmap.GetPixel($x, $y)
            $bytes[$i] = $c.B; $bytes[$i + 1] = $c.G; $bytes[$i + 2] = $c.R; $bytes[$i + 3] = $c.A
            $i += 4
        }
    }
    [IO.File]::WriteAllBytes($path, $bytes)
    $bitmap
}

node (Join-Path $PSScriptRoot 'keys\make-svg.mjs')
$svg = Join-Path $PSScriptRoot 'keys\keys.svg'
$temp = Join-Path ([IO.Path]::GetTempPath()) "ftv-keys-$PID"
New-Item -ItemType Directory $temp | Out-Null
try {
    $html = Join-Path $temp 'keys.html'
    "<style>body{margin:0}svg{display:block}</style>" + (Get-Content $svg -Raw) | Set-Content $html -Encoding utf8
    $render = Join-Path $temp 'keys.png'
    $edge = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"
    $arguments = '--headless=new', '--disable-gpu', '--hide-scrollbars', '--force-device-scale-factor=4', '--window-size=256,128',
        '--default-background-color=00000000', "--user-data-dir=$temp\profile", "--screenshot=$render", "file:///$($html.Replace('\', '/'))"
    Start-Process $edge $arguments -Wait -WindowStyle Hidden
    $image = [Drawing.Image]::FromFile($render)
    $keys = Write-Tga $image 256 128 (Join-Path $art 'keys.tga')
    $image.Dispose()
    $keys.Save((Join-Path $PSScriptRoot 'keys.png'))
}
finally { Remove-Item $temp -Recurse -Force -ErrorAction SilentlyContinue }
$icon = [Drawing.Image]::FromFile((Join-Path $root 'icon.png'))
Write-Tga $icon 64 64 (Join-Path $art 'icon.tga') | Out-Null
