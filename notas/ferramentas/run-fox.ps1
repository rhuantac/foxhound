# Rodada automática do build diag do foxhound (readmet3xt-lab/foxhound, clone em C:\dev\foxhound), com o launcher
# dele (scripts\play-foxhound.ps1) e Enter automático pelos menus. Mesmas condições do run-nv.ps1, para comparar:
# sem DLSS e sem geração de frames, sem limite de fps (-Fps 1000; o padrão dele é o limite de 30 do próprio jogo),
# cache próprio. O launcher traduz os shaders e compila os pipelines conhecidos antes de abrir o jogo.
# O log sai em %LOCALAPPDATA%\victory\logs\foxhound-*.log. Precisa da variável de ambiente GTA6_DUMP.
#   .\run-fox.ps1 -Minutes 15 -SeriesS
param(
    [int]$Minutes = 15,
    [switch]$SeriesS,
    [ValidateSet('1440', '3440', '1080to1440', '4k')][string]$Res = '1440',
    [string]$Repo = 'C:\dev\foxhound',
    [string]$CacheDir = 'C:\dev\victory-cache-foxhound',
    # Opções a mais, como texto de hashtable: "VICTORY_X='1';VICTORY_Y='0'"
    [string]$More = '',
    [int]$Tries = 3
)
if (Get-Process victory -ErrorAction SilentlyContinue) { 'victory.exe já está rodando: nada feito'; return }
if (-not $env:GTA6_DUMP) { 'defina GTA6_DUMP (pasta do dump do jogo) antes'; return }
# O launcher roda victory.exe auxiliares (shaders, compilação de pipelines) antes do jogo: o jogo é o que tem " run ".
function Get-GameProcess([datetime]$Since) {
    Get-CimInstance Win32_Process -Filter "Name='victory.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -match '\srun\s' } |
        ForEach-Object { Get-Process -Id $_.ProcessId -ErrorAction SilentlyContinue } |
        Where-Object { $_.StartTime -ge $Since } | Select-Object -First 1
}
$game = "$env:GTA6_DUMP\game_scarlett_master.exe"
$keys = (((3..36) | ForEach-Object { "$($_ * 5):Enter" }) + ((19..36) | ForEach-Object { "$($_ * 10):Enter" })) -join ','
$env:VICTORY_CACHE_DIR = $CacheDir
$extra = if ($More) { ";$More" } else { '' }
$cmd = "& '$Repo\scripts\play-foxhound.ps1' -Exe '$game' -Build diag -Res $Res -Dlss off -Fps 1000$(if ($SeriesS) { ' -SeriesS' }) -More @{VICTORY_KEYS='$keys'$extra}"
for ($try = 1; $try -le $Tries; $try++) {
    $t0 = Get-Date
    $ps = Start-Process powershell -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', $cmd) -PassThru -WindowStyle Minimized
    $v = $null
    # A preparação (tradução e pipelines) pode levar dezenas de minutos num cache novo.
    for ($i = 0; $i -lt 7200 -and -not $v; $i++) { Start-Sleep 1; $v = Get-GameProcess $t0; if (-not $v -and $ps.HasExited) { break } }
    if (-not $v) { 'o jogo (victory.exe run) não iniciou'; return }
    "preparação levou $([int]((Get-Date) - $t0).TotalMinutes) min"; $t0 = Get-Date
    "tentativa $try victory.exe pid=$($v.Id)"
    if ($v.WaitForExit(120 * 1000)) {
        $null = $ps.WaitForExit(30 * 1000)
        "tentativa $try terminou em $([int]((Get-Date) - $t0).TotalSeconds) s"
        while (Get-Process victory -ErrorAction SilentlyContinue) { Start-Sleep 2 }
        Start-Sleep 5
        continue
    }
    break
}
if ($v.HasExited) { 'todas as tentativas caíram'; return }
if (-not $v.WaitForExit(($Minutes - 2) * 60 * 1000)) {
    # Fecha a janela primeiro, para o jogo suspender e a biblioteca de pipelines ser salva.
    $null = $v.CloseMainWindow()
    if (-not $v.WaitForExit(90 * 1000)) { Stop-Process -Id $v.Id -Force; "morto depois de $Minutes min" } else { "fechado depois de $Minutes min" }
}
$null = $ps.WaitForExit(30 * 1000)
"elapsed=$((Get-Date) - $t0)"
Get-ChildItem (Join-Path $env:LOCALAPPDATA 'victory\logs') -Filter 'foxhound-*.log' | Sort-Object LastWriteTime | Select-Object -Last 1 -ExpandProperty FullName
