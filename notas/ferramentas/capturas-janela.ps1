# Capturas só da janela do victory.exe (PrintWindow com PW_RENDERFULLCONTENT), a cada -Every segundos, sem pegar o resto
# da tela do usuário (2026-11-28). Uso: .\capturas-janela.ps1 -Out C:\pasta -Every 45
param([Parameter(Mandatory)][string]$Out, [int]$Every = 45, [int]$StartAfter = 150)
Add-Type -AssemblyName System.Drawing
Add-Type @'
using System; using System.Runtime.InteropServices;
public static class Win {
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr dc, uint flags);
}
'@
New-Item -ItemType Directory -Force $Out | Out-Null
for ($i = 0; $i -lt 120 -and -not (Get-Process victory -ErrorAction SilentlyContinue); $i++) { Start-Sleep 1 }
Start-Sleep $StartAfter
$n = 0
while ($p = Get-Process victory -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1) {
    $r = New-Object Win+RECT
    if ([Win]::GetWindowRect($p.MainWindowHandle, [ref]$r) -and ($r.R - $r.L) -gt 100) {
        $bmp = New-Object System.Drawing.Bitmap ($r.R - $r.L), ($r.B - $r.T)
        $g = [System.Drawing.Graphics]::FromImage($bmp); $dc = $g.GetHdc()
        $null = [Win]::PrintWindow($p.MainWindowHandle, $dc, 2)
        $g.ReleaseHdc($dc)
        $bmp.Save((Join-Path $Out ('{0:D3}-{1:HHmmss}.jpg' -f $n, (Get-Date))), [System.Drawing.Imaging.ImageFormat]::Jpeg)
        $g.Dispose(); $bmp.Dispose(); $n++
    }
    Start-Sleep $Every
}
"$n capturas em $Out"
