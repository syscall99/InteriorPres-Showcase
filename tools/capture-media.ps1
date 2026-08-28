<#
.SYNOPSIS
    Records the running InteriorPres build and exports optimised animated WebP
    clips and stills for the showcase repository.

.DESCRIPTION
    Wraps ffmpeg's gdigrab capture and a libwebp_anim encode. Raw clips are
    written to captures/ (gitignored); exported media lands in media/clips/
    and media/screenshots/.

    Animated WebP replaced GIF here. GIF's 256-colour palette forced either
    heavy banding on the soft Lumen gradients this project exists to show, or
    files in the 10-30 MB range. WebP carries full colour at roughly a tenth
    of the size, and GitHub renders it inline from plain ![](path) markdown.

    Requires ffmpeg on PATH.

.PARAMETER Mode
    Record  - capture a clip to captures/<Name>.mp4
    Convert - convert captures/<Name>.mp4 to media/clips/<Name>.webp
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
    Output width in pixels for the clip/stills. Height follows the aspect ratio.
    Default 720, matching the clips committed in media/clips/.

.PARAMETER Fps
    Output frame rate for the clip. 15 is a good balance; 12 for long clips.

.PARAMETER Quality
    libwebp quality, 0 (worst) .. 100 (best). 75 holds the gradients without
    bloating the file; drop to 60 on a long clip before you touch -Fps.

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
    [int]    $Width      = 720,
    [int]    $Fps        = 15,
    [double[]] $Timestamps = @(),

    # WebP tuning. Lower Quality shrinks the file; 0 (worst) .. 100 (best).
    [ValidateRange(0, 100)]
    [int]    $Quality    = 75,
    [int]    $JpegQuality = 3   # ffmpeg -q:v, 2 (best) .. 31 (worst)
)

$ErrorActionPreference = 'Stop'

# --- Paths -----------------------------------------------------------------
$repoRoot    = Split-Path -Parent $PSScriptRoot
$captureDir  = Join-Path $repoRoot 'captures'
$clipDir     = Join-Path $repoRoot 'media\clips'
$shotDir     = Join-Path $repoRoot 'media\screenshots'

foreach ($d in @($captureDir, $clipDir, $shotDir)) {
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

# --- Convert to animated WebP ----------------------------------------------
function Convert-ToWebp {
    if (-not (Test-Path $clip)) { throw "No clip at $clip. Record it first." }

    $webp = Join-Path $clipDir "$Name.webp"

    # Single pass. Unlike GIF there is no palette to build - WebP keeps full
    # colour, so the soft Lumen gradients survive without dithering. -loop 0
    # loops forever, matching the GIF behaviour readers expect.
    Invoke-Ffmpeg @(
        '-y', '-i', $clip
        '-vf', "fps=$Fps,scale=${Width}:-2:flags=lanczos"
        '-c:v', 'libwebp_anim'
        '-lossless', '0'
        '-q:v', "$Quality"
        '-compression_level', '6'
        '-loop', '0'
        '-an'
        $webp
    )

    $mb = [math]::Round((Get-Item $webp).Length / 1MB, 2)
    Write-Host "Wrote $webp ($mb MB)" -ForegroundColor Green
    if ($mb -gt 3) {
        Write-Warning "Over the 3 MB guideline. Trim the clip, or retry with -Quality 60 -Fps 12 -Width 720."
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
    'Convert' { Convert-ToWebp }
    'Both'    { Start-Recording; Convert-ToWebp }
    'Stills'  { Export-Stills }
}
