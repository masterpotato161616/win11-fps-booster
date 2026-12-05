[CmdletBinding()]
param(
    [ValidateSet('menu','net','aaa','all','check','revert','backups','ram','disk','advanced','logs','update','sysinfo')]
    [string]$Mode = 'menu',
    [switch]$DryRun,
    [switch]$Yes,
    [switch]$Advanced,
    [string]$Backup,
    [string]$GamePath,
    [switch]$NoColor,
    [switch]$ListBackups,
    [switch]$Recycle,
    [switch]$Refresh,
    [switch]$Enable,
    [switch]$Disable,
    [string[]]$Only
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0

$script:Version = '1.12.0'
$script:Author  = 'Masterpotato'
$script:DataDir = Join-Path $env:LOCALAPPDATA 'WinFPS'
$script:Undo    = New-Object System.Collections.ArrayList
$script:LogLines = New-Object System.Collections.ArrayList
$script:FromLauncher = ($env:WINFPS_LAUNCHER -eq '1')
$script:GpuCache = $null
$script:DryLog  = $null

$script:OSBuild = 0
try {
    $script:OSBuild = [int](Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -Name CurrentBuildNumber -ErrorAction Stop).CurrentBuildNumber
} catch {
    $osInfo = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
    if ($osInfo) { $script:OSBuild = [int]$osInfo.BuildNumber }
}
$script:OSName  = if ($script:OSBuild -ge 22000) { 'Windows 11' } elseif ($script:OSBuild -ge 10240) { 'Windows 10' } else { 'Windows' }
$script:IsWin11 = $script:OSBuild -ge 22000

$script:ESC = [char]27
$script:UseColor = (-not $NoColor) -and (-not $env:NO_COLOR) -and ($Host.Name -ne 'ServerRemoteHost')

function Paint {
    param([string]$Text, [string]$Code)
    if ($script:UseColor) { return "$($script:ESC)[${Code}m$($Text)$($script:ESC)[0m" }
    return $Text
}
function Line   { param([string]$c = '38;5;240') Write-Host (Paint ('  ' + ('─' * 62)) $c) }
function Head   { param([string]$t) Write-Host ''; Write-Host (Paint "  $t" '1;38;5;81') }

function Warn   { param([string]$t) Write-Host ("  " + (Paint '!' '38;5;214') + "  $t") }
function Note   { param([string]$t) Write-Host ("     " + (Paint $t '38;5;244')) }


function Refresh-Screen {
    try { [Console]::Out.Flush() } catch { }
    if ($script:FromLauncher) {
        try {
            Add-Type -AssemblyName Microsoft.VisualBasic -ErrorAction Stop
            [Microsoft.VisualBasic.Interaction]::AppActivate($PID) | Out-Null
        } catch { }
    }
    try {
        $t0 = $Host.UI.RawUI.WindowTitle
        $Host.UI.RawUI.WindowTitle = "$t0 "
        $Host.UI.RawUI.WindowTitle = $t0
    } catch { }
}
function Banner {
    Write-Host ''
    Write-Host (Paint '   ██████╗ ████████╗████████╗' '1;38;5;51')
    Write-Host (Paint '   ██╔══██╗╚══██╔══╝╚══██╔══╝' '1;38;5;45')
    Write-Host (Paint '   ██████╔╝   ██║      ██║   ' '1;38;5;39')
    Write-Host (Paint '   ██╔═══╝    ██║      ██║   ' '1;38;5;33')
    Write-Host (Paint '   ██║        ██║      ██║   ' '38;5;27')
    Write-Host (Paint '   ╚═╝        ╚═╝      ╚═╝   ' '38;5;25')
    Write-Host ''
    Line '38;5;39'
    Write-Host ("   " + (Paint 'WinFPS' '1;38;5;51') + (Paint "  ·  游戏帧率优化  v$script:Version" '38;5;250'))
    Write-Host ("   " + (Paint "$script:OSName · Build $script:OSBuild   ·   网游 / 3A 双模式   ·   全程可还原" '38;5;244'))
    Write-Host ("   " + (Paint "by $script:Author" '38;5;179'))
    Line '38;5;39'
    Write-Host ''
    Show-SystemInfo
    Write-Host ''
    Refresh-Screen
}

function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $p  = New-Object Security.Principal.WindowsPrincipal($id)
    return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Request-Elevation {
    param([string]$TargetMode)
    $exe = (Get-Process -Id $PID).Path
    $a = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", '-Mode', $TargetMode)
    if ($Yes) { $a += '-Yes' }
    if ($Advanced) { $a += '-Advanced' }
    if ($NoColor) { $a += '-NoColor' }
    if ($Recycle) { $a += '-Recycle' }
    if ($GamePath) { $a += @('-GamePath', "`"$GamePath`"") }
    Warn '这一步要管理员权限，正在用管理员身份重开。'
    try {
        Start-Process -FilePath $exe -ArgumentList $a -Verb RunAs -ErrorAction Stop
        exit
    } catch {
        Warn '提权被拒绝了，或者这台机器不允许 UAC 提权。'
        Note '自己右键「双击我-启动.bat」→ 以管理员身份运行。'
        return $false
    }
}

function Test-IsLaptop {
    try {
        $types = @(Get-CimInstance Win32_SystemEnclosure -ErrorAction Stop | ForEach-Object { $_.ChassisTypes })
        foreach ($t in $types) {
            if ($t -in @(8, 9, 10, 11, 12, 14, 18, 21, 30, 31, 32)) { return $true }
        }
        return $false
    } catch {
        return [bool](Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue)
    }
}

function Get-SystemInfo {
    param([switch]$Refresh)
    $cache = Join-Path $script:DataDir 'sysinfo.json'
    if (-not $Refresh -and (Test-Path -LiteralPath $cache -ErrorAction SilentlyContinue)) {
        try {
            $c = Get-Content -LiteralPath $cache -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($c.Cached -and ((Get-Date) - [datetime]$c.Cached).TotalDays -lt 7) { return $c }
        } catch { }
    }

    $info = [ordered]@{
        Cached = (Get-Date).ToString('s')
        Cpu = ''; Cores = 0; Threads = 0; CpuMax = 0; L2 = 0; L3 = 0; Socket = ''
        Gpu = ''; Vram = 0; Driver = ''
        Ram = 0; RamSpeed = 0; RamType = ''; Slots = 0; Sticks = 0; RamSizes = ''
        Board = ''; Model = ''; Bios = ''; BiosDate = ''
        Screen = ''; Disks = @()
    }

    try { $info.Cpu = (Get-ItemProperty 'HKLM:\HARDWARE\DESCRIPTION\System\CentralProcessor\0' -Name ProcessorNameString -ErrorAction Stop).ProcessorNameString.Trim() } catch { }
    try { $info.Threads = [int]$env:NUMBER_OF_PROCESSORS } catch { }
    try {
        $bios = Get-ItemProperty 'HKLM:\HARDWARE\DESCRIPTION\System\BIOS' -ErrorAction Stop
        $info.Board = "$($bios.BaseBoardManufacturer) $($bios.BaseBoardProduct)".Trim()
        $info.Model = "$($bios.SystemManufacturer) $($bios.SystemProductName)".Trim()
        $info.Bios = "$($bios.BIOSVersion)".Trim()
        $info.BiosDate = "$($bios.BIOSReleaseDate)".Trim()
    } catch { }

    try {
        $p1 = Get-CimInstance Win32_Processor -ErrorAction Stop | Select-Object -First 1
        $info.Cores = [int]$p1.NumberOfCores
        $info.CpuMax = [int]$p1.MaxClockSpeed
        $info.L2 = [int]$p1.L2CacheSize
        $info.L3 = [int]$p1.L3CacheSize
        $info.Socket = "$($p1.SocketDesignation)".Trim()
        if ($info.Cpu -eq '') { $info.Cpu = $p1.Name.Trim() }
    } catch { }

    $gpu = Get-MainGpu
    if ($gpu) {
        $info.Gpu = $gpu.Name
        if ($gpu.CurrentHorizontalResolution) { $info.Screen = "$($gpu.CurrentHorizontalResolution)x$($gpu.CurrentVerticalResolution) @ $($gpu.CurrentRefreshRate)Hz" }
    }

    $ram = @(Get-CimInstance Win32_PhysicalMemory -ErrorAction SilentlyContinue)
    if ($ram.Count -gt 0) {
        $info.Ram = [int][math]::Round((($ram | Measure-Object Capacity -Sum).Sum) / 1GB)
        $info.RamSpeed = [int]$ram[0].Speed
        $info.Sticks = $ram.Count
        $info.RamSizes = (($ram | ForEach-Object { [int][math]::Round($_.Capacity / 1GB) }) | Sort-Object) -join '+'
        $map = @{ 20 = 'DDR'; 21 = 'DDR2'; 24 = 'DDR3'; 26 = 'DDR4'; 27 = 'LPDDR'; 28 = 'LPDDR2'; 29 = 'LPDDR3'; 30 = 'LPDDR4'; 34 = 'DDR5'; 35 = 'LPDDR5' }
        $code = [int]$ram[0].SMBIOSMemoryType
        if ($map.ContainsKey($code)) { $info.RamType = $map[$code] }
    }
    try { $info.Slots = [int](Get-CimInstance Win32_PhysicalMemoryArray -ErrorAction Stop | Select-Object -First 1).MemoryDevices } catch { }

    try {

        $pd = @()
        try { $pd = @(Get-PhysicalDisk -ErrorAction Stop) } catch { }
        $ds = @()
        foreach ($d in @(Get-CimInstance Win32_DiskDrive -ErrorAction Stop | Where-Object { $_.Size -gt 0 })) {
            $m = "$($d.Model)".Trim()
            $bus = ''; $media = ''
            if ($pd.Count -gt 0) {
                $hit = $pd | Where-Object { "$($_.DeviceId)" -eq "$($d.Index)" } | Select-Object -First 1
                if ($hit) {
                    $bus = "$($hit.BusType)".Trim()
                    $media = "$($hit.MediaType)".Trim()
                }
            }
            if (-not $bus) { $bus = if ($m -match 'NVMe') { 'NVMe' } elseif ("$($d.InterfaceType)" -eq 'USB') { 'USB' } else { '' } }
            $ds += [pscustomobject]@{ Model = $m; GB = [int][math]::Round($d.Size / 1GB); Bus = $bus; Media = $media }
        }
        $info.Disks = $ds
    } catch { }

    try {
        $cls = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
        foreach ($k in @(Get-ChildItem $cls -ErrorAction SilentlyContinue)) {
            $d = Get-ItemProperty $k.PSPath -ErrorAction SilentlyContinue
            if ($d.DriverDesc -eq $info.Gpu) {
                if ($d.'HardwareInformation.qwMemorySize') { $info.Vram = [math]::Round($d.'HardwareInformation.qwMemorySize' / 1GB, 1) }
                if ($d.DriverVersion) { $info.Driver = $d.DriverVersion }
            }
        }
    } catch { }

    try {
        if (-not (Test-Path -LiteralPath $script:DataDir)) { New-Item -ItemType Directory -Path $script:DataDir -Force | Out-Null }
        ($info | ConvertTo-Json -Depth 5) | Set-Content -LiteralPath $cache -Encoding UTF8
    } catch { }
    return [pscustomobject]$info
}

function Show-SystemInfo {
    param([switch]$Refresh)
    $i = Get-SystemInfo -Refresh:$Refresh

    if ($i.Model) {
        $line = "机型    $($i.Model)"
        if ($i.Bios) {
            $line += "   BIOS $($i.Bios)"
            if ($i.BiosDate) { $line += " ($($i.BiosDate))" }
        }
        Note $line
    }
    if ($i.Board) { Note "主板    $($i.Board)" }

    if ($i.Cpu) {
        $bits = @()
        if ($i.Cores -gt 0) { $bits += "$($i.Cores) 核" }
        if ($i.Threads -gt 0) { $bits += "$($i.Threads) 线程" }
        if ($i.CpuMax -gt 0) { $bits += ('{0:N2} GHz' -f ($i.CpuMax / 1000)) }
        $cacheBits = @()
        if ($i.L2 -gt 0) { $cacheBits += "L2 $([math]::Round($i.L2/1024)) MB" }
        if ($i.L3 -gt 0) { $cacheBits += "L3 $([math]::Round($i.L3/1024)) MB" }
        if ($cacheBits.Count) { $bits += ($cacheBits -join ' / ') }
        if ($i.Socket) { $bits += $i.Socket }
        Note ("处理器  " + $i.Cpu + "   " + ($bits -join '   '))
    }

    if ($i.Gpu) {
        $g = "显卡    $($i.Gpu)"
        if ($i.Vram -gt 0) { $g += "   $($i.Vram) GB" }
        if ($i.Driver) { $g += "   驱动 $($i.Driver)" }
        Note $g
    }

    if ($i.Ram -gt 0) {
        $r = "内存    $($i.Ram) GB"
        if ($i.RamType) { $r += " $($i.RamType)" }
        if ($i.RamSpeed -gt 0) { $r += "-$($i.RamSpeed)" }
        if ($i.Sticks -eq 1 -and $i.RamSizes) { $r += "   单条 $($i.RamSizes) GB" }
        elseif ($i.RamSizes) { $r += "   $($i.RamSizes) GB" }
        if ($i.Slots -gt 0) { $r += "   $($i.Slots) 槽 / 已插 $($i.Sticks)" }
        Note $r
    }

    if ($i.Screen) { Note "屏幕    $($i.Screen)" }

    $disks = @($i.Disks)
    if ($disks.Count -gt 0) {
        $d = ($disks | ForEach-Object { ("$($_.Model) $($_.GB)GB $($_.Bus) $($_.Media)".Trim()) }) -join '  ·  '
        Note "硬盘    $d"
    }
}

function Get-StartupCount {
    $n = 0
    foreach ($k in @(
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
        'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run'
        'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'
    )) {
        try { $n += (Get-Item -Path $k -ErrorAction Stop).ValueCount } catch { }
    }
    foreach ($d in @(
        (Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\Startup')
        (Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs\Startup')
    )) {
        if (Test-Path -LiteralPath $d -ErrorAction SilentlyContinue) {
            $n += @(Get-ChildItem -LiteralPath $d -File -ErrorAction SilentlyContinue).Count
        }
    }
    return $n
}

function Get-MainGpu {
    if ($script:GpuCache) { return $script:GpuCache }
    $all = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue)
    if ($all.Count -eq 0) { return $null }
    $excl = 'Virtual|基本显示|Basic Display|Remote|Mirror|Parsec|Spacedesk|Indirect|Dameware'
    $real = @($all | Where-Object { $_.Name -notmatch $excl })
    if ($real.Count -eq 0) { $real = $all }
    $live = @($real | Where-Object { $_.CurrentRefreshRate -gt 0 } | Sort-Object MaxRefreshRate -Descending)
    if ($live.Count -gt 0) { $real = $live }
    $dis = @($real | Where-Object { $_.Name -match 'NVIDIA|GeForce|RTX|GTX|Radeon|Arc' })
    $script:GpuCache = if ($dis.Count -gt 0) { $dis[0] } else { $real[0] }
    return $script:GpuCache
}

function Get-ActiveSchemeGuid {
    $s = (powercfg /getactivescheme) -join ' '
    if ($s -match '([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})') {
        return $matches[1].ToLower()
    }
    return ''
}

function Add-Undo {
    param([string]$Type, [string]$Path, [string]$Name, $Old, $Existed, [string]$OldKind, [string]$Undo)
    [void]$script:Undo.Add([ordered]@{
        Type    = $Type
        Path    = $Path
        Name    = $Name
        Old     = $Old
        Existed = $Existed
        OldKind = $OldKind
        Undo    = $Undo
    })
}

function DryNote {
    param([string]$Text)
    if ($null -ne $script:DryLog) { [void]$script:DryLog.Add($Text) }
}

function Open-Log {
    param([string]$Mode)
    try {
        $dir = Join-Path $script:DataDir 'logs'
        if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
        $script:LogPath = Join-Path $dir "winfps-$stamp-$Mode.log"
        $head = @(
            "WinFPS $script:Version  by $script:Author"
            "时间    $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
            "模式    $Mode"
            "系统    $script:OSName Build $script:OSBuild"
            "主机    $env:COMPUTERNAME"
            "管理员  $(Test-Admin)"
            '----------------------------------------'
        )
        [System.IO.File]::WriteAllLines($script:LogPath, $head, (New-Object System.Text.UTF8Encoding $true))
    } catch { $script:LogPath = $null }
}

function Log {
    param([string]$Level, [string]$Message)
    if ($script:LogLines.Count -lt 300) {
        [void]$script:LogLines.Add([pscustomobject]@{ Level = $Level; Message = $Message })
    }
    if (-not $script:LogPath) { return }
    try {
        $line = "{0}  {1,-5} {2}" -f (Get-Date -Format 'HH:mm:ss'), $Level, $Message
        [System.IO.File]::AppendAllText($script:LogPath, $line + "`r`n", (New-Object System.Text.UTF8Encoding $true))
    } catch { }
}

function Show-EndBanner {
    if (-not $script:FromLauncher) { return }
    $ok = @($script:LogLines | Where-Object { $_.Level -eq 'OK' })
    $fail = @($script:LogLines | Where-Object { $_.Level -eq 'FAIL' })
    $dry = @($script:LogLines | Where-Object { $_.Level -eq 'DRY' })

    Write-Host ''
    Line '38;5;240'
    Write-Host ("   " + (Paint '运行结束' '1;38;5;252'))
    if ($script:LogPath) {
        Write-Host ("     " + (Paint '日志' '38;5;244') + "  $script:LogPath")
    }

    if ($ok.Count -gt 0) {
        Write-Host ''
        Write-Host ("   " + (Paint "这次改了 $($ok.Count) 项" '1;38;5;42'))
        foreach ($l in ($ok | Select-Object -Last 15)) {
            Write-Host ("     " + (Paint '✔' '38;5;42') + "  " + $l.Message)
        }
        if ($ok.Count -gt 15) { Write-Host ("     " + (Paint "…前 $($ok.Count - 15) 项见日志" '38;5;244')) }
    }
    if ($fail.Count -gt 0) {
        Write-Host ''
        Write-Host ("   " + (Paint "失败 $($fail.Count) 项" '1;38;5;203'))
        foreach ($l in $fail) {
            Write-Host ("     " + (Paint '✖' '38;5;203') + "  " + $l.Message)
        }
    }
    if ($dry.Count -gt 0) {
        Write-Host ''
        Write-Host ("   " + (Paint "演练：将会改动 $($dry.Count) 项，实际没动" '1;38;5;214'))
        foreach ($l in ($dry | Select-Object -Last 10)) {
            Write-Host ("     " + (Paint '·' '38;5;244') + "  " + $l.Message)
        }
    }
    if ($ok.Count -eq 0 -and $fail.Count -eq 0 -and $dry.Count -eq 0) {
        Write-Host ''
        $msg = switch ($Mode) {
            'check' { '只做了体检，没有改动任何设置' }
            'revert' { '还原完成，结果见上方' }
            'logs' { '只读取了日志' }
            default { '这一轮没有需要改动的地方' }
        }
        Write-Host ("     " + (Paint $msg '38;5;244'))
    }

    Write-Host ''
    Line '38;5;240'
    if ([Console]::IsInputRedirected) { return }
    $null = Read-Host '  按回车关闭窗口'
}

function Show-Logs {
    $dir = Join-Path $script:DataDir 'logs'
    if (-not (Test-Path -LiteralPath $dir)) { Warn '还没有日志，跑一次优化或清理就会生成'; return }
    $files = @(Get-ChildItem -LiteralPath $dir -Filter '*.log' | Sort-Object LastWriteTime -Descending)
    if ($files.Count -eq 0) { Warn '日志目录是空的'; return }
    Head '最近的运行记录'
    $i = 1
    foreach ($f in ($files | Select-Object -First 10)) {
        Write-Host ("     [{0}]  {1}   {2}   {3:N1} KB" -f $i, $f.Name, $f.LastWriteTime.ToString('MM-dd HH:mm'), ($f.Length / 1KB))
        $i++
    }
    Write-Host ''
    $newest = $files[0]
    Head "最近一次：$($newest.Name)"
    Get-Content -LiteralPath $newest.FullName -Encoding UTF8 | Select-Object -Last 25 | ForEach-Object { Note $_ }
    Write-Host ''
    Note "完整日志在 $dir"
}

function Reg-Set {
    param([string]$Path, [string]$Name, $Value, [string]$Kind = 'DWord')
    if ($DryRun) {
        DryNote "REG $Path\$Name = $Value"
        return
    }
    $existed = $false; $old = $null; $oldKind = ''
    try {
        $k = Get-Item -Path $Path -ErrorAction Stop
        $oldKind = $k.GetValueKind($Name).ToString()
        $old = $k.GetValue($Name)
        $existed = $true
    } catch { $existed = $false }

    if (-not (Test-Path -LiteralPath $Path)) { New-Item -Path $Path -Force | Out-Null }
    if ($existed) { Remove-ItemProperty -Path $Path -Name $Name -ErrorAction SilentlyContinue }
    New-ItemProperty -Path $Path -Name $Name -Value $Value -PropertyType $Kind -Force | Out-Null
    Add-Undo -Type 'Reg' -Path $Path -Name $Name -Old $old -Existed $existed -OldKind $oldKind
}

function Reg-Get {
    param([string]$Path, [string]$Name)
    try {
        $k = Get-Item -Path $Path -ErrorAction Stop
        return $k.GetValue($Name)
    } catch { return $null }
}

function Reg-Remove {
    param([string]$Path, [string]$Name)
    if ($DryRun) { DryNote "REG DELETE $Path\$Name"; return }
    $existed = $false; $old = $null; $oldKind = ''
    try {
        $k = Get-Item -Path $Path -ErrorAction Stop
        $oldKind = $k.GetValueKind($Name).ToString()
        $old = $k.GetValue($Name)
        $existed = $true
    } catch { $existed = $false }
    if (-not $existed) { return }
    Remove-ItemProperty -Path $Path -Name $Name -ErrorAction SilentlyContinue
    Add-Undo -Type 'Reg' -Path $Path -Name $Name -Old $old -Existed $true -OldKind $oldKind
}

function Get-UpdateState {
    $rows = @()
    foreach ($n in 'wuauserv', 'bits') {
        $s = Get-Service $n -ErrorAction SilentlyContinue
        if ($s) {
            $rows += [pscustomobject]@{ Item = "$n 服务"; Value = "$($s.StartType) / $($s.Status)"; Bad = ($s.StartType -eq 'Disabled') }
        }
    }
    $auPath = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'
    $wuPath = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'
    $uxPath = 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'

    $no = Reg-Get $auPath 'NoAutoUpdate'
    $rows += [pscustomobject]@{
        Item = '自动更新策略'
        Value = if ($null -eq $no) { '系统默认' } elseif ($no -eq 1) { '被策略禁用' } else { "AUOptions=$no" }
        Bad = ($no -eq 1)
    }
    $tr = Reg-Get $wuPath 'TargetReleaseVersion'
    $rows += [pscustomobject]@{
        Item = '目标版本锁定'
        Value = if ($null -eq $tr) { '未锁定' } else { "锁定在 $(Reg-Get $wuPath 'TargetReleaseVersionInfo')" }
        Bad = ($null -ne $tr)
    }
    $ws = Reg-Get $wuPath 'WUServer'
    $rows += [pscustomobject]@{
        Item = '更新服务器'
        Value = if ($null -eq $ws) { '微软官方' } else { $ws }
        Bad = ($null -ne $ws)
    }
    $px = Reg-Get $uxPath 'PauseUpdatesExpiryTime'
    $rows += [pscustomobject]@{
        Item = '暂停更新'
        Value = if ($null -eq $px) { '没有暂停' } else { "暂停到 $px" }
        Bad = ($null -ne $px)
    }
    return $rows
}

function Invoke-UpdateManager {
    if (-not (Test-Admin) -and -not $DryRun) {
        if (Request-Elevation 'update') { return }
        return
    }
    Head 'Windows 更新'
    $rows = @(Get-UpdateState)
    foreach ($r in $rows) {
        $mark = if ($r.Bad) { Paint '✖' '38;5;203' } else { Paint '✔' '38;5;42' }
        Write-Host ("     $mark  {0,-16} {1}" -f $r.Item, $r.Value)
    }
    $bad = @($rows | Where-Object { $_.Bad })
    $blocked = @($rows | Where-Object { $_.Item -eq '自动更新策略' -and $_.Bad })
    Write-Host ''
    if ($blocked.Count -gt 0) {
        Note '当前是「禁用更新」状态：系统不会自动下载和安装。'
    } elseif ($bad.Count -eq 0) {
        Note '当前是「正常」状态：更新按系统默认策略走。'
    } else {
        Note "有 $($bad.Count) 处被改动过，更新可能因此停掉。以「自动更新策略」为准。"
    }

    $action = ''
    if ($Enable) { $action = 'enable' }
    elseif ($Disable) { $action = 'disable' }
    elseif ($DryRun) {
        Write-Host ''
        Note '演练模式：上面是当前状态，不做任何改动。去掉 -DryRun 才会给出开关菜单。'
        return
    } else {
        Write-Host ''
        Write-Host ("   " + (Paint '[1]' '38;5;81') + "  开启更新     " + (Paint '清掉禁用策略，服务恢复正常' '38;5;244'))
        Write-Host ("   " + (Paint '[2]' '38;5;81') + "  禁用更新     " + (Paint '阻止自动下载安装，重启后依然生效' '38;5;244'))
        Write-Host ("   " + (Paint '[0]' '38;5;81') + "  返回")
        Write-Host ''
        if ([Console]::IsInputRedirected) { Warn '没有交互输入，已退出。命令行请用 -Enable 或 -Disable'; return }
        $pick = Read-Host '    选择'
        if ($pick -eq '1') { $action = 'enable' }
        elseif ($pick -eq '2') { $action = 'disable' }
        else { Warn '已返回'; return }
    }

    if ($action -eq 'disable') {
        Head '禁用更新'
        Reg-Set 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU' 'NoAutoUpdate' 1 'DWord'
        Reg-Set 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU' 'AUOptions' 2 'DWord'
        Write-Host ("  " + (Paint '✔' '38;5;42') + "  写入策略：不再自动下载和安装")
        Reg-Set 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'DisableWindowsUpdateAccess' 1 'DWord'
        Reg-Set 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'SetDisableUXWUAccess' 1 'DWord'
        Write-Host ("  " + (Paint '✔' '38;5;42') + "  关闭更新入口的访问权限")

        foreach ($n in 'wuauserv', 'UsoSvc', 'WaaSMedicSvc', 'bits', 'DoSvc') {
            $s = Get-Service $n -ErrorAction SilentlyContinue
            if (-not $s) { continue }
            if ($s.StartType -ne 'Disabled') {
                $oldType = "$($s.StartType)"
                Set-Service $n -StartupType Disabled -ErrorAction SilentlyContinue
                Add-Undo -Type 'Cmd' -Undo "Set-Service $n -StartupType $oldType"
                Write-Host ("  " + (Paint '✔' '38;5;42') + "  $n 设为禁用启动")
            }
            try { Stop-Service $n -Force -ErrorAction SilentlyContinue } catch { }
        }

        try {
            $tasks = @(Get-ScheduledTask -TaskPath '\Microsoft\Windows\UpdateOrchestrator\*' -ErrorAction SilentlyContinue | Where-Object { $_.State -ne 'Disabled' })
            foreach ($tk in $tasks) {
                Disable-ScheduledTask -TaskPath $tk.TaskPath -TaskName $tk.TaskName -ErrorAction SilentlyContinue | Out-Null
                Add-Undo -Type 'Cmd' -Undo "Enable-ScheduledTask -TaskPath '$($tk.TaskPath)' -TaskName '$($tk.TaskName)' -ErrorAction SilentlyContinue | Out-Null"
            }
            if ($tasks.Count -gt 0) { Write-Host ("  " + (Paint '✔' '38;5;42') + "  禁用 $($tasks.Count) 个更新计划任务") }
        } catch { }
        Log 'OK' '禁用 Windows 更新'
        $f = Save-BackupFile
        Write-Host ''
        Note '已永久禁用：策略、服务、计划任务三层都关了，重启后依然生效。'
        Note '原理：策略关自动下载，服务禁用阻止后台拉起，计划任务禁用防止 WaaSMedic 自己修回来。'
        if ($f) { Note "备份 $f" }
        return
    }

    Head '开启更新'
    $fixedSvc = 0
    foreach ($n in 'wuauserv', 'bits') {
        $s = Get-Service $n -ErrorAction SilentlyContinue
        if (-not $s) { continue }
        if ($s.StartType -eq 'Disabled') {
            Set-Service $n -StartupType Manual -ErrorAction SilentlyContinue
            Add-Undo -Type 'Cmd' -Undo "Set-Service $n -StartupType Disabled"
            Write-Host ("  " + (Paint '✔' '38;5;42') + "  $n 启动类型改回手动")
            Log 'OK' "$n 改回手动"
            $fixedSvc++
        }
        if ((Get-Service $n).Status -ne 'Running') {
            Start-Service $n -ErrorAction SilentlyContinue
            Write-Host ("  " + (Paint '✔' '38;5;42') + "  $n 已启动")
            Log 'OK' "$n 已启动"
        }
    }
    $targets = @(
        @{ P = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'; N = @('NoAutoUpdate', 'AUOptions') }
        @{ P = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; N = @('WUServer', 'WUStatusServer', 'UseWUServer', 'DisableWindowsUpdateAccess', 'DoNotConnectToWindowsUpdateInternetLocations', 'TargetReleaseVersion', 'TargetReleaseVersionInfo', 'SetDisableUXWUAccess') }
        @{ P = 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'; N = @('PauseUpdatesExpiryTime', 'PauseUpdatesStartTime', 'PauseFeatureUpdatesStartTime', 'PauseFeatureUpdatesEndTime', 'PauseQualityUpdatesStartTime', 'PauseQualityUpdatesEndTime') }
        @{ P = 'HKCU:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'; N = @('PauseUpdatesExpiryTime', 'PauseUpdatesStartTime', 'PauseFeatureUpdatesStartTime', 'PauseFeatureUpdatesEndTime', 'PauseQualityUpdatesStartTime', 'PauseQualityUpdatesEndTime') }
    )
    $removed = 0
    foreach ($tg in $targets) {
        foreach ($name in $tg.N) {
            if ($null -ne (Reg-Get $tg.P $name)) {
                Reg-Remove $tg.P $name
                $removed++
                Write-Host ("  " + (Paint '✔' '38;5;42') + "  清除 $name")
                Log 'OK' "清除 $name"
            }
        }
    }
    $f = Save-BackupFile
    Write-Host ''
    Write-Host ("     清除 $removed 项限制，服务处理 $fixedSvc 个")
    if ($f) { Note "备份 $f" }
    Note '原理：清掉策略和暂停标记，系统会在下次检查时自己拉取，不用手动点。'
}

function PowerSetting-Get {
    param([string]$Sub, [string]$Setting)
    try {
        $scheme = Get-ActiveSchemeGuid
        if (-not $scheme) { return $null }
        $p = "HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes\$scheme\$Sub\$Setting"
        $v = (Get-ItemProperty -Path $p -Name 'ACSettingIndex' -ErrorAction Stop).ACSettingIndex
        return [int]$v
    } catch { return $null }
}

function PowerCfg-Set {
    param([string]$Sub, [string]$Setting, [string]$Value)
    if ($DryRun) {
        DryNote "powercfg $Sub / $Setting = $Value"
        return
    }
    $old = PowerSetting-Get $Sub $Setting
    if ($null -eq $old) {
        throw "SKIP|当前电源方案里没有这一项（$Sub / $Setting）|部分主板和网卡驱动不提供这个电源设置，属于正常情况，跳过不影响其他项。想确认的话：控制面板 → 电源选项 → 更改计划设置 → 更改高级电源设置，找对应的子项"
    }
    $null = powercfg /setacvalueindex SCHEME_CURRENT $Sub $Setting $Value 2>$null
    if ($LASTEXITCODE -ne 0) { throw "powercfg 不支持该项: $Setting" }
    $null = powercfg /setactive SCHEME_CURRENT 2>$null
    Add-Undo -Type 'Cmd' -Undo "powercfg /setacvalueindex SCHEME_CURRENT $Sub $Setting $old; powercfg /setactive SCHEME_CURRENT"
}

function Get-GameDirs {
    $c = @()
    if ($GamePath) { $c += $GamePath }
    $c += @(
        'C:\Program Files (x86)\Steam\steamapps\common'
        'C:\Program Files\Steam\steamapps\common'
        'D:\SteamLibrary\steamapps\common'
        'E:\SteamLibrary\steamapps\common'
        'C:\Program Files\Epic Games'
        'D:\Epic Games'
        'C:\Program Files\Riot Games'
        'C:\Program Files\WeGameApps'
        'D:\WeGameApps'
    )
    return @($c | Where-Object { $_ -and (Test-Path -LiteralPath $_) })
}

$script:Actions = @(
    [pscustomobject]@{
        Id='power'; Tip='处理器升频有延迟，降频判断常落在帧与帧之间，表现就是随机掉帧'; Title='电源计划 → 卓越性能'; Profiles=@('net','aaa'); Impact=4; Risk='低'
        Desc='把处理器从节能档拉到满血，减少帧率波动'
        Test={ (Get-ActiveSchemeGuid) -in @('8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c','e9a42b02-d5df-448d-aa00-03f14749eb61') }
        Apply={
            if ($DryRun) { DryNote 'powercfg /setactive 卓越性能'; return }
            $cur = Get-ActiveSchemeGuid
            $list = powercfg /list | Out-String
            if ($list -notmatch 'e9a42b02') {
                $null = powercfg -duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61 2>$null
            }
            $target = 'e9a42b02-d5df-448d-aa00-03f14749eb61'
            if (((powercfg /list | Out-String) -notmatch 'e9a42b02')) {
                $target = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'
                Note '部分系统不提供「卓越性能」方案，已改用「高性能」（效果基本一致）'
            }
            $null = powercfg /setactive $target 2>$null
            if ((Get-ActiveSchemeGuid) -eq $cur) { throw '切换电源计划失败，请确认已用管理员身份运行' }
            Add-Undo -Type 'Cmd' -Undo "powercfg /setactive $cur"
        }
    }
    [pscustomobject]@{
        Id='gamedvr'; Tip='后台录制会持续抓帧并编码，编码器还在抢 GPU，稳定吃掉 5-10%'; Title='关闭游戏录制后台'; Profiles=@('net','aaa'); Impact=4; Risk='低'
        Desc='Game DVR 会在后台持续录制，实测吃掉 5-10% 帧率'
        Test={ (Reg-Get 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled') -eq 0 }
        Apply={
            Reg-Set 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled' 0 'DWord'
            Reg-Set 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled' 0 'DWord'
            if (Test-Admin) { Reg-Set 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR' 'AllowGameDVR' 0 'DWord' }
        }
    }
    [pscustomobject]@{
        Id='fse'; Tip='无边框要过 DWM 合成，多一次拷贝就多一帧左右的延迟'; Title='强制游戏走独占全屏'; Profiles=@('net','aaa'); Impact=3; Risk='低'
        Desc='绕过 Win11 的「全屏优化」合成层，降低画面延迟'
        Test={ (Reg-Get 'HKCU:\System\GameConfigStore' 'GameDVR_FSEBehaviorMode') -eq 2 }
        Apply={
            Reg-Set 'HKCU:\System\GameConfigStore' 'GameDVR_FSEBehaviorMode' 2 'DWord'
            Reg-Set 'HKCU:\System\GameConfigStore' 'GameDVR_HonorUserFSEBehaviorMode' 1 'DWord'
            Reg-Set 'HKCU:\System\GameConfigStore' 'GameDVR_DXGIHonorFSEWindowsCompatible' 1 'DWord'
            Reg-Set 'HKCU:\System\GameConfigStore' 'GameDVR_EFSEFeatureFlags' 0 'DWord'
        }
    }
    [pscustomobject]@{
        Id='priority'; Tip='只改时间片长度，不动线程优先级，收益在"被抢 CPU 时少掉帧"'; Title='前台程序优先拿 CPU'; Profiles=@('net','aaa'); Impact=2; Risk='低'
        Desc='Win32PrioritySeparation=26，前台进程获得更长 CPU 时间片'
        Test={ (Reg-Get 'HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl' 'Win32PrioritySeparation') -eq 26 }
        Apply={ Reg-Set 'HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl' 'Win32PrioritySeparation' 26 'DWord' }
    }
    [pscustomobject]@{
        Id='mmcss'; Tip='让调度器把游戏当实时任务排队，音频也走这条通道'; Title='MMCSS 游戏任务提权'; Profiles=@('net','aaa'); Impact=2; Risk='低'
        Desc='让 Windows 音频/调度子系统把游戏当作高优先级任务'
        Test={ (Reg-Get 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games' 'Scheduling Category') -eq 'High' }
        Apply={
            $p = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games'
            if (-not (Test-Path $p)) { New-Item -Path $p -Force | Out-Null }
            Reg-Set $p 'GPU Priority' 8 'DWord'
            Reg-Set $p 'Priority' 6 'DWord'
            Reg-Set $p 'Scheduling Category' 'High' 'String'
            Reg-Set $p 'SFIO Priority' 'High' 'String'
        }
    }
    [pscustomobject]@{
        Id='visual'; Tip='桌面动画和游戏抢同一份 GPU 合成资源，关掉桌面变丑但少个竞争者'; Title='关闭系统动画特效'; Profiles=@('net','aaa'); Impact=1; Risk='低'
        Desc='桌面动画会占用 GPU 合成资源，关掉更跟手'
        Test={ (Reg-Get 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects' 'VisualFXSetting') -eq 2 }
        Apply={ Reg-Set 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects' 'VisualFXSetting' 2 'DWord' }
    }
    [pscustomobject]@{
        Id='bgapps'; Tip='商店应用会周期性唤醒做同步，每次唤醒都是一次 CPU 和磁盘抢占'; Title='关闭后台应用常驻'; Profiles=@('net','aaa'); Impact=2; Risk='低'
        Desc='商店应用不再在后台偷吃 CPU 和内存'
        Test={ (Reg-Get 'HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications' 'GlobalUserDisabled') -eq 1 }
        Apply={ Reg-Set 'HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications' 'GlobalUserDisabled' 1 'DWord' }
    }
    [pscustomobject]@{
        Id='mouse'; Tip='默认有加速曲线，鼠标越快指针位移放大越多，关掉才是线性映射'; Title='关闭鼠标加速'; Profiles=@('net'); Impact=3; Risk='低'
        Desc='去掉指针精度带来的加速曲线，瞄准更线性（FPS/MOBA 刚需）'
        Test={ (Reg-Get 'HKCU:\Control Panel\Mouse' 'MouseSpeed') -eq '0' }
        Apply={
            Reg-Set 'HKCU:\Control Panel\Mouse' 'MouseSpeed' '0' 'String'
            Reg-Set 'HKCU:\Control Panel\Mouse' 'MouseThreshold1' '0' 'String'
            Reg-Set 'HKCU:\Control Panel\Mouse' 'MouseThreshold2' '0' 'String'
        }
    }
    [pscustomobject]@{
        Id='nagle'; Tip='小包攒批发送加上延迟 ACK，最多能等 200ms，这就是"ping 低但开枪慢"'; Title='关闭 TCP Nagle 算法'; Profiles=@('net'); Impact=3; Risk='低'
        Desc='小包不再攒批发送，网游延迟抖动明显下降'
        Test={
            $ok = $true
            Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces' -ErrorAction SilentlyContinue | ForEach-Object {
                $path = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$($_.PSChildName)"
                if ((Reg-Get $path 'TcpAckFrequency') -ne 1) { $ok = $false }
            }
            $ok
        }
        Apply={
            $ifaces = @(Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces' -ErrorAction SilentlyContinue)
            if ($DryRun) { DryNote "为 $($ifaces.Count) 个网络接口写入 TcpAckFrequency=1 / TCPNoDelay=1"; return }
            foreach ($i in $ifaces) {
                $path = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$($i.PSChildName)"
                Reg-Set $path 'TcpAckFrequency' 1 'DWord'
                Reg-Set $path 'TCPNoDelay' 1 'DWord'
            }
        }
    }
    [pscustomobject]@{
        Id='netthrottle'; Tip='NDIS 默认每处理 10 个包就让一次 CPU，关掉后包处理更及时'; Title='解除系统网络节流'; Profiles=@('net'); Impact=2; Risk='低'
        Desc='Windows 默认为多媒体保留带宽并限制网络包处理频率'
        Test={ (Reg-Get 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' 'NetworkThrottlingIndex') -eq -1 }
        Apply={ Reg-Set 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' 'NetworkThrottlingIndex' -1 'DWord' }
    }
    [pscustomobject]@{
        Id='delivery'; Tip='上行被占满时游戏的 ACK 会排队，表现出来是延迟飙升而不是丢包'; Title='关闭更新 P2P 上传'; Profiles=@('net'); Impact=2; Risk='低'
        Desc='传递优化会占用上行带宽，直接影响网游延迟'
        Test={ (Reg-Get 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DeliveryOptimization\Config' 'DODownloadMode') -eq 0 }
        Apply={ Reg-Set 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DeliveryOptimization\Config' 'DODownloadMode' 0 'DWord' }
    }
    [pscustomobject]@{
        Id='wifi'; Tip='省电模式下网卡要等 beacon 周期才收包，延迟从几毫秒变成几十毫秒'; Title='无线网卡满功率 + 关 USB 休眠'; Profiles=@('net'); Impact=2; Risk='低'
        Desc='网卡不再为省电降功率，鼠标键盘不会被系统挂起'
        Test={ (PowerSetting-Get '19cbb8fa-5279-450e-9fac-8a3d5fedd0c1' '12bbebe6-58d6-4636-95bb-3217ef867c1a') -eq 0 -and (PowerSetting-Get '2a737441-1930-4402-8d77-b2bebba308a3' '48e6b7a6-50f5-4782-a5d4-53bb8f07e226') -eq 0 }
        Apply={
            PowerCfg-Set '19cbb8fa-5279-450e-9fac-8a3d5fedd0c1' '12bbebe6-58d6-4636-95bb-3217ef867c1a' '0'
            PowerCfg-Set '2a737441-1930-4402-8d77-b2bebba308a3' '48e6b7a6-50f5-4782-a5d4-53bb8f07e226' '0'
        }
    }
    [pscustomobject]@{
        Id='stickykeys'; Tip='连按五次 Shift 会弹粘滞键提示，游戏直接失去焦点掉到桌面'; Title='关掉粘滞键等辅助快捷键'; Profiles=@('net'); Impact=2; Risk='低'
        Desc='连按五次 Shift 会弹粘滞键提示，游戏里正打着突然跳出桌面就是它'
        Test={ (Reg-Get 'HKCU:\Control Panel\Accessibility\StickyKeys' 'Flags') -eq '506' -and (Reg-Get 'HKCU:\Control Panel\Accessibility\ToggleKeys' 'Flags') -eq '58' }
        Apply={
            Reg-Set 'HKCU:\Control Panel\Accessibility\StickyKeys' 'Flags' '506' 'String'
            Reg-Set 'HKCU:\Control Panel\Accessibility\ToggleKeys' 'Flags' '58' 'String'
            Reg-Set 'HKCU:\Control Panel\Accessibility\FilterKeys' 'Flags' '122' 'String'
        }
    }
    [pscustomobject]@{
        Id='sysresp'; Tip='默认给普通后台任务留 20% 调度预算，降到 10% 游戏和音频多分一点'; Title='MMCSS 少留 CPU 给后台'; Profiles=@('net'); Impact=1; Risk='低'
        Desc='默认给非多媒体任务留 20% 的调度预算，降到 10% 让游戏和音频多分一点'
        Test={ (Reg-Get 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' 'SystemResponsiveness') -eq 10 }
        Apply={ Reg-Set 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' 'SystemResponsiveness' 10 'DWord' }
    }
    [pscustomobject]@{
        Id='niclat'; Tip='中断裁决攒够一批包才通知 CPU，EEE 会让链路进低功耗态，两者都摊平收包时间'; Title='关网卡中断裁决和节能以太网'; Profiles=@('net'); Impact=3; Risk='中'; Advanced=$true
        Desc='中断合并会攒够一批包才通知 CPU，绿色以太网会让链路进低功耗态，两者都增加延迟。改完网卡会重连一次'
        Test={
            $all = 0; $bad = 0
            foreach ($a in @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' })) {
                foreach ($p in @(Get-NetAdapterAdvancedProperty -Name $a.Name -ErrorAction SilentlyContinue)) {
                    if ($p.RegistryKeyword -match '^(InterruptModeration|\*InterruptModeration|EEE|EEELinkAdvertisement|GreenEthernet|EnableGreenEthernet)$') {
                        $all++
                        if ($p.RegistryValue -ne '0') { $bad++ }
                    }
                }
            }
            if ($all -eq 0) { return '这块网卡没有暴露中断裁决或节能以太网设置，跳过' }
            return ($bad -eq 0)
        }
        Apply={
            if ($DryRun) { DryNote 'Set-NetAdapterAdvancedProperty 关掉中断裁决 / 节能以太网'; return }
            $done = 0
            foreach ($a in @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' })) {
                foreach ($p in @(Get-NetAdapterAdvancedProperty -Name $a.Name -ErrorAction SilentlyContinue)) {
                    if ($p.RegistryKeyword -notmatch '^(InterruptModeration|\*InterruptModeration|EEE|EEELinkAdvertisement|GreenEthernet|EnableGreenEthernet)$') { continue }
                    if ($p.RegistryValue -eq '0') { continue }
                    $old = $p.RegistryValue
                    Set-NetAdapterAdvancedProperty -Name $a.Name -RegistryKeyword $p.RegistryKeyword -RegistryValue 0 -ErrorAction Stop
                    Add-Undo -Type 'Cmd' -Undo "Set-NetAdapterAdvancedProperty -Name '$($a.Name)' -RegistryKeyword '$($p.RegistryKeyword)' -RegistryValue $old -ErrorAction SilentlyContinue"
                    Note "$($a.Name) / $($p.DisplayName): $old → 0"
                    $done++
                }
            }
            if ($done -eq 0) { throw '没有需要改的项' }
        }
    }
    [pscustomobject]@{
        Id='pcie'; Tip='PCIe 的 L1 低功耗态退出要几十微秒，显卡空闲时可能掉进去'; Title='关闭 PCIe 链路省电'; Profiles=@('net'); Impact=2; Risk='低'
        Desc='显卡不再频繁进出低功耗状态，减少每帧的唤醒延迟'
        Test={ (PowerSetting-Get '501a4d13-42af-4429-9fd1-a8218c268e20' 'ee12f906-d277-404b-b6da-e5fa1a576df5') -eq 0 }
        Apply={ PowerCfg-Set '501a4d13-42af-4429-9fd1-a8218c268e20' 'ee12f906-d277-404b-b6da-e5fa1a576df5' '0' }
    }
    [pscustomobject]@{
        Id='parking'; Tip='从深度 C-state 唤醒要几百微秒到几毫秒，主线程落到刚唤醒的核心上就是微卡'; Title='关闭 CPU 核心停泊'; Profiles=@('net'); Impact=2; Risk='中'
        Desc='所有核心保持唤醒，消除「后台核心唤醒」造成的瞬时卡顿'
        Test={ (PowerSetting-Get '54533251-82be-4824-96c1-47b60b740d00' '0cc5b647-c1df-4637-891a-dec35c318583') -ge 100 }
        Apply={
            PowerCfg-Set '54533251-82be-4824-96c1-47b60b740d00' '0cc5b647-c1df-4637-891a-dec35c318583' '100'
            PowerCfg-Set '54533251-82be-4824-96c1-47b60b740d00' '893dee8e-2bef-41e0-89c6-b55d0929964c' '100'
        }
    }
    [pscustomobject]@{
        Id='hags'; Tip='GPU 自己管提交队列，省掉 CPU 侧内核调度器的排队和同步'; Title='开启硬件加速 GPU 调度'; Profiles=@('aaa'); Impact=4; Risk='低'; Restart=$true
        Desc='GPU 直接管理显存队列，降低 CPU 瓶颈（需重启生效）'
        Test={ (Reg-Get 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode') -eq 2 }
        Apply={ Reg-Set 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode' 2 'DWord' }
    }
    [pscustomobject]@{
        Id='defender'; Tip='实时扫描走文件系统过滤驱动，加载贴图时海量小文件读取会被逐个数一遍'; Title='给游戏目录加杀软排除'; Profiles=@('aaa'); Impact=3; Risk='低'
        Desc='防止实时扫描在加载贴图/着色器时造成卡顿尖峰'
        Test={
            $dirs = @(Get-GameDirs)
            if ($dirs.Count -eq 0) { return '没找到 Steam / Epic 等常见游戏目录，跳过' }
            try {
                $ex = @((Get-MpPreference).ExclusionPath)
                if ($ex.Count -gt 0 -and $ex[0] -match 'administrator|管理员') { return '要管理员权限才能读排除列表' }
                foreach ($d in $dirs) { if ($ex -contains $d) { return $true } }
            } catch { }
            return $false
        }
        Apply={
            if ($DryRun) { DryNote 'Add-MpPreference -ExclusionPath <游戏目录>'; return }
            if (-not (Test-Admin)) { throw '需要管理员权限' }
            $cands = @(Get-GameDirs)
            $existing = @()
            try { $existing = @((Get-MpPreference).ExclusionPath) } catch { }
            $added = @()
            foreach ($c in $cands) {
                if ($existing -notcontains $c) {
                    Add-MpPreference -ExclusionPath $c -ErrorAction SilentlyContinue
                    $added += $c
                    Note "已排除: $c"
                }
            }
            if ($added.Count -eq 0) { throw '目录已在排除列表里' }
            $list = ($added | ForEach-Object { "'" + ($_ -replace "'", "''") + "'" }) -join ','
            Add-Undo -Type 'Cmd' -Undo "foreach (`$x in @($list)) { Remove-MpPreference -ExclusionPath `$x -ErrorAction SilentlyContinue }"
        }
    }
    [pscustomobject]@{
        Id='pagefile'; Tip='页面文件扩容那一瞬间是磁盘密集操作，正好落在游戏里就是一次卡顿'; Title='固定虚拟内存大小'; Profiles=@('aaa'); Impact=2; Risk='中'; Advanced=$true
        Desc='避免系统动态扩缩页面文件造成的读取卡顿（内存 32G 以下更明显）'
        Test={ (Get-CimInstance Win32_ComputerSystem).AutomaticManagedPagefile -eq $false }
        Apply={
            if ($DryRun) { DryNote 'Win32_PageFileSetting → 固定大小'; return }
            $cs = Get-CimInstance Win32_ComputerSystem
            if ($cs.AutomaticManagedPagefile) {
                Set-CimInstance -InputObject $cs -Property @{ AutomaticManagedPagefile = $false }
                Add-Undo -Type 'Cmd' -Undo '$c=Get-CimInstance Win32_ComputerSystem; Set-CimInstance -InputObject $c -Property @{AutomaticManagedPagefile=$true}'
            }
            $ramGb = [math]::Round($cs.TotalPhysicalMemory / 1GB)
            $size  = [int]($ramGb * 1024 * 1.5)
            $pf = Get-CimInstance Win32_PageFileSetting -ErrorAction SilentlyContinue
            if ($pf) {
                Set-CimInstance -InputObject $pf -Property @{ InitialSize = $size; MaximumSize = $size }
            } else {
                New-CimInstance -ClassName Win32_PageFileSetting -Property @{ Name = 'C:\pagefile.sys'; InitialSize = $size; MaximumSize = $size } | Out-Null
            }
            Note "虚拟内存固定为 $size MB"
        }
    }
    [pscustomobject]@{
        Id='sysmain'; Tip='对纯 SSD 机型收益趋近于零，主要服务机械盘'; Title='关闭 SysMain 预读服务'; Profiles=@('aaa'); Impact=1; Risk='中'; Advanced=$true
        Desc='机械硬盘受益，纯 SSD 机型收益很小，可以不动'
        Test={ (Get-Service SysMain -ErrorAction SilentlyContinue).StartType -eq 'Disabled' }
        Apply={
            if ($DryRun) { DryNote 'Set-Service SysMain -StartupType Disabled'; return }
            $s = Get-Service SysMain -ErrorAction SilentlyContinue
            if (-not $s) { throw '服务不存在' }
            $old = $s.StartType.ToString()
            Set-Service SysMain -StartupType Disabled
            try { Stop-Service SysMain -Force -ErrorAction Stop } catch { }
            Add-Undo -Type 'Cmd' -Undo "Set-Service SysMain -StartupType $old"
        }
    }
    [pscustomobject]@{
        Id='hvci'; Tip='每次内核态内存访问都要过二级页表翻译和完整性校验，成本 3-8%'; Title='关闭内存完整性(HVCI)'; Profiles=@('aaa'); Impact=4; Risk='高'; Advanced=$true; Restart=$true
        Desc='虚拟化安全检查会消耗 3-8% 性能，代价是降低内核防护'
        Test={ (Reg-Get 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' 'Enabled') -eq 0 }
        Apply={ Reg-Set 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' 'Enabled' 0 'DWord' }
    }
    [pscustomobject]@{
        Id='vbs'; Tip='等于在 Hyper-V 之上再跑一个 Windows，多一层虚拟化开销'; Title='关闭 VBS 虚拟化安全'; Profiles=@('aaa'); Impact=4; Risk='高'; Advanced=$true; Restart=$true
        Desc='收益同 HVCI，但会连带关闭 WSL2 / Docker Desktop / 沙盒'
        Test={ ((bcdedit /enum '{current}' | Out-String) -match 'hypervisorlaunchtype\s+Off') }
        Apply={
            if ($DryRun) { DryNote 'bcdedit /set hypervisorlaunchtype off'; return }
            $before = (bcdedit /enum '{current}' | Out-String)
            $null = bcdedit /set hypervisorlaunchtype off 2>$null
            if ($LASTEXITCODE -ne 0) { throw 'bcdedit 执行失败' }
            $restore = if ($before -match 'hypervisorlaunchtype\s+Auto') { 'auto' } else { 'auto' }
            Add-Undo -Type 'Cmd' -Undo "bcdedit /set hypervisorlaunchtype $restore"
        }
    }
    [pscustomobject]@{
        Id='fsopt'; Tip='关掉系统的全屏优化合成，让游戏直接输出到显示器'; Title='关闭指定游戏的全屏优化'; Profiles=@('aaa'); Impact=2; Risk='低'; Advanced=$true; NeedsPath=$true
        Desc='针对单个 exe 关闭系统合成，需要指定游戏主程序路径'
        Test={ $false }
        Apply={
            $exe = $GamePath
            if (-not $exe) { throw '请用 -GamePath 指定游戏 exe，例如 -GamePath "D:\Games\xxx\game.exe"' }
            if (-not (Test-Path -LiteralPath $exe)) { throw "路径不存在: $exe" }
            Reg-Set 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers' $exe '~ DISABLEDXMAXIMIZEDWINDOWEDMODE' 'String'
        }
    }
)

foreach ($a in $script:Actions) {
    if (-not $a.PSObject.Properties['Restart'])  { $a | Add-Member -NotePropertyName Restart -NotePropertyValue $false }
    if (-not $a.PSObject.Properties['Advanced']) { $a | Add-Member -NotePropertyName Advanced -NotePropertyValue $false }
    if (-not $a.PSObject.Properties['NeedsPath']) { $a | Add-Member -NotePropertyName NeedsPath -NotePropertyValue $false }
    if (-not $a.PSObject.Properties['MinBuild']) { $a | Add-Member -NotePropertyName MinBuild -NotePropertyValue 0 }
    if ($a.Id -eq 'hags') { $a.MinBuild = 19041 }
}

function Format-Size {
    param([double]$Bytes)
    if ($Bytes -ge 1GB) { return ('{0:N2} GB' -f ($Bytes / 1GB)) }
    if ($Bytes -ge 1MB) { return ('{0:N1} MB' -f ($Bytes / 1MB)) }
    if ($Bytes -ge 1KB) { return ('{0:N0} KB' -f ($Bytes / 1KB)) }
    return "$Bytes B"
}

function Get-RamInfo {
    $os = Get-CimInstance Win32_OperatingSystem
    $total = [math]::Round($os.TotalVisibleMemorySize / 1KB)
    $free  = [math]::Round($os.FreePhysicalMemory / 1KB)
    return [pscustomobject]@{
        TotalMB  = $total
        FreeMB   = $free
        UsedPct  = if ($total -gt 0) { [math]::Round(($total - $free) / $total * 100) } else { 0 }
    }
}

function Clear-WorkingSet {
    if (-not ('WinFpsMem' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public class WinFpsMem {
    [DllImport("psapi.dll")] public static extern bool EmptyWorkingSet(IntPtr hProcess);
    [DllImport("kernel32.dll")] public static extern IntPtr OpenProcess(uint access, bool inherit, int pid);
    [DllImport("kernel32.dll")] public static extern bool CloseHandle(IntPtr h);
}
'@
    }
    $touched = 0
    $denied = 0
    foreach ($p in @(Get-Process -ErrorAction SilentlyContinue)) {
        try {
            $h = [WinFpsMem]::OpenProcess(0x0500, $false, $p.Id)
            if ($h -ne [IntPtr]::Zero) {
                $null = [WinFpsMem]::EmptyWorkingSet($h)
                $null = [WinFpsMem]::CloseHandle($h)
                $touched++
            } else { $denied++ }
        } catch { $denied++ }
    }
    return [pscustomobject]@{ Touched = $touched; Denied = $denied }
}

function Invoke-RamClean {
    Head '当前内存占用'
    $before = Get-RamInfo
    Get-Process -ErrorAction SilentlyContinue |
        Sort-Object WorkingSet64 -Descending |
        Select-Object -First 8 |
        ForEach-Object {
            $mb = [math]::Round($_.WorkingSet64 / 1MB)
            Write-Host ("     {0,-26} {1,7} MB" -f $_.ProcessName, $mb)
        }
    Write-Host ''
    Write-Host ("     可用 {0} / {1}   已用 {2}%" -f (Format-Size ($before.FreeMB * 1MB)), (Format-Size ($before.TotalMB * 1MB)), $before.UsedPct)

    if ($DryRun) { Note '演练模式，没有动任何进程。'; return }
    if (-not $Yes) {
        if ([Console]::IsInputRedirected) { Warn '没有交互输入，已取消。要自动执行请加 -Yes'; return }
        $ans = Read-Host "`n    把各进程的工作集压回页面文件？[y/N]"
        if ($ans -notmatch '^[Yy]') { Warn '已取消'; return }
    }

    $r = Clear-WorkingSet
    Start-Sleep -Milliseconds 700
    $after = Get-RamInfo
    $delta = $after.FreeMB - $before.FreeMB

    Head '回收结果'
    Log 'INFO' "内存 $($before.FreeMB)MB -> $($after.FreeMB)MB，处理 $($r.Touched) 个进程，跳过 $($r.Denied)"
    Write-Host ("     处理进程 {0} 个，没权限跳过 {1} 个" -f $r.Touched, $r.Denied)
    Write-Host ("     可用内存 {0} → {1}   {2}" -f (Format-Size ($before.FreeMB * 1MB)), (Format-Size ($after.FreeMB * 1MB)), (Paint ("+$(Format-Size ($delta * 1MB))") '38;5;42'))
    Write-Host ''
    Note '这部分内存不是凭空多了，是把进程的物理页压到页面文件里，用的时候还要读回来。'
    Note '开游戏前做这个没什么意义，反而可能因为缺页让头几十秒更卡。适合关掉一堆程序之后'
    Note '想马上把内存还给系统，或者内存小的机器准备开大软件之前。'
}

function Get-DirSize {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path -ErrorAction SilentlyContinue)) { return 0 }
    $sum = 0
    try {
        foreach ($f in @(Get-ChildItem -LiteralPath $Path -Recurse -Force -File -ErrorAction SilentlyContinue)) {
            $sum += $f.Length
        }
    } catch { }
    return $sum
}

