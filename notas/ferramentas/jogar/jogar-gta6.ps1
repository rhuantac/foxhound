# Joga o GTA VI no VIctory (branch fork-ours), sem teclas automáticas.
# 2026-11-28: build visual (vis-ab) mesclado no fork-ours (2232acd5); para voltar: tag fork-ours-antes-vis e C:\dev\VIctory-forkport\target\diag\victory-antes-vis.exe com o cache C:\dev\victory-cache-fork. -NanScrub opcional.
# O controle pode ser conectado antes ou durante o jogo (XInput: Xbox, ou PS via Steam Input/DS4Windows).
param([switch]$NanScrub)   # -NanScrub: limpa NaN/Inf (tela branca); traducao separada, cache frio na 1a vez
$env:VICTORY_CACHE_DIR = 'C:\dev\victory-cache-visab'
# Velocidade: combinacao mais rapida e estavel medida na 3060 Ti (~362 ms/frame em cena pesada).
$env:VICTORY_INDIRECT_WINDOW = '1'
$env:VICTORY_COPY_PLAIN = '1'
$env:VICTORY_QUEUE2 = '1'
$env:VICTORY_TEXTURE_NO_WAIT = '1'
# Protótipos de 2026-11-25 (268 -> 224 ms/frame na cena pesada). Para voltar atrás, comente as seis linhas.
# Mais arriscados, se algo sair errado: VICTORY_ABSENT_HELD (memória sem ler) e VICTORY_MIRROR_STRIPES (texturas erradas).
$env:VICTORY_MIRROR_FAST = '1'
$env:VICTORY_MIRROR_STRIPES = '1'
$env:VICTORY_LOOKUP_SHARED = '1'
$env:VICTORY_ALIAS_LAZY = '1'
$env:VICTORY_ABSENT_HELD = '1'
$env:VICTORY_GUARD_RUNS = '1'
# Luz ambiente no lugar da iluminacao por ray tracing (0.07 noite, 0.3 entardecer, 0.6 padrao, 1.4 meio-dia).
$env:VICTORY_AMBIENT = 'on'
$env:VICTORY_REFLECT_MISS = '1'   # reflexos que erram recebem a luz ambiente (olhos, pisos)
$env:VICTORY_AMBIENT_AIR = '1'    # limita a nevoa clara em interiores
$env:VICTORY_PAGE_WRITES = '1'    # refaz texturas escritas pelo DirectStorage depois do upload
if ($NanScrub) { $env:VICTORY_NAN_SCRUB = '1' } else { Remove-Item Env:VICTORY_NAN_SCRUB -ErrorAction SilentlyContinue }
Remove-Item Env:VICTORY_DRIVER_WATCH -ErrorAction SilentlyContinue
# A cutscene segue o tempo real, qualquer que seja o fps (o fator fixo adiantava a cena em relacao ao audio).
$env:VICTORY_SCENE_FRAME_CLOCK = 'auto'
$env:VICTORY_NO_WATCHDOG = '1'
Remove-Item Env:VICTORY_KEYS, Env:VICTORY_KEYS_UNTIL_WORLD, Env:VICTORY_SHADER_LOOP_LIMIT, Env:VICTORY_SKIP_PIPELINES, Env:VICTORY_CAPTURE, Env:VICTORY_CAPTURE_FRAMES -ErrorAction SilentlyContinue
& 'C:\dev\VIctory-forkport\target\diag\victory.exe' run "$env:GTA6_DUMP\game_scarlett_master.exe" --execute
