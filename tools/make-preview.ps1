# 把终端输出渲染成 PNG，用于 README 展示。作者: Masterpotato
param(
    [Parameter(Mandatory = $true)][string]$TextFile,
    [Parameter(Mandatory = $true)][string]$Out,
    [string]$Title = 'Windows PowerShell',
    [int]$FontSize = 15,
    [int]$Width = 1080
)

Add-Type -AssemblyName System.Drawing

$lines = [System.IO.File]::ReadAllLines((Resolve-Path $TextFile), [System.Text.Encoding]::UTF8)
while ($lines.Count -gt 0 -and [string]::IsNullOrWhiteSpace($lines[$lines.Count - 1])) {
    $lines = $lines[0..($lines.Count - 2)]
}
while ($lines.Count -gt 0 -and [string]::IsNullOrWhiteSpace($lines[0])) {
    $lines = $lines[1..($lines.Count - 1)]
}
# 连续空行压成一行，避免图片过高
$clean = New-Object System.Collections.ArrayList
$prevBlank = $false
foreach ($l in $lines) {
    $isBlank = [string]::IsNullOrWhiteSpace($l)
    if ($isBlank -and $prevBlank) { continue }
    [void]$clean.Add($l)
    $prevBlank = $isBlank
}
$lines = @($clean)

$lineH  = [int]($FontSize * 1.55)
$padX   = 26
$padY   = 20
$barH   = 38
$height = $barH + $padY * 2 + $lineH * $lines.Count

$bmp = New-Object System.Drawing.Bitmap($Width, $height)
$g   = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit

$bg   = [System.Drawing.ColorTranslator]::FromHtml('#0d1117')
$bar  = [System.Drawing.ColorTranslator]::FromHtml('#161b22')
$g.Clear($bg)
$g.FillRectangle((New-Object System.Drawing.SolidBrush($bar)), 0, 0, $Width, $barH)
$g.DrawLine((New-Object System.Drawing.Pen([System.Drawing.ColorTranslator]::FromHtml('#30363d')), 1), 0, $barH, $Width, $barH)

foreach ($i in 0..2) {
    $c = @('#ff5f57', '#febc2e', '#28c840')[$i]
    $b = New-Object System.Drawing.SolidBrush([System.Drawing.ColorTranslator]::FromHtml($c))
    $g.FillEllipse($b, 20 + $i * 20, 14, 11, 11)
}

$fontName = 'Microsoft YaHei UI'
try { $test = New-Object System.Drawing.Font($fontName, $FontSize, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel); $test.Dispose() }
catch { $fontName = 'Consolas' }

$fontTitle = New-Object System.Drawing.Font($fontName, 13, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
$fontBody  = New-Object System.Drawing.Font($fontName, $FontSize, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
$fontBold  = New-Object System.Drawing.Font($fontName, $FontSize, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)

$cTitle = New-Object System.Drawing.SolidBrush([System.Drawing.ColorTranslator]::FromHtml('#8b949e'))
$g.DrawString($Title, $fontTitle, $cTitle, 92, 11)

function Get-LineColor([string]$s) {
    $t = $s.TrimStart()
    if ($t.StartsWith('✔')) { return '#3fb950' }
    if ($t.StartsWith('✖')) { return '#f85149' }
    if ($t.StartsWith('!')) { return '#d29922' }
    if ($t.StartsWith('·') -or $t.StartsWith('=')) { return '#8b949e' }
    if ($t.StartsWith('─') -or $t.StartsWith('╔') -or $t.StartsWith('╚')) { return '#30363d' }
    if ($t -match '^(REG|powercfg|bcdedit|Add-MpPreference|Set-Service|Win32)') { return '#6e7681' }
    if ($s -match 'WinFPS|游戏就绪分|执行结果|还原结果') { return '#58a6ff' }
    if ($t.StartsWith('→')) { return '#8b949e' }
    return '#c9d1d9'
}

$y = $barH + $padY
foreach ($ln in $lines) {
    if ($ln.Length -gt 0) {
        $br = New-Object System.Drawing.SolidBrush([System.Drawing.ColorTranslator]::FromHtml((Get-LineColor $ln)))
        $draw = if ($ln -match '游戏就绪分|执行结果|还原结果') { $fontBold } else { $fontBody }
        $g.DrawString($ln, $draw, $br, $padX, $y)
        $br.Dispose()
    }
    $y += $lineH
}

$dir = Split-Path -Parent $Out
if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$g.Dispose(); $bmp.Dispose()
"已生成 $Out  ($Width x $height)"
