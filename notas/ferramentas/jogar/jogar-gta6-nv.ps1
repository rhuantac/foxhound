# Joga o GTA VI no build do fork trustno1-coder/VIctory-NVIDIA (base desde 2026-11-27: branch nv-ours em
# C:\dev\VIctory-NVIDIA, que acompanha nvidia1/main), com o launcher deles (scripts\play-foxhound.ps1).
#
#   .\jogar-gta6-nv.ps1 -SeriesS             perfil Series S (1280x720 por dentro), o que rodou a ~85 ms/frame
#   .\jogar-gta6-nv.ps1                      Series X, saída 1440p nativa (padrão deles)
#   .\jogar-gta6-nv.ps1 -Res 4k              Series X com a saída padrão do console
#   .\jogar-gta6-nv.ps1 -Build diag          build com diagnósticos (mais lento; capturas, VICTORY_KEYS)
#   Outras opções do launcher deles passam direto (-Dlss, -FrameGen, -Fps, -More @{...}).
#
# F1 abre o menu de configurações deles; o que ele salva fica em C:\dev\VIctory-NVIDIA\victory-settings.txt.
# O log de cada partida fica em %LOCALAPPDATA%\victory\logs\victory-nvidia-*.log.
# Atenção: este build às vezes cai na inicialização (escrita em 0x0 uns 40 s depois de abrir, antes do primeiro
# frame; 2 de 3 partidas em 2026-11-27). Se cair, é só abrir de novo.
#
# DLSS: o NVIDIA Streamline v2.14.16 está em C:\dev\VIctory-NVIDIA\nvidia-sdk (baixado em 2026-11-27), então o padrão deles
# vale: DLSS Quality. -Dlss off volta ao upscaling do jogo.
# Geração de frames, duas opções:
#   .\jogar-gta6-nv.ps1 -SeriesS -FrameGen -FgType dlss -FrameGenX 3   DLSS 3x pelo MFG Unlocker (~29 fps na tela)
#   .\jogar-gta6-nv.ps1 -SeriesS -FrameGen -FgType fsr                 FSR 3 da AMD, 2x (~25 fps na tela)
# A 3060 Ti só faz a do DLSS com o MFG Unlocker (mod de terceiros dashdogy/MFG-Unlocker v1.7.2, baixado em
# 2026-11-28 com aprovação, em %LOCALAPPDATA%\victory\mfg-unlocker). A opção MFG UNLOCKER do F1 não funciona por este
# script (só pelo `victory play`); por isso este script põe o mod como winmm.dll ao lado do victory.exe quando
# -FgType é dlss, e o tira nos outros casos. Backspace abre o menu do mod no jogo. Os DLLs da AMD (FidelityFX SDK 2.4.0)
# estão em C:\dev\VIctory-NVIDIA\amd-sdk. Se o menu F1 tiver salvo outro tipo de geração, o dele vale.
$env:VICTORY_CACHE_DIR = 'C:\dev\victory-cache'
$env:VICTORY_FIDELITYFX_DIR = 'C:\dev\VIctory-NVIDIA\amd-sdk\FidelityFX\bin'
$build = 'release'; $fgType = ''
for ($i = 0; $i -lt $args.Count - 1; $i++) {
    if ("$($args[$i])" -eq '-Build') { $build = "$($args[$i + 1])" }
    if ("$($args[$i])" -eq '-FgType') { $fgType = "$($args[$i + 1])" }
}
$mfg = Join-Path $env:LOCALAPPDATA 'victory\mfg-unlocker\MFGUnlocker.dll'
$proxy = "C:\dev\VIctory-NVIDIA\target\$build\winmm.dll"
if ($fgType -eq 'dlss' -and (Test-Path $mfg)) { Copy-Item $mfg $proxy -Force; Write-Host 'MFG Unlocker ligado (winmm.dll ao lado do victory.exe)' }
elseif (Test-Path $proxy) { Remove-Item $proxy -Force; Write-Host 'MFG Unlocker desligado' }
& 'C:\dev\VIctory-NVIDIA\scripts\play-foxhound.ps1' -Exe "$env:GTA6_DUMP\game_scarlett_master.exe" @args
