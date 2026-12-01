# Capturas da tela principal a cada -Every segundos enquanto victory.exe roda, para comparar imagem entre rodadas
# automáticas (2026-11-28). Uso: .\capturas.ps1 -Out C:\pasta -Every 45
param([Parameter(Mandatory)][string]$Out, [int]$Every = 45, [int]$StartAfter = 150)
Add-Type -AssemblyName System.Drawing, System.Windows.Forms
New-Item -ItemType Directory -Force $Out | Out-Null
for ($i = 0; $i -lt 120 -and -not (Get-Process victory -ErrorAction SilentlyContinue); $i++) { Start-Sleep 1 }
Start-Sleep $StartAfter
$n = 0
while (Get-Process victory -ErrorAction SilentlyContinue) {
    $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
    $bmp = New-Object System.Drawing.Bitmap $b.Width, $b.Height
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.CopyFromScreen($b.Location, [System.Drawing.Point]::Empty, $b.Size)
    $f = Join-Path $Out ('{0:D3}-{1:HHmmss}.jpg' -f $n, (Get-Date))
    $bmp.Save($f, [System.Drawing.Imaging.ImageFormat]::Jpeg)
    $g.Dispose(); $bmp.Dispose(); $n++
    Start-Sleep $Every
}
"$n capturas em $Out"
