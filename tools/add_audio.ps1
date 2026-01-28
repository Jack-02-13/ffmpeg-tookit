# add_audio.ps1 - Merge MP4 video with MP3 audio (audio trimmed to video length)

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

$videoRaw = Read-Path "請輸入影片檔案路徑（可拖曳）"
if ([string]::IsNullOrWhiteSpace($videoRaw)) { Fail "未輸入影片路徑" }
if (-not (Test-Path -LiteralPath $videoRaw -PathType Leaf)) { Fail "找不到影片檔案" }
$videoPath = (Resolve-Path -LiteralPath $videoRaw).Path

$audioRaw = Read-Path "請輸入音訊檔案路徑（mp3，可拖曳）"
if ([string]::IsNullOrWhiteSpace($audioRaw)) { Fail "未輸入音訊路徑" }
if (-not (Test-Path -LiteralPath $audioRaw -PathType Leaf)) { Fail "找不到音訊檔案" }
$audioPath = (Resolve-Path -LiteralPath $audioRaw).Path

$dir = [System.IO.Path]::GetDirectoryName($videoPath)
$base = [System.IO.Path]::GetFileNameWithoutExtension($videoPath)
$defaultOut = "${base}_audio.mp4"
$outInput = Read-Input "請輸入輸出檔名/路徑" $defaultOut
$outInput = $outInput.Trim('"')
$outPath = Resolve-OutputPath $dir $outInput $defaultOut

$args = @(
    "-y",
    "-i", $videoPath,
    "-i", $audioPath,
    "-c:v", "copy",
    "-c:a", "aac",
    "-shortest",
    "-movflags", "+faststart",
    $outPath
)

& $ffmpeg @args
$exit = $LASTEXITCODE
if ($exit -ne 0) { Fail "ffmpeg 失敗 (exit code $exit)" }

Write-Host "完成: $outPath"
