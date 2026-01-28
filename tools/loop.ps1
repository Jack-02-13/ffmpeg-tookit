# loop.ps1 - Create seamless loop with crossfade (video and optional audio)

function Pause-Exit([int]$code = 1) {
    Read-Host "按 Enter 結束"
    exit $code
}

function Fail([string]$message) {
    Write-Host "錯誤: $message" -ForegroundColor Red
    Pause-Exit 1
}

function Normalize-InputPath([string]$p) {
    if ($null -eq $p) { return "" }
    $p = $p.Trim()
    if ($p.StartsWith("'") -and $p.EndsWith("'")) {
        $p = $p.Substring(1, $p.Length - 2)
    }
    return $p
}

function Read-Input([string]$prompt, [string]$defaultValue = "") {
    if ([string]::IsNullOrWhiteSpace($defaultValue)) {
        $v = Read-Host $prompt
    } else {
        $v = Read-Host "$prompt (預設: $defaultValue)"
    }
    if ([string]::IsNullOrWhiteSpace($v)) {
        return $defaultValue
    }
    return $v
}

function Read-Path([string]$prompt) {
    $p = Read-Host $prompt
    $p = $p.Trim('"')
    return (Normalize-InputPath $p)
}

function Get-FFmpegPath {
    $cmd = Get-Command ffmpeg -ErrorAction SilentlyContinue
    if ($cmd) {
        $path = $cmd.Source
        & $path -version *> $null
        if ($LASTEXITCODE -eq 0) { return $path }
    }

    $candidates = @(
        (Join-Path $PSScriptRoot "..\ffmpeg\bin\ffmpeg.exe"),
        (Join-Path $PSScriptRoot "..\ffmpeg\ffmpeg.exe"),
        (Join-Path $PSScriptRoot "..\ffmpeg\tools\ffmpeg.exe")
    )
    foreach ($c in $candidates) {
        $resolved = Resolve-Path -LiteralPath $c -ErrorAction SilentlyContinue
        if ($resolved) {
            $path = $resolved.Path
            & $path -version *> $null
            if ($LASTEXITCODE -eq 0) { return $path }
        }
    }
    return $null
}

function Get-FFprobePath([string]$ffmpegPath) {
    $cmd = Get-Command ffprobe -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }

    if ($ffmpegPath -and (Test-Path -LiteralPath $ffmpegPath)) {
        $probePath = [System.IO.Path]::Combine([System.IO.Path]::GetDirectoryName($ffmpegPath), "ffprobe.exe")
        if (Test-Path -LiteralPath $probePath) { return $probePath }
    }
    return $null
}

function Get-DurationSeconds([string]$ffprobe, [string]$ffmpeg, [string]$inputPath) {
    if ($ffprobe) {
        $out = & $ffprobe -v error -show_entries format=duration -of default=noprint_wrappers=1:nokey=1 -- $inputPath 2>$null
        $text = ($out | Out-String).Trim()
        if (-not [string]::IsNullOrWhiteSpace($text)) {
            try {
                return [double]::Parse($text, [System.Globalization.CultureInfo]::InvariantCulture)
            } catch {
                return $null
            }
        }
    }

    $probe = & $ffmpeg -i $inputPath 2>&1
    if ($probe -match "Duration:\s*(\d+):(\d+):(\d+(\.\d+)?)") {
        $h = [int]$matches[1]
        $m = [int]$matches[2]
        $s = [double]::Parse($matches[3], [System.Globalization.CultureInfo]::InvariantCulture)
        return ($h * 3600.0) + ($m * 60.0) + $s
    }
    return $null
}

function Test-HasAudio([string]$ffprobe, [string]$ffmpeg, [string]$inputPath) {
    if ($ffprobe) {
        $out = & $ffprobe -v error -select_streams a -show_entries stream=codec_type -of csv=p=0 -- $inputPath 2>$null
        $text = ($out | Out-String).Trim()
        return -not [string]::IsNullOrWhiteSpace($text)
    }

    $probe = & $ffmpeg -i $inputPath 2>&1
    return ($probe -match "Audio:")
}

function Resolve-OutputPath([string]$baseDir, [string]$inputValue, [string]$defaultName) {
    $v = Normalize-InputPath $inputValue
    if ([string]::IsNullOrWhiteSpace($v)) { $v = $defaultName }
    if (-not [System.IO.Path]::IsPathRooted($v) -and $v -notmatch "[/\\]") {
        $v = Join-Path $baseDir $v
    }
    if ([System.IO.Path]::GetExtension($v) -eq "") { $v += ".mp4" }
    return $v
}