function Get-CleanTargets {
    $sys = $env:SystemRoot
    $list = @(
        [pscustomobject]@{ Name = '用户临时文件'; Path = $env:TEMP; Kind = 'dir'; NeedAdmin = $false }
        [pscustomobject]@{ Name = '系统临时文件'; Path = "$sys\Temp"; Kind = 'dir'; NeedAdmin = $true }
        [pscustomobject]@{ Name = 'Windows 更新缓存'; Path = "$sys\SoftwareDistribution\Download"; Kind = 'dir'; NeedAdmin = $true; Service = 'wuauserv' }
        [pscustomobject]@{ Name = '传递优化缓存'; Path = "$sys\ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization"; Kind = 'dir'; NeedAdmin = $true }
        [pscustomobject]@{ Name = '崩溃转储'; Path = "$sys\Minidump"; Kind = 'dir'; NeedAdmin = $true }
        [pscustomobject]@{ Name = '错误报告'; Path = "$env:ProgramData\Microsoft\Windows\WER\ReportQueue"; Kind = 'dir'; NeedAdmin = $true }
        [pscustomobject]@{ Name = '缩略图缓存'; Path = "$env:LOCALAPPDATA\Microsoft\Windows\Explorer"; Kind = 'thumbs'; NeedAdmin = $false }
    )
    return $list
}

