param(
    [string]$Source = 'WinFPS.ps1',
    [string]$Out = 'dist\WinFPS.exe',
    [switch]$NoElevate
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$src = Join-Path $root $Source
if (-not (Test-Path $src)) { throw "找不到 $src" }

$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path $csc)) { $csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe' }
if (-not (Test-Path $csc)) { throw '找不到 csc.exe，需要 .NET Framework 4.x' }

$work = Join-Path $env:TEMP ('winfps-build-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $work -Force | Out-Null

$program = @'
using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Security.Cryptography;
using System.Text;

static class Program
{
    static string Extract(byte[] data, string hash)
    {
        string[] roots = new string[] {
            Path.GetDirectoryName(Assembly.GetExecutingAssembly().Location),
            Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "WinFPS"),
            Path.GetTempPath()
        };
        Exception last = null;
        foreach (string root in roots)
        {
            if (string.IsNullOrEmpty(root)) { continue; }
            try
            {
                string dir = Path.Combine(root, "WinFPS-" + hash);
                Directory.CreateDirectory(dir);
                string ps1 = Path.Combine(dir, "WinFPS.ps1");
                byte[] old = File.Exists(ps1) ? File.ReadAllBytes(ps1) : null;
                if (old == null || old.Length != data.Length)
                {
                    File.WriteAllBytes(ps1, data);
                }
                return ps1;
            }
            catch (Exception ex) { last = ex; }
        }
        throw new IOException("无法解出脚本：" + (last == null ? "没有可写目录" : last.Message));
    }

    static int Main(string[] args)
    {
        try
        {
            Assembly asm = Assembly.GetExecutingAssembly();
            string res = null;
            foreach (string n in asm.GetManifestResourceNames())
            {
                if (n.EndsWith("WinFPS.ps1", StringComparison.OrdinalIgnoreCase)) { res = n; break; }
            }
            if (res == null) { Console.Error.WriteLine("脚本资源缺失"); return 1; }

            byte[] data;
            using (Stream s = asm.GetManifestResourceStream(res))
            using (MemoryStream ms = new MemoryStream())
            {
                s.CopyTo(ms);
                data = ms.ToArray();
            }

            string hash;
            using (SHA1 sha = SHA1.Create())
            {
                hash = BitConverter.ToString(sha.ComputeHash(data)).Replace("-", "").Substring(0, 12);
            }

            string ps1 = Extract(data, hash);

            StringBuilder sb = new StringBuilder();
            sb.Append("-NoProfile -ExecutionPolicy Bypass -File \"").Append(ps1).Append('"');
            foreach (string a in args)
            {
                sb.Append(' ');
                if (a.IndexOf(' ') >= 0 || a.IndexOf('"') >= 0)
                {
                    sb.Append('"').Append(a.Replace("\"", "\\\"")).Append('"');
                }
                else { sb.Append(a); }
            }

            ProcessStartInfo psi = new ProcessStartInfo("powershell.exe", sb.ToString());
            psi.UseShellExecute = false;
            psi.EnvironmentVariables["WINFPS_LAUNCHER"] = "1";
            Process p = Process.Start(psi);
            p.WaitForExit();
            int code = p.ExitCode;
            p.Dispose();
            if (code != 0)
            {
                Console.WriteLine();
                Console.WriteLine("  Something went wrong (exit " + code + "). Press Enter to close.");
                try { Console.ReadLine(); } catch { }
            }
            return code;
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine(ex.Message);
            return 1;
        }
    }
}
'@
Set-Content -LiteralPath (Join-Path $work 'Program.cs') -Value $program -Encoding UTF8

$level = if ($NoElevate) { 'asInvoker' } else { 'requireAdministrator' }
$manifest = @"
<?xml version="1.0" encoding="utf-8"?>
<assembly manifestVersion="1.0" xmlns="urn:schemas-microsoft-com:asm.v1">
  <assemblyIdentity version="1.0.0.0" name="WinFPS"/>
  <trustInfo xmlns="urn:schemas-microsoft-com:asm.v2">
    <security>
      <requestedPrivileges xmlns="urn:schemas-microsoft-com:asm.v3">
        <requestedExecutionLevel level="$level" uiAccess="false" />
      </requestedPrivileges>
    </security>
  </trustInfo>
  <compatibility xmlns="urn:schemas-microsoft-com:compatibility.v1">
    <application>
      <supportedOS Id="{8e0f7a12-bfb3-4fe8-b9a5-48fd50a15a9a}"/>
      <supportedOS Id="{1f676c76-80e1-4239-95bb-83d0f6d0da78}"/>
    </application>
  </compatibility>
</assembly>
"@
Set-Content -LiteralPath (Join-Path $work 'app.manifest') -Value $manifest -Encoding UTF8

Add-Type -AssemblyName System.Drawing
$size = 64
$bmp = New-Object System.Drawing.Bitmap($size, $size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAlias
$g.Clear([System.Drawing.Color]::Transparent)
$bg = New-Object System.Drawing.SolidBrush([System.Drawing.ColorTranslator]::FromHtml('#0d1117'))
$g.FillEllipse($bg, 1, 1, $size - 3, $size - 3)
$pen = New-Object System.Drawing.Pen([System.Drawing.ColorTranslator]::FromHtml('#3fb950'), 2.5)
$g.DrawArc($pen, 8, 8, $size - 17, $size - 17, 135, 270)
$brush = New-Object System.Drawing.SolidBrush([System.Drawing.ColorTranslator]::FromHtml('#58a6ff'))
$font = New-Object System.Drawing.Font('Segoe UI', 26, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
$fmt = New-Object System.Drawing.StringFormat
$fmt.Alignment = [System.Drawing.StringAlignment]::Center
$fmt.LineAlignment = [System.Drawing.StringAlignment]::Center
$g.DrawString('W', $font, $brush, (New-Object System.Drawing.RectangleF(0, 0, $size, $size)), $fmt)
$g.Dispose()
$pngMs = New-Object System.IO.MemoryStream
$bmp.Save($pngMs, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
$png = $pngMs.ToArray()
$pngMs.Dispose()

$icoPath = Join-Path $work 'app.ico'
$fs = [System.IO.File]::Create($icoPath)
$bw = New-Object System.IO.BinaryWriter($fs)
$bw.Write([uint16]0); $bw.Write([uint16]1); $bw.Write([uint16]1)
$bw.Write([byte]0); $bw.Write([byte]0); $bw.Write([byte]0); $bw.Write([byte]0)
$bw.Write([uint16]1); $bw.Write([uint16]32)
$bw.Write([uint32]$png.Length)
$bw.Write([uint32]22)
$bw.Write($png)
$bw.Close(); $fs.Close()

$outPath = Join-Path $root $Out
$outDir = Split-Path -Parent $outPath
if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }

$args2 = @(
    '/nologo'
    '/target:exe'
    '/platform:anycpu'
    '/optimize+'
    ('/out:' + $outPath)
    ('/win32manifest:' + (Join-Path $work 'app.manifest'))
    ('/win32icon:' + $icoPath)
    ('/resource:' + $src + ',WinFPS.ps1')
    (Join-Path $work 'Program.cs')
)
$log = & $csc $args2 2>&1 | Out-String
if ($LASTEXITCODE -ne 0) {
    Write-Host $log
    throw '编译失败'
}
Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue
$info = Get-Item $outPath
"生成 $Out  $([math]::Round($info.Length/1KB,1)) KB  提权=$(-not $NoElevate)"