$ffmpeg = Get-FFmpegPath
if (-not $ffmpeg) {
    Write-Host "找不到 FFmpeg。請安裝 FFmpeg 或把 ffmpeg.exe 放到 ffmpeg\bin。" -ForegroundColor Yellow
    Pause-Exit 1
}
$ffprobe = Get-FFprobePath $ffmpeg

$inputRaw = Read-Path "請輸入影片檔案路徑（可拖曳）"
if ([string]::IsNullOrWhiteSpace($inputRaw)) { Fail "未輸入影片路徑" }
if (-not (Test-Path -LiteralPath $inputRaw -PathType Leaf)) { Fail "找不到影片檔案" }
$inputPath = (Resolve-Path -LiteralPath $inputRaw).Path

$duration = Get-DurationSeconds $ffprobe $ffmpeg $inputPath
if ($null -eq $duration -or $duration -le 0) { Fail "無法取得影片長度" }

$overlapStr = (Read-Input "Enter overlap seconds N" "0.3").Trim().Replace(",", ".")
$overlapStr = $overlapStr.Trim()
if ($overlapStr -match "[-]?[0-9]+(\.[0-9]+)?") { $overlapStr = $Matches[0] } else { Fail "????????" }
try { $overlap = [double]::Parse($overlapStr, [System.Globalization.CultureInfo]::InvariantCulture) } catch { Fail "????????" }
if ($overlap -le 0) { Fail "交疊秒數必須 > 0" }
if ($overlap -ge $duration) { Fail "交疊秒數必須小於影片長度" }

$audioChoice = (Read-Input "是否處理音訊交疊？(Y/N)" "Y").ToUpperInvariant()
$processAudio = ($audioChoice -eq "Y")

$hasAudio = Test-HasAudio $ffprobe $ffmpeg $inputPath
if (-not $hasAudio -and $processAudio) {
    Write-Host "來源沒有音訊，將略過音訊處理。" -ForegroundColor Yellow
    $processAudio = $false
}

$dir = [System.IO.Path]::GetDirectoryName($inputPath)
$base = [System.IO.Path]::GetFileNameWithoutExtension($inputPath)
$defaultOut = "${base}_loop.mp4"
$outInput = Read-Input "請輸入輸出檔名/路徑" $defaultOut
$outInput = $outInput.Trim('"')
$outPath = Resolve-OutputPath $dir $outInput $defaultOut

$durStr = [string]::Format([System.Globalization.CultureInfo]::InvariantCulture, "{0:0.###}", $duration)
$overlapFmt = [string]::Format([System.Globalization.CultureInfo]::InvariantCulture, "{0:0.###}", $overlap)
$overlapFmt = $overlapFmt -replace "=", ""
$offset = $duration - $overlap
$offsetFmt = [string]::Format([System.Globalization.CultureInfo]::InvariantCulture, "{0:0.###}", $offset)
$offsetFmt = $offsetFmt -replace "=", ""

$vFilter = "[0:v]trim=0:$durStr,setpts=PTS-STARTPTS[v0];" +
           "[0:v]trim=0:$overlapFmt,setpts=PTS-STARTPTS[v1];" +
           "[v0][v1]xfade=transition=fade:duration=${overlapFmt}:offset=${offsetFmt}[outv]"

if ($processAudio) {
    $aFilter = "[0:a]atrim=0:$durStr,asetpts=PTS-STARTPTS[a0];" +
               "[0:a]atrim=0:$overlapFmt,asetpts=PTS-STARTPTS[a1];" +
               "[a0][a1]acrossfade=d=${overlapFmt}:c1=tri:c2=tri[outa]"
    $filter = "$vFilter;$aFilter"
    $args = @(
        "-y",
        "-i", $inputPath,
        "-filter_complex", $filter,
        "-map", "[outv]",
        "-map", "[outa]",
        "-c:v", "libx264",
        "-pix_fmt", "yuv420p",
        "-c:a", "aac",
        "-movflags", "+faststart",
        $outPath
    )
} else {
    $filter = $vFilter
    $args = @(
        "-y",
        "-i", $inputPath,
        "-filter_complex", $filter,
        "-map", "[outv]",
        "-map", "0:a?",
        "-c:v", "libx264",
        "-pix_fmt", "yuv420p",
        "-c:a", "aac",
        "-movflags", "+faststart",
        $outPath
    )
}

& $ffmpeg @args
$exit = $LASTEXITCODE
if ($exit -ne 0) { Fail "ffmpeg 失敗 (exit code $exit)" }

Write-Host "完成: $outPath"