function Get-CleanReport {
    $rows = @()
    foreach ($t in (Get-CleanTargets)) {
        $size = 0
        if ($t.Kind -eq 'thumbs') {
            if (Test-Path -LiteralPath $t.Path -ErrorAction SilentlyContinue) {
                foreach ($f in @(Get-ChildItem -LiteralPath $t.Path -Filter 'thumbcache_*.db' -Force -ErrorAction SilentlyContinue)) { $size += $f.Length }
            }
        } else {
            $size = Get-DirSize $t.Path
        }
        $rows += [pscustomobject]@{ Target = $t; Size = $size }
    }
    if (Test-Path "$env:SystemRoot\MEMORY.DMP") {
        $dmp = Get-Item "$env:SystemRoot\MEMORY.DMP" -Force -ErrorAction SilentlyContinue
        if ($dmp) { $rows += [pscustomobject]@{ Target = [pscustomobject]@{ Name = '内存转储文件'; Path = $dmp.FullName; Kind = 'file'; NeedAdmin = $true }; Size = $dmp.Length } }
    }
    $rb = 0
    try {
        $rbPath = Join-Path $env:SystemDrive '$Recycle.Bin'
        $rb = Get-DirSize $rbPath
    } catch { }
    $rows += [pscustomobject]@{ Target = [pscustomobject]@{ Name = '回收站'; Path = $null; Kind = 'recycle'; NeedAdmin = $false }; Size = $rb }
    return $rows
}

