param(
    [string]$Out = 'assets\bg.png',
    [int]$Width = 1600,
    [int]$Height = 1000
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$outPath = Join-Path $root $Out

$bmp = New-Object System.Drawing.Bitmap($Width, $Height)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic

$skyTop = [System.Drawing.Color]::FromArgb(255, 12, 16, 34)
$skyMid = [System.Drawing.Color]::FromArgb(255, 30, 20, 48)
$skyLow = [System.Drawing.Color]::FromArgb(255, 58, 22, 40)
$rect = New-Object System.Drawing.Rectangle(0, 0, $Width, $Height)
$brush = New-Object System.Drawing.Drawing2D.LinearGradientBrush($rect, $skyTop, $skyLow, 90)
$blend = New-Object System.Drawing.Drawing2D.ColorBlend
$blend.Colors = @($skyTop, $skyMid, $skyLow)
$blend.Positions = @(0.0, 0.55, 1.0)
$brush.InterpolationColors = $blend
$g.FillRectangle($brush, $rect)
$brush.Dispose()

$rnd = New-Object System.Random(20261205)
$star = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(160, 220, 230, 255))
for ($i = 0; $i -lt 260; $i++) {
    $x = $rnd.Next(0, $Width)
    $y = $rnd.Next(0, [int]($Height * 0.62))
    $r = if ($rnd.Next(0, 10) -gt 8) { 1.8 } else { 0.9 }
    $g.FillEllipse($star, $x, $y, $r, $r)
}
$star.Dispose()

$moonX = [int]($Width * 0.72); $moonY = [int]($Height * 0.24); $moonR = 128
foreach ($step in 60..1) {
    $alpha = [int](8 + (60 - $step) * 1.3)
    $rr = $moonR + $step * 5
    $b = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb([Math]::Min(60, [int]($alpha / 3)), 255, 236, 210))
    $g.FillEllipse($b, $moonX - $rr, $moonY - $rr, $rr * 2, $rr * 2)
    $b.Dispose()
}
$moon = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 250, 242, 222))
$g.FillEllipse($moon, $moonX - $moonR, $moonY - $moonR, $moonR * 2, $moonR * 2)
$moon.Dispose()
$crater = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(28, 190, 180, 170))
$g.FillEllipse($crater, $moonX - 40, $moonY - 30, 46, 46)
$g.FillEllipse($crater, $moonX + 20, $moonY + 26, 30, 30)
$g.FillEllipse($crater, $moonX + 10, $moonY - 62, 22, 22)
$crater.Dispose()

$hill = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 10, 12, 22))
$pts = New-Object 'System.Drawing.Point[]' 5
$pts[0] = New-Object System.Drawing.Point(0, [int]($Height * 0.72))
$pts[1] = New-Object System.Drawing.Point([int]($Width * 0.28), [int]($Height * 0.62))
$pts[2] = New-Object System.Drawing.Point([int]($Width * 0.55), [int]($Height * 0.74))
$pts[3] = New-Object System.Drawing.Point([int]($Width * 0.82), [int]($Height * 0.66))
$pts[4] = New-Object System.Drawing.Point($Width, [int]($Height * 0.75))
$poly = New-Object System.Collections.Generic.List[System.Drawing.Point]
$poly.AddRange($pts)
$poly.Add((New-Object System.Drawing.Point($Width, $Height)))
$poly.Add((New-Object System.Drawing.Point(0, $Height)))
$g.FillPolygon($hill, $poly.ToArray())
$hill.Dispose()

$torii = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(235, 120, 22, 34))
$baseY = [int]($Height * 0.78)
$gateX = [int]($Width * 0.22)
$gateW = 300
$topY = $baseY - 300
$g.FillRectangle($torii, $gateX + 26, $topY + 40, 22, 260)
$g.FillRectangle($torii, $gateX + $gateW - 48, $topY + 40, 22, 260)
$g.FillRectangle($torii, $gateX + 4, $topY + 34, $gateW, 18)
$g.FillRectangle($torii, $gateX + 16, $topY + 84, $gateW - 32, 13)
$g.FillRectangle($torii, $gateX + $gateW / 2 - 9, $topY + 52, 18, 40)
$torii.Dispose()
$cap = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(235, 150, 34, 46))
$g.FillRectangle($cap, $gateX - 12, $topY + 24, $gateW + 24, 12)
$cap.Dispose()

$petals = @(
    [System.Drawing.Color]::FromArgb(200, 255, 190, 205),
    [System.Drawing.Color]::FromArgb(180, 250, 160, 185),
    [System.Drawing.Color]::FromArgb(150, 235, 210, 220)
)
for ($i = 0; $i -lt 90; $i++) {
    $c = $petals[$rnd.Next(0, $petals.Count)]
    $b = New-Object System.Drawing.SolidBrush($c)
    $x = $rnd.Next(0, $Width)
    $y = $rnd.Next([int]($Height * 0.15), $Height)
    $w = $rnd.Next(6, 16)
    $h = [int]($w * 0.55)
    $g.TranslateTransform($x, $y)
    $g.RotateTransform($rnd.Next(0, 360))
    $g.FillEllipse($b, -$w / 2, -$h / 2, $w, $h)
    $g.ResetTransform()
    $b.Dispose()
}

$wash = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(150, 8, 10, 18))
$g.FillRectangle($wash, $rect)
$wash.Dispose()
$g.Dispose()

$dir = Split-Path -Parent $outPath
if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
$bmp.Save($outPath, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
"生成 $Out  $([math]::Round((Get-Item $outPath).Length/1KB,1)) KB  ${Width}x${Height}"
