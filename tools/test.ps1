param([string]$Script = 'WinFPS.ps1')

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$main = Join-Path $root $Script
$env:NO_COLOR = '1'
$pass = 0
$fail = 0

function Result {
    param([string]$Name, [bool]$Ok, [string]$Detail = '')
    if ($Ok) {
        $script:pass++
        Write-Host "  ok   $Name"
    } else {
        $script:fail++
        Write-Host "  FAIL $Name  $Detail"
    }
}

function Run-Main {
    param([string[]]$ArgList)
    $tmp = Join-Path $env:TEMP ("winfps-out-" + [guid]::NewGuid().ToString('N') + ".txt")
    $quoted = @()
    foreach ($a in $ArgList) {
        if ($a -match '\s') { $quoted += ('"' + $a + '"') } else { $quoted += $a }
    }
    $line = 'powershell -NoProfile -ExecutionPolicy Bypass -File "{0}" {1} > "{2}" 2>&1' -f $main, ($quoted -join ' '), $tmp
    & cmd /c $line | Out-Null
    $code = $LASTEXITCODE
    $text = ''
    if (Test-Path $tmp) { $text = Get-Content $tmp -Raw -Encoding UTF8; Remove-Item $tmp -Force -ErrorAction SilentlyContinue }
    return [pscustomobject]@{ Text = $text; Code = $code }
}

Write-Host '检查语法'
$err = $null
[void][System.Management.Automation.Language.Parser]::ParseFile($main, [ref]$null, [ref]$err)
Result '主脚本可解析' ($err.Count -eq 0) $(if ($err.Count) { $err[0].Message })

Write-Host '检查编码'
$b = [System.IO.File]::ReadAllBytes($main)
Result 'UTF-8 带 BOM' ($b.Length -gt 3 -and $b[0] -eq 239 -and $b[1] -eq 187 -and $b[2] -eq 191)

Write-Host '检查体检模式'
$r = Run-Main @('-Mode', 'check')
Result '退出码 0' ($r.Code -eq 0) "实际 $($r.Code)"
Result '输出含评分' ($r.Text -match '游戏就绪分')
Result '输出含系统版本' ($r.Text -match 'Build \d+')

Write-Host '检查演练模式'
$r = Run-Main @('-Mode', 'all', '-DryRun', '-Yes')
Result '退出码 0' ($r.Code -eq 0) "实际 $($r.Code)"
Result '标注为演练' ($r.Text -match '演练模式')
Result '没有失败项' ($r.Text -notmatch '失败 [1-9]') $r.Text

Write-Host '检查清理模式'
$r = Run-Main @('-Mode', 'disk', '-DryRun')
Result '退出码 0' ($r.Code -eq 0) "实际 $($r.Code)"
Result '列出可释放空间' ($r.Text -match '合计')
$r = Run-Main @('-Mode', 'ram', '-DryRun')
Result '内存演练退出码 0' ($r.Code -eq 0) "实际 $($r.Code)"
Result '内存演练不改进程' ($r.Text -match '没有动任何进程')

Write-Host '检查参数校验'
$r = Run-Main @('-Mode', 'nonsense')
Result '非法模式报错' ($r.Code -ne 0)

Write-Host '检查还原引擎'
$key = 'HKCU:\Software\WinFPSTest'
if (Test-Path $key) { Remove-Item $key -Recurse -Force }
New-Item -Path $key -Force | Out-Null
New-ItemProperty -Path $key -Name 'Foo' -Value 42 -PropertyType DWord | Out-Null
New-ItemProperty -Path $key -Name 'Bar' -Value 'current' -PropertyType String | Out-Null
$bk = Join-Path $env:TEMP ("winfps-test-" + [guid]::NewGuid().ToString('N') + ".json")
$payload = [ordered]@{
    version = 'test'
    created = (Get-Date).ToString('s')
    author  = 'test'
    machine = 'test'
    records = @(
        [ordered]@{ Type='Reg'; Path=$key; Name='Foo'; Old=7; Existed=$true; OldKind='DWord'; Undo=$null },
        [ordered]@{ Type='Reg'; Path=$key; Name='Bar'; Old=$null; Existed=$false; OldKind=''; Undo=$null }
    )
}
$payload | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $bk -Encoding UTF8
$r = Run-Main @('-Mode', 'revert', '-Backup', $bk)
$item = Get-ItemProperty $key
Result '还原退出码 0' ($r.Code -eq 0) "实际 $($r.Code)"
Result '注册表值恢复' ($item.Foo -eq 7) "实际 $($item.Foo)"
Result '新建的值被删除' ($null -eq $item.Bar)
Remove-Item $key -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item $bk -Force -ErrorAction SilentlyContinue

Write-Host '检查日志'
$logDir = Join-Path $env:LOCALAPPDATA 'WinFPS\logs'
$before = @(Get-ChildItem -LiteralPath $logDir -Filter '*.log' -ErrorAction SilentlyContinue).Count
$null = Run-Main @('-Mode', 'check')
$after = @(Get-ChildItem -LiteralPath $logDir -Filter '*.log' -ErrorAction SilentlyContinue)
Result '生成了日志文件' ($after.Count -gt $before) "$before -> $($after.Count)"
if ($after.Count -gt 0) {
    $newest = $after | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    $body = [System.IO.File]::ReadAllText($newest.FullName, [System.Text.Encoding]::UTF8)
    Result '日志带环境头' ($body -match '模式' -and $body -match '系统')
}
$r = Run-Main @('-Mode', 'logs')
Result '日志查看可用' ($r.Text -match '最近的运行记录')

Write-Host '检查窗口保持'
$env:WINFPS_LAUNCHER = '1'
$r = Run-Main @('-Mode', 'check')
$env:WINFPS_LAUNCHER = $null
Result '启动器模式打印结束横幅' ($r.Text -match '运行结束')
Result '横幅里带日志路径' ($r.Text -match '日志')

Write-Host ''
Write-Host "通过 $pass 项，失败 $fail 项"
if ($fail -gt 0) { exit 1 }
exit 0