function Invoke-DiskClean {
    if (-not (Test-Admin) -and -not $DryRun) {
        if (Request-Elevation 'disk') { return }
        Note '以普通权限继续，部分系统目录会跳过。'
    }
    $drive = $env:SystemDrive
    $vol = Get-Volume -DriveLetter $drive.TrimEnd(':') -ErrorAction SilentlyContinue
    $freeBefore = if ($vol) { $vol.SizeRemaining } else { 0 }

    Head "扫描 $drive 盘"
    $rows = @(Get-CleanReport)
    $total = ($rows | Measure-Object -Property Size -Sum).Sum

    Write-Host ''
    foreach ($r in $rows) {
        if ($r.Size -le 0) { continue }
        $flag = if ($r.Target.NeedAdmin -and -not (Test-Admin)) { '需要管理员' } else { '' }
        Write-Host ("     {0,-18} {1,10}   {2}" -f $r.Target.Name, (Format-Size $r.Size), (Paint $flag '38;5;214'))
    }
    Write-Host ''
    $rbRow = $rows | Where-Object { $_.Target.Kind -eq 'recycle' } | Select-Object -First 1
    $rbSize = if ($rbRow) { $rbRow.Size } else { 0 }
    $actionable = $total - $rbSize
    if ($rbSize -gt 0) {
        Write-Host ("     合计 " + (Paint (Format-Size $total) '1;38;5;42') + "，其中回收站 " + (Format-Size $rbSize) + "（默认不清）")
        Write-Host ("     缓存类可清 " + (Format-Size $actionable))
    } else {
        Write-Host ("     合计可释放 " + (Paint (Format-Size $total) '1;38;5;42'))
    }
    if ($freeBefore -gt 0) { Write-Host ("     当前剩余 " + (Format-Size $freeBefore)) }

    $doRecycle = $false
    if ($rbSize -gt 0) {
        if ($Recycle) { $doRecycle = $true }
        elseif (-not $Yes -and -not $DryRun) {
            Write-Host ''
            Note '回收站里是你自己删掉的东西，默认不动。'
            $a2 = Read-Host '    连回收站一起清？[y/N]'
            if ($a2 -match '^[Yy]') { $doRecycle = $true }
        }
    }

    $stale = Join-Path $env:SystemDrive 'Windows.old'
    if (Test-Path -LiteralPath $stale -ErrorAction SilentlyContinue) {
        $s = Get-DirSize $stale
        Write-Host ''
        Warn "还有 Windows.old 占 $([math]::Round($s/1MB)) MB，这个脚本不碰。确认不打算回滚系统版本的话，用「设置 → 系统 → 存储 → 清理建议」删。"
    }

    if ($total -le 0) { Note '没有可清理的内容'; return }
    if ($DryRun) { Note '演练模式，什么都没删。去掉 -DryRun 才会真删。'; return }
    if (-not $Yes) {
        Write-Host ''
        Warn '删掉的文件找不回来，这里没有撤销。'
        if ([Console]::IsInputRedirected) { Warn '没有交互输入，已取消。要自动执行请加 -Yes'; return }
        $ans = Read-Host "    确认清理？[y/N]"
        if ($ans -notmatch '^[Yy]') { Warn '已取消'; return }
    }

    Head '清理'
    $freedTotal = 0
    $failTotal = 0
    foreach ($r in $rows) {
        $t = $r.Target
        if ($t.Kind -eq 'recycle') {
            if (-not $doRecycle) {
                Write-Host ("  " + (Paint '·' '38;5;244') + "  回收站跳过（$(Format-Size $r.Size)），要清加 -Recycle")
                continue
            }
            try {
                Clear-RecycleBin -Force -ErrorAction SilentlyContinue
                Write-Host ("  " + (Paint '✔' '38;5;42') + "  清空回收站")
                $freedTotal += $r.Size
            } catch { $failTotal++ }
            continue
        }
        if (-not (Test-Path -LiteralPath $t.Path -ErrorAction SilentlyContinue)) { continue }
        $freed = 0; $fail = 0
        $svcName = if ($t.PSObject.Properties['Service']) { $t.Service } else { $null }
        $svc = $null
        if ($svcName) {
            $svc = Get-Service $svcName -ErrorAction SilentlyContinue
            if ($svc -and $svc.Status -eq 'Running') { Stop-Service $svcName -Force -ErrorAction SilentlyContinue }
        }
        if ($t.Kind -eq 'file') {
            try { $freed += (Get-Item $t.Path -Force).Length; Remove-Item -LiteralPath $t.Path -Force -ErrorAction Stop }
            catch { $fail++ }
        }
        elseif ($t.Kind -eq 'thumbs') {
            foreach ($f in @(Get-ChildItem -LiteralPath $t.Path -Filter 'thumbcache_*.db' -Force -ErrorAction SilentlyContinue)) {
                try { $freed += $f.Length; Remove-Item -LiteralPath $f.FullName -Force -ErrorAction Stop } catch { $fail++ }
            }
        }
        else {
            foreach ($i in @(Get-ChildItem -LiteralPath $t.Path -Force -ErrorAction SilentlyContinue)) {
                $sz = if ($i.PSIsContainer) { Get-DirSize $i.FullName } else { $i.Length }
                try { Remove-Item -LiteralPath $i.FullName -Recurse -Force -ErrorAction Stop; $freed += $sz }
                catch { $fail++ }
            }
        }
        if ($svcName -and $svc -and $svc.Status -ne 'Stopped') { Start-Service $svcName -ErrorAction SilentlyContinue }
        $freedTotal += $freed
        $failTotal += $fail
        if ($freed -gt 0) {
            $tail = if ($fail -gt 0) { (Paint "  $fail 个文件被占用跳过" '38;5;244') } else { '' }
            Write-Host ("  " + (Paint '✔' '38;5;42') + ("  {0}  {1}{2}" -f $t.Name, (Format-Size $freed), $tail))
        } elseif ($fail -gt 0) {
            $why = if (-not (Test-Admin)) { '要管理员权限' } else { '文件全被占用' }
            Write-Host ("  " + (Paint '·' '38;5;244') + ("  {0}  跳过（{1}）" -f $t.Name, $why))
        }
    }

    $vol2 = Get-Volume -DriveLetter $drive.TrimEnd(':') -ErrorAction SilentlyContinue
    $freeAfter = if ($vol2) { $vol2.SizeRemaining } else { 0 }
    Write-Host ''
    Log 'INFO' "清理释放 $(Format-Size $freedTotal)，跳过 $failTotal 个文件"
    Write-Host ("     释放 {0}，C 盘剩余 {1} → {2}" -f (Paint (Format-Size $freedTotal) '1;38;5;42'), (Format-Size $freeBefore), (Format-Size $freeAfter))
    if ($failTotal -gt 0) { Note "$failTotal 个文件正在被占用，跳过，不影响其他。" }
    Note '原理：只删能由系统重新生成的东西，删不掉说明正在被使用，跳过是正常的。'
    if (-not (Test-Admin)) { Note '有些目录要管理员权限才能清，双击启动器跑一遍能多清一些。' }
}

