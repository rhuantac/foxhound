# Joga o GTA VI no VIctory, perfil Series S (branch fork-ours, consolidado em 2026-11-27, f490923a), sem teclas automaticas.
# 2026-11-28: build visual (vis-ab) mesclado no fork-ours (2232acd5); para voltar: tag fork-ours-antes-vis e C:\dev\VIctory-forkport\target\diag\victory-antes-vis.exe com o cache C:\dev\victory-cache-fork. -NanScrub opcional.
# 1280x720 interno, FSR 3.1 da AMD para 1920x1080.
# Para voltar ao build anterior: C:\dev\VIctory-forkport\target\diag\victory-antes-submit.exe (tag fork-ours-antes-submit).
#
#   .\jogar-gta6-series-s.ps1               -> tudo que foi medido com ganho, inclusive as duas mudancas de risco
#   .\jogar-gta6-series-s.ps1 -Seguro       -> sem as duas mudancas de risco (se a imagem estiver errada, teste assim)
#   .\jogar-gta6-series-s.ps1 -FrameGen     -> com geracao de frames do FSR (dobra os frames apresentados)
#   .\jogar-gta6-series-s.ps1 -FrameGen -Barras -> idem, com barras coloridas nas laterais dos frames gerados
param([switch]$NanScrub, [switch]$Seguro, [switch]$FrameGen, [switch]$Barras)
$env:VICTORY_CACHE_DIR = 'C:\dev\victory-cache-visab'
$env:VICTORY_INDIRECT_WINDOW = '1'
$env:VICTORY_COPY_PLAIN = '1'
$env:VICTORY_QUEUE2 = '1'
$env:VICTORY_TEXTURE_NO_WAIT = '1'
$env:VICTORY_MIRROR_FAST = '1'
$env:VICTORY_MIRROR_STRIPES = '1'
$env:VICTORY_LOOKUP_SHARED = '1'
$env:VICTORY_ALIAS_LAZY = '1'
$env:VICTORY_ABSENT_HELD = '1'
$env:VICTORY_AMBIENT = 'on'
$env:VICTORY_REFLECT_MISS = '1'   # reflexos que erram recebem a luz ambiente (olhos, pisos)
$env:VICTORY_AMBIENT_AIR = '1'    # limita a nevoa clara em interiores
$env:VICTORY_PAGE_WRITES = '1'    # refaz texturas escritas pelo DirectStorage depois do upload
if ($NanScrub) { $env:VICTORY_NAN_SCRUB = '1' } else { Remove-Item Env:VICTORY_NAN_SCRUB -ErrorAction SilentlyContinue }
$env:VICTORY_SCENE_FRAME_CLOCK = 'auto'
$env:VICTORY_NO_WATCHDOG = '1'
$env:VICTORY_CARD_ROOM_FOR_TARGETS_MB = '1400'
$env:VICTORY_CARD_ROOM_FOR_BUFFERS = '0'
$env:VICTORY_TEXTURE_ROOM_PERCENT = '94'
$env:VICTORY_FIDELITYFX_DIR = 'C:\dev\ffx-sdk\dll'
# As duas mudancas de risco para a imagem, as duas com ganho medido na mesma rodada (2026-11-27):
#  - BACK_OWN_VIEW: -9 ms por frame (+-3). O que os shaders escreveram volta para a memoria do jogo por uma view nossa.
#  - WC_NO_BACK:   -11 ms por frame (+-1,3). Buffers grandes em memoria write-combined nao voltam da placa.
#    Se paredes ou objetos sumirem ou piscarem, a suspeita e esta.
if ($Seguro) {
    Remove-Item Env:VICTORY_BACK_OWN_VIEW, Env:VICTORY_WC_NO_BACK -ErrorAction SilentlyContinue
} else {
    $env:VICTORY_BACK_OWN_VIEW = '1'
    $env:VICTORY_WC_NO_BACK = '1'
}
if ($FrameGen) { $env:VICTORY_FRAMEGEN = '1' } else { Remove-Item Env:VICTORY_FRAMEGEN -ErrorAction SilentlyContinue }
if ($FrameGen -and $Barras) { $env:VICTORY_FRAMEGEN_LINES = '1' } else { Remove-Item Env:VICTORY_FRAMEGEN_LINES -ErrorAction SilentlyContinue }
Remove-Item Env:VICTORY_DRIVER_WATCH, Env:VICTORY_GUARD_RUNS -ErrorAction SilentlyContinue
Remove-Item Env:VICTORY_KEYS, Env:VICTORY_KEYS_UNTIL_WORLD, Env:VICTORY_SHADER_LOOP_LIMIT, Env:VICTORY_SKIP_PIPELINES, Env:VICTORY_CAPTURE, Env:VICTORY_CAPTURE_FRAMES, Env:VICTORY_D3D12_DRED -ErrorAction SilentlyContinue
& 'C:\dev\VIctory-forkport\target\diag\victory.exe' run "$env:GTA6_DUMP\game_scarlett_master.exe" --execute --console=series-s
