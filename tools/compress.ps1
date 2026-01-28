# compress.ps1 - Compress video with H.264 (CRF) and AAC audio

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

$inputRaw = Read-Path "請輸入影片檔案路徑（可拖曳）"
if ([string]::IsNullOrWhiteSpace($inputRaw)) { Fail "未輸入影片路徑" }
if (-not (Test-Path -LiteralPath $inputRaw -PathType Leaf)) { Fail "找不到影片檔案" }
$inputPath = (Resolve-Path -LiteralPath $inputRaw).Path

$crfInput = Read-Input "請輸入 CRF (越小越清晰，預設 23)" "23"
if (-not [int]::TryParse($crfInput, [ref]$null)) { Fail "CRF 必須是整數" }
$crf = [int]$crfInput
if ($crf -lt 0 -or $crf -gt 51) { Fail "CRF 範圍 0~51" }

$dir = [System.IO.Path]::GetDirectoryName($inputPath)
$base = [System.IO.Path]::GetFileNameWithoutExtension($inputPath)
$defaultOut = "${base}_compressed.mp4"
$outInput = Read-Input "請輸入輸出檔名/路徑" $defaultOut
$outInput = $outInput.Trim('"')
$outPath = Resolve-OutputPath $dir $outInput $defaultOut

$args = @(
    "-y",
    "-i", $inputPath,
    "-c:v", "libx264",
    "-crf", $crf,
    "-preset", "medium",
    "-c:a", "aac",
    "-movflags", "+faststart",
    $outPath
)

& $ffmpeg @args
$exit = $LASTEXITCODE
if ($exit -ne 0) { Fail "ffmpeg 失敗 (exit code $exit)" }

Write-Host "完成: $outPath"
