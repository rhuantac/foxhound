# Joga o GTA VI no VIctory, perfil Series S, com o build VISUAL (branch vis-ab, 2026-11-27): fork-ours f490923a +
# vidro/transluc. + sombras em cascata (fork-vis) + samplers da biblioteca + reflexos que erram com luz ambiente +
# orcamento do Series S no codigo + nova tentativa de textura + sampler de comparacao separado. Cache proprio (ja quente).
# Primeira rodada com cache frio pode deixar a cabeca/cabelo da personagem quebrados ate fechar o jogo: use o cache quente.
#   -SemAr -> sem o limite do ar volumetrico em interiores (nevoa clara)
#   -SemPageWrites -> sem refazer texturas quando o DirectStorage escreve depois (rostos/armarios pretos)
#   -Slots -> com -Captura, registra os slots de textura dos draws de cenario (para achar a textura dos armarios pretos)
#   -Neutro -> cinza no lugar de textura que ainda nao existe (em vez de preto)
#   -NanScrub -> limpa NaN/Inf nas saidas dos shaders (para a tela branca do prologo; traducao separada, cache frio na 1a vez)
#
#   .\jogar-gta6-series-s-visual.ps1               -> tudo que foi medido com ganho, inclusive as duas mudancas de risco
#   .\jogar-gta6-series-s-visual.ps1 -Seguro       -> sem as duas mudancas de risco (se a imagem estiver errada, teste assim)
#   .\jogar-gta6-series-s-visual.ps1 -FrameGen     -> com geracao de frames do FSR (dobra os frames apresentados)
#   .\jogar-gta6-series-s-visual.ps1 -FrameGen -Barras -> idem, com barras coloridas nas laterais dos frames gerados
#   .\jogar-gta6-series-s-visual.ps1 -Captura      -> captura sob demanda: criar notas-gta6\ferramentas\capturar.txt durante
#     o jogo salva o frame seguinte e o outro (png, -ops.txt e targets) em notas-gta6\ferramentas\cap-jogo; um numero
#     de 1 a 8 no arquivo pede essa quantidade de frames (ex.: '4' > capturar.txt). O jogo apaga o arquivo ao capturar.
param([switch]$NanScrub, [switch]$SemAr, [switch]$SemPageWrites, [switch]$Neutro, [switch]$Slots, [switch]$Seguro, [switch]$FrameGen, [switch]$Barras, [switch]$Captura)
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
$env:VICTORY_SCENE_FRAME_CLOCK = 'auto'
$env:VICTORY_NO_WATCHDOG = '1'
$env:VICTORY_FIDELITYFX_DIR = 'C:\dev\ffx-sdk\dll'
$env:VICTORY_REFLECT_MISS = '1'
if ($SemAr) { Remove-Item Env:VICTORY_AMBIENT_AIR -ErrorAction SilentlyContinue } else { $env:VICTORY_AMBIENT_AIR = '1' }
if ($SemPageWrites) { Remove-Item Env:VICTORY_PAGE_WRITES -ErrorAction SilentlyContinue } else { $env:VICTORY_PAGE_WRITES = '1' }
if ($Slots) { $env:VICTORY_LIST_SLOTS = '43e240,3711fd,573d18,659039,22452a,3f93c9,6d609e,ee78da,4af21b,9d7908,659fd9' } else { Remove-Item Env:VICTORY_LIST_SLOTS -ErrorAction SilentlyContinue }
if ($Neutro) { $env:VICTORY_TEXTURE_NEUTRAL = '1' } else { Remove-Item Env:VICTORY_TEXTURE_NEUTRAL -ErrorAction SilentlyContinue }
if ($NanScrub) { $env:VICTORY_NAN_SCRUB = '1' } else { Remove-Item Env:VICTORY_NAN_SCRUB -ErrorAction SilentlyContinue }
Remove-Item Env:VICTORY_CARD_ROOM_FOR_TARGETS_MB, Env:VICTORY_CARD_ROOM_FOR_BUFFERS, Env:VICTORY_TEXTURE_ROOM_PERCENT -ErrorAction SilentlyContinue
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
Remove-Item Env:VICTORY_KEYS, Env:VICTORY_KEYS_UNTIL_WORLD, Env:VICTORY_SHADER_LOOP_LIMIT, Env:VICTORY_SKIP_PIPELINES, Env:VICTORY_CAPTURE_FRAMES, Env:VICTORY_D3D12_DRED -ErrorAction SilentlyContinue
if ($Captura) {
    New-Item -ItemType Directory -Force 'C:\dev\VIctory\notas-gta6\ferramentas\cap-jogo' | Out-Null
    Remove-Item 'C:\dev\VIctory\notas-gta6\ferramentas\capturar.txt' -ErrorAction SilentlyContinue
    $env:VICTORY_CAPTURE = 'C:\dev\VIctory\notas-gta6\ferramentas\cap-jogo'
    $env:VICTORY_DUMP_TARGETS = '1'
    $env:VICTORY_CAPTURE_TRIGGER = 'C:\dev\VIctory\notas-gta6\ferramentas\capturar.txt'
} else {
    Remove-Item Env:VICTORY_CAPTURE, Env:VICTORY_DUMP_TARGETS, Env:VICTORY_CAPTURE_TRIGGER -ErrorAction SilentlyContinue
}
& 'C:\dev\VIctory-visa\target\diag\victory.exe' run "$env:GTA6_DUMP\game_scarlett_master.exe" --execute --console=series-s