function Invoke-Action {
    param($Act)
    $label = $Act.Title
    $script:DryLog = New-Object System.Collections.ArrayList
    try {
        $probe = $false
        try { $probe = & $Act.Test } catch { $probe = $false }
        if ($probe -is [string]) {
            Write-Host ("  " + (Paint '·' '38;5;244') + "  $label  " + (Paint $probe '38;5;244'))
            Log 'SKIP' "$label  $probe"
            return 'skip-ok'
        }
        if ([bool]$probe) {
            Write-Host ("  " + (Paint '·' '38;5;244') + "  $label  " + (Paint '已是这个状态，跳过' '38;5;244'))
            Log 'SKIP' "$label  已是最优"
            return 'skip-ok'
        }
        & $Act.Apply
        Write-Host ("  " + (Paint '✔' '38;5;42') + "  $label")
        if ($Act.Tip) { Write-Host ("      原理  " + (Paint $Act.Tip '38;5;244')) }
        if ($DryRun) { Log 'DRY' "$label" } else { Log 'OK' "$label" }
        foreach ($d in $script:DryLog) {
            Write-Host ("       " + (Paint $d '38;5;244'))
            Log 'DETAIL' $d
        }
        return 'ok'
    } catch {
        $msg = "$($_.Exception.Message)"
        $reason = $msg
        $fix = ''
        if ($msg -match '^SKIP\|') {
            $parts = $msg.Split('|')
            $reason = if ($parts.Count -gt 1) { $parts[1] } else { '这台机器不支持这一项' }
            $fix = if ($parts.Count -gt 2) { $parts[2] } else { '跳过不影响其他项' }
            Write-Host ("  " + (Paint '·' '38;5;244') + "  $label  " + (Paint '跳过' '38;5;244'))
            Write-Host ("      原因  " + (Paint $reason '38;5;244'))
            if ($fix) { Write-Host ("      处理  " + (Paint $fix '38;5;244')) }
            Log 'SKIP' "$label  原因: $reason"
            return 'skip-ok'
        }
        if ($msg -match '\|') {
            $parts = $msg.Split('|', 2)
            $reason = $parts[0]
            $fix = $parts[1]
        } else {
            switch -Regex ($msg) {
                'administrator|管理员|拒绝访问|UnauthorizedAccess|Access is denied' {
                    $reason = '权限不够，改不了这一项'
                    $fix = '用管理员身份运行：双击「双击我-启动.bat」，或者右键 PowerShell 选「以管理员身份运行」'
                }
                '不支持|not supported|not recognized|不支持该项' {
                    $reason = '这台机器或这个驱动不提供这项设置'
                    $fix = '属于正常情况，跳过不影响其他项'
                }
                '不存在|not found|cannot find' {
                    $reason = '目标路径或服务在这台机器上不存在'
                    $fix = '可能是系统版本差异，跳过即可'
                }
                '被占用|being used|in use' {
                    $reason = '目标文件或服务正在被使用'
                    $fix = '关掉相关程序或服务后重试'
                }
            }
        }
        Write-Host ("  " + (Paint '✖' '38;5;203') + "  $label")
        Write-Host ("      原因  " + (Paint $reason '38;5;244'))
        if ($fix) { Write-Host ("      处理  " + (Paint $fix '38;5;244')) }
        Log 'FAIL' "$label  原因: $reason  处理: $fix"
        return 'fail'
    } finally {
        $script:DryLog = $null
    }
}

