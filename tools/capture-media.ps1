<#
.SYNOPSIS
    Records the running InteriorPres build and exports optimised GIFs and stills
    for the showcase repository.

.DESCRIPTION
    Wraps ffmpeg's gdigrab capture and a two-pass palettegen/paletteuse GIF
    encode. Raw clips are written to captures/ (gitignored); exported media
    lands in media/gifs/ and media/screenshots/.

    Requires ffmpeg on PATH.

.PARAMETER Mode
    Record  - capture a clip to captures/<Name>.mp4
    Convert - convert captures/<Name>.mp4 to media/gifs/<Name>.gif
    Both    - record then convert
    Stills  - extract JPEG frames from captures/<Name>.mp4 at -Timestamps

.PARAMETER Name
    Base filename, without extension. Use the exact names from media/README.md.

.PARAMETER Seconds
    Recording duration. Recording begins after -Delay seconds.

.PARAMETER Delay
    Seconds to wait before recording starts, so you can focus the build window
    and get into position. Default 5.

.PARAMETER Window
    Title of the window to capture. Default "InteriorPres". Pass "desktop" to
    capture the full screen instead.

.PARAMETER Width
    Output width in pixels for GIF/stills. Height follows the aspect ratio.

.PARAMETER Fps
    Output frame rate for the GIF. 15 is a good balance; 12 for long clips.

.PARAMETER Timestamps
    Comma-separated seconds to pull stills from, e.g. 2.0,7.5,14.0

.EXAMPLE
    .\capture-media.ps1 -Mode Both -Name walkthrough-full -Seconds 18

.EXAMPLE
    .\capture-media.ps1 -Mode Stills -Name walkthrough-full -Timestamps 2.0,7.5,14.0
#>

[CmdletBinding()]
param(
    [ValidateSet('Record', 'Convert', 'Both', 'Stills')]
    [string] $Mode = 'Both',

    [Parameter(Mandatory = $true)]
    [string] $Name,

    [int]    $Seconds    = 12,
    [int]    $Delay      = 5,
    [string] $Window     = 'InteriorPres',
    [int]    $Width      = 960,
    [int]    $Fps        = 15,
    [double[]] $Timestamps = @(),

    # GIF tuning. Lower MaxColors and a coarser dither shrink the file.
    [int]    $MaxColors  = 192,
    [int]    $JpegQuality = 3   # ffmpeg -q:v, 2 (best) .. 31 (worst)
)

$ErrorActionPreference = 'Stop'

# --- Paths -----------------------------------------------------------------
$repoRoot    = Split-Path -Parent $PSScriptRoot
$captureDir  = Join-Path $repoRoot 'captures'
$gifDir      = Join-Path $repoRoot 'media\gifs'
$shotDir     = Join-Path $repoRoot 'media\screenshots'

foreach ($d in @($captureDir, $gifDir, $shotDir)) {
    if (-not (Test-Path $d)) { New-Item -ItemType Directory -Path $d | Out-Null }
}

$clip = Join-Path $captureDir "$Name.mp4"

# --- Preflight -------------------------------------------------------------
if (-not (Get-Command ffmpeg -ErrorAction SilentlyContinue)) {
    throw "ffmpeg was not found on PATH. Install it from https://ffmpeg.org/ and reopen the shell."
}

function Invoke-Ffmpeg {
    param([string[]] $FfArgs)
    Write-Verbose ("ffmpeg " + ($FfArgs -join ' '))
    & ffmpeg -hide_banner -loglevel warning -stats @FfArgs
    if ($LASTEXITCODE -ne 0) { throw "ffmpeg exited with code $LASTEXITCODE" }
}

# --- Record ----------------------------------------------------------------
function Start-Recording {
    if ($Delay -gt 0) {
        Write-Host "Focus the build window. Recording $Seconds s in..." -ForegroundColor Cyan
        foreach ($i in ($Delay..1)) {
            Write-Host "  $i" -ForegroundColor DarkCyan
            Start-Sleep -Seconds 1
        }
    }

    # Not $input -- that is a PowerShell automatic variable.
    $grabTarget = if ($Window -eq 'desktop') { 'desktop' } else { "title=$Window" }

    Write-Host "Recording -> $clip" -ForegroundColor Green
    Invoke-Ffmpeg @(
        '-y'
        '-f', 'gdigrab'
        '-framerate', '30'
        '-draw_mouse', '0'
        '-i', $grabTarget
        '-t', "$Seconds"
        '-c:v', 'libx264'
        '-preset', 'veryfast'
        '-crf', '16'
        '-pix_fmt', 'yuv420p'
        $clip
    )
    Write-Host "Recorded $([math]::Round((Get-Item $clip).Length / 1MB, 1)) MB" -ForegroundColor Green
}

# --- Convert to GIF --------------------------------------------------------
function Convert-ToGif {
    if (-not (Test-Path $clip)) { throw "No clip at $clip. Record it first." }

    $palette = Join-Path $env:TEMP "$Name-palette.png"
    $gif     = Join-Path $gifDir "$Name.gif"
    $scale   = "fps=$Fps,scale=${Width}:-2:flags=lanczos"

    # Pass 1 - build a palette from the whole clip. stats_mode=diff weights
    # colours toward the parts of the frame that actually change, which is
    # what you want for a mostly-static interior.
    Invoke-Ffmpeg @(
        '-y', '-i', $clip
        '-vf', "$scale,palettegen=max_colors=${MaxColors}:stats_mode=diff"
        $palette
    )

    # Pass 2 - apply it. bayer dithering keeps the file far smaller than
    # floyd_steinberg on gradient-heavy interior renders.
    Invoke-Ffmpeg @(
        '-y', '-i', $clip, '-i', $palette
        '-lavfi', "$scale [x]; [x][1:v] paletteuse=dither=bayer:bayer_scale=3:diff_mode=rectangle"
        '-loop', '0'
        $gif
    )

    Remove-Item $palette -ErrorAction SilentlyContinue

    $mb = [math]::Round((Get-Item $gif).Length / 1MB, 2)
    Write-Host "Wrote $gif ($mb MB)" -ForegroundColor Green
    if ($mb -gt 8) {
        Write-Warning "Over the 8 MB guideline. Trim the clip, or retry with -Fps 12 -Width 720 -MaxColors 128."
    }
}

# --- Extract stills --------------------------------------------------------
function Export-Stills {
    if (-not (Test-Path $clip)) { throw "No clip at $clip. Record it first." }
    if ($Timestamps.Count -eq 0) { throw "-Mode Stills needs -Timestamps, e.g. -Timestamps 2.0,7.5,14.0" }

    $i = 1
    foreach ($t in $Timestamps) {
        $out = Join-Path $shotDir ("{0}-{1:d2}.jpg" -f $Name, $i)
        Invoke-Ffmpeg @(
            '-y'
            '-ss', "$t"
            '-i', $clip
            '-frames:v', '1'
            '-q:v', "$JpegQuality"
            $out
        )
        Write-Host "Wrote $out (t=${t}s)" -ForegroundColor Green
        $i++
    }
    Write-Host "Rename these to the shot names in media/README.md." -ForegroundColor Yellow
}

# --- Dispatch --------------------------------------------------------------
switch ($Mode) {
    'Record'  { Start-Recording }
    'Convert' { Convert-ToGif }
    'Both'    { Start-Recording; Convert-ToGif }
    'Stills'  { Export-Stills }
}
