param(
    [string]$OutDir = "$PSScriptRoot\..\src-tauri\icons",
    [string]$SourcePng = "$PSScriptRoot\..\..\macos\Assets\AppIcon.iconset\icon_512x512@2x.png"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

Add-Type -AssemblyName System.Drawing

if (-not (Test-Path $SourcePng)) {
    throw "Source PNG not found: $SourcePng"
}
if (-not (Test-Path $OutDir)) {
    New-Item -ItemType Directory -Path $OutDir -Force | Out-Null
}

$srcBmp = [System.Drawing.Bitmap]::FromFile((Resolve-Path $SourcePng).Path)
$minX = $srcBmp.Width; $minY = $srcBmp.Height; $maxX = -1; $maxY = -1
for ($y = 0; $y -lt $srcBmp.Height; $y++) {
    for ($x = 0; $x -lt $srcBmp.Width; $x++) {
        if ($srcBmp.GetPixel($x, $y).A -gt 8) {
            if ($x -lt $minX) { $minX = $x }
            if ($y -lt $minY) { $minY = $y }
            if ($x -gt $maxX) { $maxX = $x }
            if ($y -gt $maxY) { $maxY = $y }
        }
    }
}
$srcRect = New-Object System.Drawing.Rectangle($minX, $minY, ($maxX - $minX + 1), ($maxY - $minY + 1))

function Render-LocalCosmosIcon {
    param([int]$Size)

    $bmp = New-Object System.Drawing.Bitmap($Size, $Size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.Clear([System.Drawing.Color]::Transparent)

    $margin = [Math]::Max(0.5, $Size * 0.01)
    $destSize = $Size - ($margin * 2.0)
    $destRect = New-Object System.Drawing.RectangleF($margin, $margin, $destSize, $destSize)
    $g.DrawImage($srcBmp, $destRect, [System.Drawing.RectangleF]$srcRect, [System.Drawing.GraphicsUnit]::Pixel)
    $g.Dispose()

    return $bmp
}

function Save-PngIcon {
    param([int]$Size, [string]$Path)
    $bmp = Render-LocalCosmosIcon -Size $Size
    $bmp.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
}

function Save-MultiSizeIco {
    param([int[]]$Sizes, [string]$Path)
    $frames = @()
    foreach ($sz in $Sizes) {
        $bmp = Render-LocalCosmosIcon -Size $sz
        $ms = New-Object System.IO.MemoryStream
        $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
        $bmp.Dispose()
        $frames += @{
            Size = $sz
            Bytes = $ms.ToArray()
        }
        $ms.Dispose()
    }

    $fs = [System.IO.File]::Open($Path, [System.IO.FileMode]::Create, [System.IO.FileAccess]::Write)
    $bw = New-Object System.IO.BinaryWriter($fs)

    $bw.Write([uint16]0)
    $bw.Write([uint16]1)
    $bw.Write([uint16]$frames.Count)

    $offset = 6 + (16 * $frames.Count)
    foreach ($f in $frames) {
        $dim = if ($f.Size -ge 256) { [byte]0 } else { [byte]$f.Size }
        $bw.Write($dim)
        $bw.Write($dim)
        $bw.Write([byte]0)
        $bw.Write([byte]0)
        $bw.Write([uint16]1)
        $bw.Write([uint16]32)
        $bw.Write([uint32]$f.Bytes.Length)
        $bw.Write([uint32]$offset)
        $offset += $f.Bytes.Length
    }

    foreach ($f in $frames) {
        $bw.Write($f.Bytes)
    }

    $bw.Flush()
    $bw.Dispose()
    $fs.Dispose()
}

try {
    Save-PngIcon -Size 32 -Path (Join-Path $OutDir "32x32.png")
    Save-PngIcon -Size 64 -Path (Join-Path $OutDir "64x64.png")
    Save-PngIcon -Size 128 -Path (Join-Path $OutDir "128x128.png")
    Save-PngIcon -Size 256 -Path (Join-Path $OutDir "128x128@2x.png")
    Save-PngIcon -Size 512 -Path (Join-Path $OutDir "icon.png")
    Save-PngIcon -Size 50 -Path (Join-Path $OutDir "StoreLogo.png")
    Save-PngIcon -Size 30 -Path (Join-Path $OutDir "Square30x30Logo.png")
    Save-PngIcon -Size 44 -Path (Join-Path $OutDir "Square44x44Logo.png")
    Save-PngIcon -Size 71 -Path (Join-Path $OutDir "Square71x71Logo.png")
    Save-PngIcon -Size 89 -Path (Join-Path $OutDir "Square89x89Logo.png")
    Save-PngIcon -Size 107 -Path (Join-Path $OutDir "Square107x107Logo.png")
    Save-PngIcon -Size 142 -Path (Join-Path $OutDir "Square142x142Logo.png")
    Save-PngIcon -Size 150 -Path (Join-Path $OutDir "Square150x150Logo.png")
    Save-PngIcon -Size 284 -Path (Join-Path $OutDir "Square284x284Logo.png")
    Save-PngIcon -Size 310 -Path (Join-Path $OutDir "Square310x310Logo.png")
    Save-MultiSizeIco -Sizes @(16, 20, 24, 32, 40, 48, 64, 128, 256) -Path (Join-Path $OutDir "icon.ico")
} finally {
    $srcBmp.Dispose()
}

Get-ChildItem $OutDir -File | Select-Object Name, Length