function Save-BackupFile {
    if ($DryRun -or $script:Undo.Count -eq 0) { return $null }
    if (-not (Test-Path $script:DataDir)) { New-Item -ItemType Directory -Path $script:DataDir -Force | Out-Null }
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $file  = Join-Path $script:DataDir "backup-$stamp.json"
    $payload = [ordered]@{
        version = $script:Version
        created = (Get-Date).ToString('s')
        author  = $script:Author
        machine = $env:COMPUTERNAME
        records = @($script:Undo)
    }
    $payload | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $file -Encoding UTF8
    Log 'INFO' "备份 $file（$($script:Undo.Count) 条）"
    return $file
}

function Show-Summary {
    param([hashtable]$Stat, [string]$BackupFile)
    Head '执行结果'
    Write-Host ("     完成 " + (Paint $Stat.ok '38;5;42') + " 项 ·  已最优 " + (Paint $Stat.skip '38;5;244') + " 项 ·  失败 " + (Paint $Stat.fail '38;5;203') + " 项")
    if ($BackupFile) {
        Write-Host ''
        Write-Host ("     " + (Paint '备份已保存' '38;5;179') + "  $BackupFile")
        Write-Host ("     " + (Paint '想反悔？' '38;5;244') + "  .\WinFPS.ps1 -Mode revert")
    }
    if ($script:LogPath) {
        Write-Host ("     " + (Paint '本次日志' '38;5;244') + "  $script:LogPath")
    }
    if ($DryRun) { Write-Host ("`n     " + (Paint '这是演练模式，什么都没改。去掉 -DryRun 才会真正生效。' '38;5;214')) }
}

