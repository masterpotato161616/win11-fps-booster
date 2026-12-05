param(
    [string]$Out = 'dist\WinFPS-GUI.exe'
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$src = Join-Path $root 'WinFPS.ps1'
$gui = Join-Path $root 'tools\gui\WinFPS.Gui.cs'
$ico = Join-Path $root 'assets\icon.ico'

$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe'
if (-not (Test-Path $csc)) { throw '找不到 csc.exe' }

$work = Join-Path $env:TEMP ('winfps-gui-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $work -Force | Out-Null

$manifest = @'
<?xml version="1.0" encoding="utf-8"?>
<assembly manifestVersion="1.0" xmlns="urn:schemas-microsoft-com:asm.v1">
  <assemblyIdentity version="1.0.0.0" name="WinFPS.GUI"/>
  <trustInfo xmlns="urn:schemas-microsoft-com:asm.v2">
    <security>
      <requestedPrivileges xmlns="urn:schemas-microsoft-com:asm.v3">
        <requestedExecutionLevel level="requireAdministrator" uiAccess="false" />
      </requestedPrivileges>
    </security>
  </trustInfo>
  <compatibility xmlns="urn:schemas-microsoft-com:compatibility.v1">
    <application>
      <supportedOS Id="{8e0f7a12-bfb3-4fe8-b9a5-48fd50a15a9a}"/>
      <supportedOS Id="{1f676c76-80e1-4239-95bb-83d0f6d0da78}"/>
    </application>
  </compatibility>
  <application xmlns="urn:schemas-microsoft-com:asm.v3">
    <windowsSettings>
      <dpiAware xmlns="http://schemas.microsoft.com/SMI/2005/WindowsSettings">true</dpiAware>
    </windowsSettings>
  </application>
</assembly>
'@
$mf = Join-Path $work 'gui.manifest'
Set-Content -LiteralPath $mf -Value $manifest -Encoding UTF8

$outPath = Join-Path $root $Out
$outDir = Split-Path -Parent $outPath
if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }

$args2 = @(
    '/nologo'
    '/target:winexe'
    '/platform:x86'
    '/optimize+'
    ('/out:' + $outPath)
    ('/win32manifest:' + $mf)
    ('/win32icon:' + $ico)
    ('/resource:' + $src + ',WinFPS.ps1')
    '/r:System.dll'
    '/r:System.Drawing.dll'
    '/r:System.Windows.Forms.dll'
    '/r:System.Web.Extensions.dll'
    $gui
)
$log = & $csc $args2 2>&1 | Out-String
if ($LASTEXITCODE -ne 0) { Write-Host $log; throw '编译失败' }
Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue
$info = Get-Item $outPath
"生成 $Out  $([math]::Round($info.Length/1KB,1)) KB  32 位  GUI"
