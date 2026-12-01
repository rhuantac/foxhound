# Rodada automática do fork TaynanGT/Vice-Tay (worktree C:\dev\VIctory-vicetay) na mesma cena das rodadas da nv-ours:
# Series S, DLSS performance, geração de frames da AMD, Enter automático (VICTORY_KEYS), fecha depois de -Minutes.
# Antes de abrir o jogo, traduz os shaders que faltam (`victory shaders --if-needed`), fora do tempo medido.
# O log sai em %LOCALAPPDATA%\victory\logs\victory-vicetay-*.log (2026-11-28).
param([int]$Minutes = 15, [int]$Tries = 3, [string]$More = '')
if (Get-Process victory -ErrorAction SilentlyContinue) { 'victory.exe já está rodando: nada feito'; return }
$repo = 'C:\dev\VIctory-vicetay'
$gameDir = $env:GTA6_DUMP
$game = Join-Path $gameDir 'game_scarlett_master.exe'
$env:VICTORY_CACHE_DIR = 'C:\dev\victory-cache-vicetay'
$env:VICTORY_GAME_DIR = $gameDir
$env:VICTORY_FIDELITYFX_DIR = 'C:\dev\VIctory-NVIDIA\amd-sdk\FidelityFX\bin'
$env:VICTORY_DLSS_DIR = 'C:\dev\VIctory-NVIDIA\nvidia-sdk\Streamline\bin\x64'
Push-Location $repo
& "$repo\target\diag\victory.exe" shaders --if-needed $gameDir
"shaders: exit $LASTEXITCODE"
Pop-Location
$keys = (((3..36) | ForEach-Object { "$($_ * 5):Enter" }) + ((19..36) | ForEach-Object { "$($_ * 10):Enter" })) -join ','
$logs = Join-Path $env:LOCALAPPDATA 'victory\logs'
$extra = if ($More) { ";$More" } else { '' }
for ($try = 1; $try -le $Tries; $try++) {
    $log = Join-Path $logs ('victory-vicetay-{0:yyyyMMdd-HHmmss}.log' -f (Get-Date))
    $cmd = "& '$repo\scripts\play.ps1' -Exe '$game' -Console series-s -Dlss performance -FrameGen -SkipShaders -Windowed -More @{VICTORY_KEYS='$keys';VICTORY_LOG_FILE='$log'$extra}"
    $t0 = Get-Date
    $ps = Start-Process powershell -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', $cmd) -PassThru -WindowStyle Minimized
    $v = $null
    for ($i = 0; $i -lt 120 -and -not $v; $i++) { Start-Sleep 1; $v = Get-Process victory -ErrorAction SilentlyContinue | Where-Object { $_.StartTime -ge $t0 } | Select-Object -First 1 }
    if (-not $v) { 'victory.exe não iniciou em 2 min'; return }
    "tentativa $try victory.exe pid=$($v.Id) log=$log"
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
    $null = $v.CloseMainWindow()
    if (-not $v.WaitForExit(90 * 1000)) { Stop-Process -Id $v.Id -Force; "morto depois de $Minutes min" } else { "fechado depois de $Minutes min" }
}
$null = $ps.WaitForExit(30 * 1000)
"elapsed=$((Get-Date) - $t0)"
$log