function Get-HealthReport {
    Head '体检中（只读，不会改任何设置）'
    $issues = New-Object System.Collections.ArrayList
    $score  = 100

    try {
        $vc = Get-MainGpu
        if ($vc -and $vc.CurrentRefreshRate -gt 0) {
            $cur = [int]$vc.CurrentRefreshRate
            $max = [int]$vc.MaxRefreshRate
            if ($max -gt $cur + 5) {
                $score -= 15
                $hint = if ($script:IsWin11) { "设置 → 系统 → 显示 → 高级显示 → 选择 ${max}Hz" } else { "设置 → 系统 → 显示 → 高级显示设置 → 刷新率选 ${max}Hz" }
                [void]$issues.Add(@('✖', "桌面刷新率 ${cur}Hz，显示器支持 ${max}Hz", $hint, 15))
            } else {
                [void]$issues.Add(@('✔', "刷新率 ${cur}Hz（已到位）", '', 0))
            }
        }
    } catch { }

    $g = Get-ActiveSchemeGuid
    if ($g -in @('8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c','e9a42b02-d5df-448d-aa00-03f14749eb61')) {
        [void]$issues.Add(@('✔', '电源计划已为高性能', '', 0))
    } else {
        $score -= 10
        [void]$issues.Add(@('✖', '电源计划是「平衡/节能」', '切到卓越性能可减少帧率波动', 10))
    }

    if ((Reg-Get 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled') -eq 0) {
        [void]$issues.Add(@('✔', '游戏录制后台已关闭', '', 0))
    } else {
        $score -= 10
        [void]$issues.Add(@('✖', '后台游戏录制仍然开着', '这是最常见的一档白丢帧率', 10))
    }

    if ((Reg-Get 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode') -eq 2) {
        [void]$issues.Add(@('✔', '硬件加速 GPU 调度已开启', '', 0))
    } else {
        $score -= 8
        $hint = if ($script:IsWin11) { '设置 → 系统 → 屏幕 → 显示卡 → 更改默认图形设置' } else { '设置 → 系统 → 显示 → 图形设置' }
        [void]$issues.Add(@('✖', '硬件加速 GPU 调度未开启', $hint, 8))
    }

    try {
        $dg = Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard -ErrorAction Stop
        if ($dg.VirtualizationBasedSecurityStatus -eq 2) {
            $score -= 8
            [void]$issues.Add(@('✖', 'VBS 虚拟化安全正在运行', '会吃掉 3-8% 帧率，关不关自己权衡', 8))
        } else {
            [void]$issues.Add(@('✔', 'VBS 未运行（性能模式）', '', 0))
        }
    } catch { }

    if ((Reg-Get 'HKCU:\Control Panel\Mouse' 'MouseSpeed') -eq '0') {
        [void]$issues.Add(@('✔', '鼠标加速已关闭', '', 0))
    } else {
        $score -= 5
        [void]$issues.Add(@('✖', '鼠标加速开着（FPS 手感会飘）', '', 5))
    }

    try {
        $bad = 0; $tot = 0
        Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces' -ErrorAction SilentlyContinue | ForEach-Object {
            $tot++
            if ((Reg-Get $_.PSPath 'TcpAckFrequency') -ne 1) { $bad++ }
        }
        if ($tot -gt 0 -and $bad -gt 0) {
            $score -= 5
            [void]$issues.Add(@('✖', 'TCP Nagle 算法仍在生效', '小包会被攒批，网游延迟抖动', 5))
        } else {
            [void]$issues.Add(@('✔', 'TCP 低延迟参数已优化', '', 0))
        }
    } catch { }

    if ((Reg-Get 'HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications' 'GlobalUserDisabled') -eq 1) {
        [void]$issues.Add(@('✔', '后台应用已限制', '', 0))
    } else {
        $score -= 5
        [void]$issues.Add(@('✖', '商店应用在后台常驻', '', 5))
    }

    try {
        $n = Get-StartupCount
        if ($n -gt 15) {
            $score -= 6
            [void]$issues.Add(@('✖', "开机启动项 $n 个（偏多）", '任务管理器 → 启动 里关掉不需要的', 6))
        } else {
            [void]$issues.Add(@('✔', "开机启动项 $n 个", '', 0))
        }
    } catch { }


    try {
        if ((Get-CimInstance Win32_ComputerSystem).AutomaticManagedPagefile) {
            $score -= 4
            [void]$issues.Add(@('✖', '虚拟内存由系统自动管理', '大内存机型固定大小可减少卡顿尖峰', 4))
        } else {
            [void]$issues.Add(@('✔', '虚拟内存已固定', '', 0))
        }
    } catch { }

    if ($score -lt 0) { $score = 0 }

    Write-Host ''
    $barLen = 24
    $filled = [int][math]::Round($score / 100 * $barLen)
    $bar = ('█' * $filled) + ('░' * ($barLen - $filled))
    $color = if ($score -ge 85) { '38;5;42' } elseif ($score -ge 65) { '38;5;214' } else { '38;5;203' }
    Write-Host ''
    Write-Host ("     " + (Paint '游戏就绪分' '1;38;5;252') + "   " + (Paint $bar $color) + "  " + (Paint "$score / 100" '1;38;5;252'))
    Write-Host ''

    foreach ($i in $issues) {
        if ($i[0] -eq '✔') {
            Write-Host ("     " + (Paint '✔' '38;5;42') + "  " + (Paint $i[1] '38;5;244'))
        } else {
            Write-Host ("     " + (Paint '✖' '38;5;203') + "  " + $i[1] + "   " + (Paint "-$($i[3])" '38;5;203'))
            if ($i[2]) { Write-Host ("        " + (Paint "→ $($i[2])" '38;5;244')) }
        }
    }

    try {
        $cs = Get-CimInstance Win32_ComputerSystem
        $os = Get-CimInstance Win32_OperatingSystem
        $gpuObj = Get-MainGpu
        $gpu = if ($gpuObj) { $gpuObj.Name } else { '未知' }
        $ram = [math]::Round($cs.TotalPhysicalMemory / 1GB)
        Note "系统 $($os.Caption) $($os.Version)  ·  内存 ${ram}GB"
        Note "显卡 $gpu  ·  机型 $(if (Test-IsLaptop) {'笔记本'} else {'台式机'})"
    } catch { }

    Write-Host ''
    Note '建议：先跑一次全量优化，再重启，然后打一局对比。'
    Note '原理：分数只算软件层能改的部分，硬件问题（XMP 没开、独显没直连）它看不出来。'
    return $score
}

function Get-BackupFiles {
    if (-not (Test-Path $script:DataDir)) { return @() }
    return @(Get-ChildItem -Path $script:DataDir -Filter 'backup-*.json' | Sort-Object LastWriteTime -Descending)
}

function Invoke-Revert {
    param([string]$File)
    $files = @(Get-BackupFiles)
    if (-not $File -and $files.Count -eq 0) { Warn '没有找到任何备份，说明这台机器还没被优化过。'; return }

    if (-not $File) {
        if ($files.Count -eq 1 -or $Yes) {
            $File = $files[0].FullName
            if ($files.Count -gt 1) { Note "多个备份，按 -Yes 直接取最新的：$($files[0].Name)" }
        } else {
            if ([Console]::IsInputRedirected) { Warn '有多份备份但读不到输入，请用 -Backup 指定要还原哪一份'; return }
            Head '选择要还原的备份'
            for ($i = 0; $i -lt $files.Count; $i++) {
                Write-Host ("     [$($i+1)]  " + $files[$i].Name + "   " + (Paint $files[$i].LastWriteTime.ToString('yyyy-MM-dd HH:mm') '38;5;244'))
            }
            Write-Host ''
            $pick = Read-Host '   输入编号（回车 = 最新）'
            if ([string]::IsNullOrWhiteSpace($pick)) { $File = $files[0].FullName }
            elseif ($pick -match '^\d+$' -and [int]$pick -ge 1 -and [int]$pick -le $files.Count) { $File = $files[[int]$pick - 1].FullName }
            else { Warn '输入无效'; return }
        }
    }
    if (-not (Test-Path -LiteralPath $File)) { Warn "备份不存在: $File"; return }

    $data = Get-Content -LiteralPath $File -Raw | ConvertFrom-Json
    $records = @($data.records)
    Head "还原：$([IO.Path]::GetFileName($File))"
    Note "创建于 $($data.created)  ·  共 $($records.Count) 条改动记录"

    $ok = 0; $fail = 0
    [array]::Reverse($records)
    foreach ($r in $records) {
        try {
            if ($DryRun) { Write-Host ("     " + (Paint "[dry] 还原 $($r.Type) $($r.Path)$($r.Name)" '38;5;244')); continue }
            switch ($r.Type) {
                'Reg' {
                    if ($r.Existed) {
                        if (-not (Test-Path -LiteralPath $r.Path)) { New-Item -Path $r.Path -Force | Out-Null }
                        Remove-ItemProperty -Path $r.Path -Name $r.Name -ErrorAction SilentlyContinue
                        $kind = if ($r.OldKind) { $r.OldKind } else { 'DWord' }
                        $val = $r.Old
                        if ($kind -eq 'Binary' -and $null -ne $val) { $val = [byte[]]$val }
                        New-ItemProperty -Path $r.Path -Name $r.Name -Value $val -PropertyType $kind -Force | Out-Null
                    } else {
                        Remove-ItemProperty -Path $r.Path -Name $r.Name -ErrorAction SilentlyContinue
                    }
                }
                'Cmd' { Invoke-Expression $r.Undo }
            }
            $ok++
        } catch {
            $fail++
            Note "失败: $($_.Exception.Message)"
        }
    }
    Head '还原结果'
    Write-Host ("     成功 " + (Paint $ok '38;5;42') + " 条 ·  失败 " + (Paint $fail '38;5;203') + " 条")
    Log 'INFO' "还原 $([IO.Path]::GetFileName($File))  成功 $ok 失败 $fail"
    Note '部分项目（HVCI / VBS / GPU 调度）需要重启才真正恢复。'
    Note '原理：按倒序回放改动记录，原本不存在的值直接删掉，存在的按原类型写回。'
}

function Show-Menu {
    Write-Host ''
    Write-Host ("   " + (Paint '请选择（输入数字，回车）' '1;38;5;252'))
    Write-Host ''
    Write-Host ("   " + (Paint '[1]' '38;5;81') + "  网游模式     " + (Paint '降低输入延迟与网络抖动，适合 FPS / MOBA / 竞技' '38;5;244'))
    Write-Host ("   " + (Paint '[2]' '38;5;81') + "  3A 模式      " + (Paint '稳定帧生成、削平卡顿尖峰，适合单机大作' '38;5;244'))
    Write-Host ("   " + (Paint '[3]' '38;5;81') + "  全量优化     " + (Paint '两种一起做，最省事（推荐）' '38;5;42'))
    Write-Host ("   " + (Paint '[4]' '38;5;81') + "  只体检       " + (Paint '只读生成报告和评分，不改任何东西' '38;5;244'))
    Write-Host ("   " + (Paint '[5]' '38;5;81') + "  一键还原     " + (Paint '回到优化之前的原始状态' '38;5;244'))
    $advCount = @($script:Actions | Where-Object { $_.Advanced }).Count
    Write-Host ("   " + (Paint '[6]' '38;5;81') + "  高级选项     " + (Paint "含 $advCount 项有取舍的改动，默认不选" '38;5;179'))
    Write-Host ("   " + (Paint '[7]' '38;5;81') + "  清理内存     " + (Paint '把进程工作集压回页面文件，会掉帧，开游戏前别用' '38;5;244'))
    Write-Host ("   " + (Paint '[8]' '38;5;81') + "  清理 C 盘    " + (Paint '先扫描再确认，列出每一项能释放多少' '38;5;244'))
    Write-Host ("   " + (Paint '[9]' '38;5;81') + "  查看日志     " + (Paint '最近几次运行都做了什么' '38;5;244'))
    Write-Host ("   " + (Paint '[10]' '38;5;81') + " 更新开关     " + (Paint '开启或禁用 Windows 自动更新' '38;5;244'))
    Write-Host ("   " + (Paint '[0]' '38;5;81') + "  退出")
    Write-Host ''
    if (Test-IsLaptop) { Note '笔记本和台式机跑同一套。插电时用，用电池时这些设置会让续航明显变短。' }
    Refresh-Screen
    $ans = Read-Host '   你的选择'
    return $ans
}

function Run-Profile {
    param([string]$Profile)
    if (-not (Test-Admin) -and -not $DryRun) {
        if (Request-Elevation $Profile) { return }
        return
    }
    $want = switch ($Profile) {
        'net' { @('net') }
        'aaa' { @('aaa') }
        'all' { @('net','aaa') }
    }
    $targets = @($script:Actions | Where-Object {
        $a = $_
        ($a.Profiles | Where-Object { $want -contains $_ }) -and
        ($Advanced -or -not $a.Advanced) -and
        (-not $a.NeedsPath -or $GamePath) -and
        ($script:OSBuild -ge $a.MinBuild) -and
        (-not $Only -or ($Only -contains $a.Id))
    })


    $title = switch ($Profile) { 'net' { '网游模式' } 'aaa' { '3A 模式' } 'all' { '全量优化' } }
    Head "$title  ·  共 $($targets.Count) 项"

    if (-not $DryRun -and -not $Yes) {
        if ([Console]::IsInputRedirected) { Warn '没有交互输入，已取消。要自动执行请加 -Yes'; return }
        $ans = Read-Host "   将修改 $($targets.Count) 项设置，全部自动备份可还原。继续？[y/N]"
        if ($ans -notmatch '^[Yy]') { Warn '已取消'; return }
    }

    $stat = @{ ok = 0; skip = 0; fail = 0 }
    $applied = @()
    foreach ($a in $targets) {
        $r = Invoke-Action $a
        switch ($r) { 'ok' { $stat.ok++; $applied += $a } 'skip-ok' { $stat.skip++ } 'fail' { $stat.fail++ } }
    }

    $backupFile = Save-BackupFile
    Show-Summary -Stat $stat -BackupFile $backupFile

    $needRestart = @($applied | Where-Object { $_.Restart })
    if ($needRestart.Count -gt 0) {
        Write-Host ''
        Warn ("以下改动需要重启电脑才生效：" + (($needRestart | ForEach-Object { $_.Title }) -join '、'))
    }
    Write-Host ''
    Note '现在去打一局，用同样的地图/场景对比帧率。不满意就 -Mode revert 退回原状。'
}

function Run-Advanced {
    if (-not (Test-Admin) -and -not $DryRun) {
        if (Request-Elevation 'advanced') { return }
        return
    }
    $targets = @($script:Actions | Where-Object { $_.Advanced -and (-not $Only -or ($Only -contains $_.Id)) })
    Head "高级选项  ·  共 $($targets.Count) 项"
    Note '这些选项有真实取舍，不是「越优化越好」，请逐条确认。'
    Write-Host ''
    $picked = @()
    foreach ($a in $targets) {
        Write-Host ''
        Write-Host ("  " + (Paint "▸ $($a.Title)" '1;38;5;252') + "   " + (Paint "收益 $('★' * $a.Impact)$('☆' * (5 - $a.Impact))   风险 $($a.Risk)" '38;5;244'))
        Note $a.Desc
        $ans = Read-Host '    应用？[y/N]'
        if ($ans -match '^[Yy]') { $picked += $a }
    }
    if ($picked.Count -eq 0) { Warn '一项都没选'; return }
    $stat = @{ ok = 0; skip = 0; fail = 0 }
    Head '执行'
    foreach ($a in $picked) {
        $r = Invoke-Action $a
        switch ($r) { 'ok' { $stat.ok++ } 'skip-ok' { $stat.skip++ } 'fail' { $stat.fail++ } }
    }
    $f = Save-BackupFile
    Show-Summary -Stat $stat -BackupFile $f
}

try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch { }

Banner

if ($script:OSBuild -lt 10240) {
    Warn '只支持 Windows 10 1607 及以上。'
    return
}
if ($script:OSBuild -lt 19041) {
    Warn "当前 Build $($script:OSBuild) 偏老，硬件加速 GPU 调度等项会被跳过，建议升到 Windows 10 2004 以上。"
}

if ($Mode -notin @('logs','backups')) { Open-Log $Mode }
if ($Mode -eq 'logs') { Show-Logs; return }

if ($ListBackups -or $Mode -eq 'backups') {
    Head '已有备份'
    $files = @(Get-BackupFiles)
    if ($files.Count -eq 0) { Warn '还没有备份' }
    else { foreach ($f in $files) { Note "$($f.Name)   $($f.LastWriteTime.ToString('yyyy-MM-dd HH:mm'))" } }
    return
}

try {
if ($Mode -eq 'check') {
    $s = Get-HealthReport
    if ($s -lt 60) { Write-Host ''; Warn '分数偏低，建议直接跑 [3] 全量优化，然后重启再来看。' }
    return
}

if ($Mode -eq 'revert') { Invoke-Revert -File $Backup; return }
if ($Mode -eq 'update') { Invoke-UpdateManager; return }
if ($Mode -eq 'sysinfo') {
    Head '本机配置'
    Show-SystemInfo -Refresh:$Refresh
    Write-Host ''
    Note "缓存 $(Join-Path $script:DataDir 'sysinfo.json')，7 天内直接读；加 -Refresh 重新采集"
    return
}

$needsAdmin = $Mode -in @('net','aaa','all')
if ($needsAdmin -and -not (Test-Admin) -and -not $DryRun) {
    if (Request-Elevation $Mode) { exit 1 }
    Show-EndBanner
    exit 1
}

if ($Mode -eq 'menu') {
    while ($true) {
        $ans = Show-Menu
        if ([string]::IsNullOrWhiteSpace($ans) -or $ans -eq '0') { break }
        switch ($ans) {
            '1' { Run-Profile 'net' }
            '2' { Run-Profile 'aaa' }
            '3' { Run-Profile 'all' }
            '4' { Get-HealthReport | Out-Null }
            '5' { Invoke-Revert }
            '6' { Run-Advanced }
            '7' { Invoke-RamClean }
            '8' { Invoke-DiskClean }
            '9' { Show-Logs }
            '10' { Invoke-UpdateManager }
            default { Warn '没有这个选项' }
        }
        Write-Host ''
    }
    Write-Host ''; Note '再见。'
    return
}

if ($Mode -eq 'advanced') { Run-Advanced; return }
if ($Mode -eq 'ram') { Invoke-RamClean; return }
if ($Mode -eq 'disk') { Invoke-DiskClean; return }

Run-Profile $Mode
}
finally { Show-EndBanner }
