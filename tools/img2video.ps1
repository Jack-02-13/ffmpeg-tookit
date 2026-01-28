# img2video.ps1 - Convert image sequence to MP4 (H.264, yuv420p)
# Auto-detects sequence mode; supports fps or total duration.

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

$folderInput = Read-Path "請輸入圖片資料夾路徑（可拖曳）"
if ([string]::IsNullOrWhiteSpace($folderInput)) { Fail "未輸入資料夾路徑" }
if (-not (Test-Path -LiteralPath $folderInput -PathType Container)) { Fail "資料夾不存在" }
$folder = (Resolve-Path -LiteralPath $folderInput).Path

$files = @(Get-ChildItem -LiteralPath $folder -File | Where-Object {
    $ext = $_.Extension.ToLowerInvariant()
    $ext -eq ".png" -or $ext -eq ".jpg" -or $ext -eq ".jpeg"
})
if ($files.Count -eq 0) { Fail "資料夾內沒有 png/jpg 圖片" }

$rateMode = Read-Input "選擇輸出速率：1) 直接輸入 fps  2) 輸入總秒數" "1"
$fps = 0.0
if ($rateMode -eq "2") {
    $secondsStr = (Read-Input "請輸入總秒數 (例如 5)" "").Trim().Replace(",", ".")
    if ([string]::IsNullOrWhiteSpace($secondsStr)) { Fail "總秒數不可空白" }
    try { $seconds = [double]::Parse($secondsStr, [System.Globalization.CultureInfo]::InvariantCulture) } catch { Fail "總秒數格式錯誤" }
    if ($seconds -le 0) { Fail "總秒數必須 > 0" }
    $fps = $files.Count / $seconds
    $fpsStr = [string]::Format([System.Globalization.CultureInfo]::InvariantCulture, "{0:0.###}", $fps)
    Write-Host "自動計算 fps = $fpsStr"
} else {
    $fpsStrInput = (Read-Input "請輸入 fps (例如 30)" "30").Trim().Replace(",", ".")
    try { $fps = [double]::Parse($fpsStrInput, [System.Globalization.CultureInfo]::InvariantCulture) } catch { Fail "fps 格式錯誤" }
    if ($fps -le 0) { Fail "fps 必須 > 0" }
    $fpsStr = [string]::Format([System.Globalization.CultureInfo]::InvariantCulture, "{0:0.###}", $fps)
}

$folderName = Split-Path -Path $folder -Leaf
$defaultOut = "${folderName}_out.mp4"
$outInput = Read-Input "請輸入輸出檔名/路徑" $defaultOut
$outInput = $outInput.Trim('"')
$outPath = Resolve-OutputPath $folder $outInput $defaultOut

$items = @()
foreach ($f in $files) {
    $m = [regex]::Match($f.Name, '^(.*?)(\d+)(.*)$')
    if ($m.Success) {
        $suffix = $m.Groups[3].Value
        if ($suffix -match '\.(png|jpg|jpeg)$') {
            $items += [pscustomobject]@{
                File   = $f
                Prefix = $m.Groups[1].Value
                Number = [int]$m.Groups[2].Value
                Digits = $m.Groups[2].Value.Length
                Suffix = $suffix
            }
        }
    }
}

$usePattern = $false
$pattern = $null
$minNum = $null

if ($items.Count -gt 0) {
    $groups = $items | Group-Object -Property { "$($_.Prefix)|$($_.Suffix)" }
    $best = $groups | Sort-Object -Property Count -Descending | Select-Object -First 1
    $seq = @($best.Group)
    $prefix = $seq[0].Prefix
    $suffix = $seq[0].Suffix

    $nums = @($seq | Sort-Object Number | Select-Object -ExpandProperty Number)
    $uniqueNums = @($nums | Sort-Object -Unique)
    $hasGap = $false
    if ($uniqueNums.Count -ne $nums.Count) { $hasGap = $true }
    for ($i = 1; $i -lt $uniqueNums.Count; $i++) {
        if ($uniqueNums[$i] -ne ($uniqueNums[$i - 1] + 1)) { $hasGap = $true; break }
    }

    if (-not $hasGap) {
        $widths = @($seq | Select-Object -ExpandProperty Digits | Sort-Object -Unique)
        $width = if ($widths.Count -eq 1) { [int]$widths[0] } else { 0 }
        $pattern = if ($width -gt 0) { "$prefix%0${width}d$suffix" } else { "$prefix%d$suffix" }
        $minNum = ($uniqueNums | Measure-Object -Minimum).Minimum
        $usePattern = $true
        Write-Host "偵測到連號圖片，將使用自動序列模式。"
    } else {
        Write-Host "偵測到數字不連續，改用自動清單模式。" -ForegroundColor Yellow
    }
} else {
    Write-Host "未偵測到數字檔名，改用自動清單模式。" -ForegroundColor Yellow
}

if ($usePattern) {
    $inputPattern = Join-Path $folder $pattern
    $args = @(
        "-y",
        "-framerate", $fpsStr,
        "-start_number", $minNum,
        "-i", $inputPattern,
        "-c:v", "libx264",
        "-pix_fmt", "yuv420p",
        "-movflags", "+faststart",
        $outPath
    )
    & $ffmpeg @args
    $exit = $LASTEXITCODE
    if ($exit -ne 0) { Fail "ffmpeg 失敗 (exit code $exit)" }
} else {
    $listPath = Join-Path $env:TEMP ("ffconcat_{0}.txt" -f [guid]::NewGuid().ToString("N"))
    $sorted = $files | Sort-Object Name
    $duration = 1.0 / $fps
    $durStr = [string]::Format([System.Globalization.CultureInfo]::InvariantCulture, "{0:0.###}", $duration)

    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    $writer = New-Object System.IO.StreamWriter($listPath, $false, $utf8NoBom)

    for ($i = 0; $i -lt $sorted.Count; $i++) {
        $full = $sorted[$i].FullName
        $escaped = $full -replace "'", "'\\''"
        $writer.WriteLine("file '$escaped'")
        $writer.WriteLine("duration $durStr")
    }
    $last = $sorted[$sorted.Count - 1].FullName
    $lastEscaped = $last -replace "'", "'\\''"
    $writer.WriteLine("file '$lastEscaped'")
    $writer.Close()

    $args = @(
        "-hide_banner",
        "-y",
        "-f", "concat",
        "-safe", "0",
        "-i", $listPath,
        "-fps_mode", "vfr",
        "-c:v", "libx264",
        "-pix_fmt", "yuv420p",
        "-movflags", "+faststart",
        $outPath
    )
    & $ffmpeg @args
    $exit = $LASTEXITCODE

    if (Test-Path -LiteralPath $listPath) {
        Remove-Item -LiteralPath $listPath -Force -ErrorAction SilentlyContinue
    }
    if ($exit -ne 0) { Fail "ffmpeg 失敗 (exit code $exit)" }
}

Write-Host "完成: $outPath"
