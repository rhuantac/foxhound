# Rodada automática do build diag deste fork (C:\dev\VIctory-NVIDIA ou uma worktree de teste), com o launcher do
# upstream (scripts\play-nvidia.ps1) e Enter automático pelos menus. Fecha o jogo depois de -Minutes. O log sai em
# %LOCALAPPDATA%\victory\logs\victory-nvidia-*.log. Precisa da variável de ambiente GTA6_DUMP (pasta do dump).
# Padrão desde 2026-12-01: sem DLSS e sem FSR (decisão do usuário) e com -NoMenu (ignora o que o F1 salvou).
#   .\run-nv.ps1 -Minutes 12 -SeriesS           perfil Series S (1280x720 por dentro)
param(
    [int]$Minutes = 12,
    [ValidateSet('1440', '1080to1440', '4k')][string]$Res = '1440',
    [string]$Dlss = 'off',
    [switch]$SeriesS,
    # Geração de frames do FSR 3 da AMD (a 3060 Ti não faz a do DLSS). DLLs do FidelityFX SDK 2.4.0 (scripts\get-amd-fsr.ps1
    # deles; os do 2.0.0 carregam mas todo preparo falha). Só roda com DLSS ligado (-Dlss quality).
    [switch]$FrameGen,
    # Qual geração de frames: fsr (FSR 3, 2x) ou dlss (na 3060 Ti só com o MFG Unlocker: -Mfg).
    [ValidateSet('fsr', 'dlss')][string]$FgType = 'fsr',
    [ValidateRange(2, 6)][int]$FrameGenX = 2,
    # MFG Unlocker (mod de terceiros, scripts\get-mfg-unlocker.ps1 deles, em %LOCALAPPDATA%\victory\mfg-unlocker).
    [switch]$Mfg,
    [string]$CacheDir = 'C:\dev\victory-cache',
    # Opções a mais ou por cima das do launcher deles, como texto de hashtable: "VICTORY_THIN='0';VICTORY_SYNC_FINE='0'"
    [string]$More = '',
    # O build deles às vezes cai na inicialização (escrita em 0x0, ~40 s): tenta de novo até este número de vezes.
    [int]$Tries = 3,
    # Worktree cujo exe (target\diag) e launcher são usados: C:\dev\VIctory-NVIDIA (a base) ou a de um teste.
    [string]$Repo = 'C:\dev\VIctory-NVIDIA',
    # Usa as opções salvas pelo F1 (victory-settings.txt) em vez de ignorá-las.
    [switch]$UseMenu,
    # Preload do launcher antes do jogo (traduz e prepara os pipelines com as opções desta partida); a primeira
    # vez num cache novo leva dezenas de minutos, então a espera pelo jogo passa de 3 min para 2 h.
    [switch]$Preload
)
if (Get-Process victory -ErrorAction SilentlyContinue) { 'victory.exe já está rodando: nada feito'; return }
if (-not $env:GTA6_DUMP) { 'defina GTA6_DUMP (pasta do dump do jogo) antes'; return }
# O launcher roda victory.exe auxiliares (shader-model, get-d3d12, preload) antes do jogo: o jogo é o que tem " run ".
function Get-GameProcess([datetime]$Since) {
    Get-CimInstance Win32_Process -Filter "Name='victory.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -match '\srun\s' } |
        ForEach-Object { Get-Process -Id $_.ProcessId -ErrorAction SilentlyContinue } |
        Where-Object { $_.StartTime -ge $Since } | Select-Object -First 1
}
$repo = $Repo
# Worktrees de teste usam os arquivos da NVIDIA e as opções salvas pelo F1 da base, para comparar igual com igual.
$env:VICTORY_STREAMLINE_DIR = 'C:\dev\VIctory-NVIDIA\nvidia-sdk\Streamline\bin\x64'
if ($repo -ne 'C:\dev\VIctory-NVIDIA' -and (Test-Path 'C:\dev\VIctory-NVIDIA\victory-settings.txt')) {
    Copy-Item 'C:\dev\VIctory-NVIDIA\victory-settings.txt' (Join-Path $repo 'victory-settings.txt') -Force
}
$game = "$env:GTA6_DUMP\game_scarlett_master.exe"
$keys = (((3..36) | ForEach-Object { "$($_ * 5):Enter" }) + ((19..36) | ForEach-Object { "$($_ * 10):Enter" })) -join ','
$env:VICTORY_CACHE_DIR = $CacheDir
$extra = if ($More) { ";$More" } else { '' }
if ($Mfg) { $extra += ";VICTORY_MFG_UNLOCKER='1';VICTORY_MFG_UNLOCKER_DLL='$env:LOCALAPPDATA\victory\mfg-unlocker\MFGUnlocker.dll'" }
$fg = if ($FrameGen) { $env:VICTORY_FIDELITYFX_DIR = 'C:\dev\VIctory-NVIDIA\amd-sdk\FidelityFX\bin'; " -FrameGen -FgType $FgType -FrameGenX $FrameGenX" } else { ' -NoFrameGenReady' }
$cmd = "& '$repo\scripts\play-nvidia.ps1' -Exe '$game' -Build diag -Res $Res -Dlss $Dlss$fg$(if ($SeriesS) { ' -SeriesS' })$(if (-not $UseMenu) { ' -NoMenu' })$(if ($Preload) { ' -Preload -NoPreloadWindow' }) -More @{VICTORY_KEYS='$keys'$extra}"
for ($try = 1; $try -le $Tries; $try++) {
    $t0 = Get-Date
    $ps = Start-Process powershell -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', $cmd) -PassThru -WindowStyle Minimized
    $v = $null
    $wait = if ($Preload -and $try -eq 1) { 7200 } else { 180 }
    for ($i = 0; $i -lt $wait -and -not $v; $i++) { Start-Sleep 1; $v = Get-GameProcess $t0 }
    if (-not $v) { "o jogo (victory.exe run) não iniciou em $($wait / 60) min"; return }
    if ($Preload -and $try -eq 1) { "preload terminou em $([int]((Get-Date) - $t0).TotalMinutes) min"; $t0 = Get-Date }
    "tentativa $try victory.exe pid=$($v.Id)"
    # Caiu nos primeiros 2 min: a queda da inicialização; espera o processo sumir e tenta de novo.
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
Get-ChildItem (Join-Path $env:LOCALAPPDATA 'victory\logs') -Filter 'victory-nvidia-*.log' | Sort-Object LastWriteTime | Select-Object -Last 1 -ExpandProperty FullName
