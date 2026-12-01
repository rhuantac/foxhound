# Defeitos visuais

Quase tudo aqui foi investigado na base antiga `fork-ours` (2026-11-25 a 28). Na base nvidia1 o usuário jogou até a cidade e a água depois da PR #822 e achou a imagem normal (MELHORIAS › #822 testada); o que o upstream já cobre está marcado. **Reavalie o sintoma no fork novo antes de portar qualquer correção.**

Fontes: [VISUAIS](../arquivo/ACHADOS-VISUAIS.md), [ESTADO](../arquivo/ESTADO-2026-12-01.md), [MELHORIAS](../arquivo/MELHORIAS-NV.md).
Regra: hashes de shader, offsets e capturas do jogo ficam só em logs locais; nunca em arquivo versionado (VISUAIS › 4.1, 8).

## Tabela

| Sintoma | Causa | Correção ou switch | Estado | Fonte |
|---|---|---|---|---|
| Interiores e sombras chapados ou escuros | ray tracing (sombras e iluminação global) desligado | luz ambiente constante `VICTORY_AMBIENT=on` (0.6; usuário ajusta: 0.07 noite, 0.3 entardecer, 1.4 meio-dia) | contornado no `fork-ours`; RT completo descartado em 8 GB | VISUAIS › 2, 3.6; ESTADO › Receita |
| Luz ambiente adaptativa estoura (nível ~25 ao ar livre) ou deixa a cela escura; blocos na borda de baixo | imagem do céu 25–140× acima da unidade da tela | `fork-amb` (`VICTORY_AMBIENT_SKY_MATCH=1` tira o estouro) | descartado: usuário prefere `constant:0.3` | ESTADO › fork-amb |
| Albedo preto no cenário (só personagens com textura) | draws do cenário pegam textura por índice no heap; a fila que as cria era recusada por falta de VRAM | `fork-tex`: mips sob demanda (`VICTORY_LEVELS_ON_DEMAND`, piso 256 KB), `VICTORY_PICKED`, `VICTORY_ROOM_RELEASE`, `VICTORY_SLOT_WRITES` adiado | resolvido no `fork-ours` (e12121a6): 143 → 0 texturas nulas; na nvidia1 o launcher usa `LEVELS_ON_DEMAND=0` (nítido) | ESTADO › Cenário com albedo preto; Correção |
| Texturas chegam tarde ou faltam ao virar a câmera | o jogo libera a memória das texturas no ritmo dos frames (~6,5 min no Series S); reserva de ~2,2 GB para alvos que o 720p não cria | orçamento do Series S (ver [memoria-e-sistema.md](memoria-e-sistema.md)); `vis1` já mostrava a cela texturizada aos 300 frames | aberto (pedido do usuário desde 2026-11-26); só o usuário julga "ao virar a câmera" | ESTADO › Travadas (PENDENTE); VISUAIS › 7a |
| 6–11% dos draws descartados (`dropped N without a host pipeline`) | quase todos (~400–500/frame) são estágios do construtor de BVH, desligado de propósito | nenhuma | não é defeito | VISUAIS › 7a |
| Vidro e translúcidos mostram memória velha | um compute wave64 (pré-filtro da transmissão alfa) não traduzia em 32 lanes | `fork-vis` 3c2860e4 (`flow_resources`) | resolvido no `fork-ours` (aprovado pelo usuário). Na nvidia1 o único shader que não traduzia era outro (efeitos), resolvido pela PR #822 | VISUAIS › 7a, 7b; MELHORIAS › PRs para o que falta na imagem |
| Sombras em cascata em escada (32 lanes) | tradução aproximada em placas de 32 lanes | `fork-vis` 9409315f (porte do Belobug 4fd34fdd); na nvidia1: `WAVE_FAR_EXITS` (10a9819c), PRs #281 ou #1296 | resolvido no `fork-ours`; na nvidia1 porte descartado sem medir (tag `nv-img-descartado`) | VISUAIS › 3.1, 7b; MELHORIAS › Resultados |
| Pescoço, nuca e cabeça pretos; "vidro sobre a cabeça" | não era o vidro: a pele da cabeça faltava no G-buffer com **cache frio** (computes da cabeça pulados enquanto o pipeline estava "being made") | jogar com cache quente; `VICTORY_PIPELINE_WAIT_MS` maior na primeira rodada | mitigado (hipótese do mecanismo, não provada) | VISUAIS › 7d |
| Cabelo em bloco loiro ou "explodido" | provável cache frio (milhares de draws "being made") | cache quente | aberto | VISUAIS › 7b |
| Olhos azul-brancos brilhantes, brilho em pisos | RT roda com BVH vazia e o passe dos raios que erram escreve céu 10–30× a sala | `VICTORY_REFLECT_MISS` (d380da45 + 143988a9); na nvidia1 existe `AMBIENT_SPECULAR` | resolvido em captura (`vab3`) | VISUAIS › 7c, 7d; MELHORIAS › Já existe |
| Manchas brancas pontilhadas que piscam em chão e paredes | o gancho de reflexos pulava ~40% dos quadros (`frame::current()` não avança em fps baixo) | `VICTORY_REFLECT_MISS_EVERY` (0ab07cb2) | resolvido (`vab7`: `again_in_frame=0`) | VISUAIS › 7f, 7g |
| Rosto em pontinhos, vermelho ou preto; braços pretos | corrida: upload "from staging" gravado antes do bake da pele e executado depois, sobrescrevendo os níveis | `VICTORY_UPLOAD_AT_SUBMIT` (08143714, predicação na submissão) | parcial: sem sobrescrita na `vab8`, mas vermelho passageiro (~20 frames) na troca de plano continua (`vab9`); na nvidia1 o porte (5cb332ec) nunca disparou na cela | VISUAIS › 7f, 7g; MELHORIAS › Resultados |
| Rostos e armários pretos (bytes chegam depois do upload) | o jogo mapeia a página antes de o DirectStorage escrever; o slot não volta para a fila | `VICTORY_PAGE_WRITES=1` (scripts ligavam; `-SemPageWrites` tira) | em teste, não validado (~90% no mecanismo) | VISUAIS › 7e |
| Armários da cela com cor base preta (mesma malha: um azul, dois pretos) | albedo nasce preto no G-buffer; textura por instância/variação | testes: `-Neutro` (`VICTORY_TEXTURE_NEUTRAL`), `-Slots` com `-Captura` | aberto | VISUAIS › 7f, 7g |
| Névoa clara em interiores | volume de luz espalhada do ar sem limite | `VICTORY_AMBIENT_AIR` (bf2e5f5b); existe na nvidia1 | resolvido (casou na `vab4`) | VISUAIS › 7e; MELHORIAS › Já existe |
| Moletom estourado e disco preto no peito (loja do assalto) | provável NaN/Inf | `VICTORY_NAN_SCRUB` (e1094c5d; nvidia1 77e13a97 tinha e removeu) | não validado | VISUAIS › 7e; MELHORIAS › item 11 |
| Tela branca depois da fuga do banco (prólogo) | suspeita: exposição ou NaN no tonemap (relato do Reddit; issue #4 do Belobug numa 3060 Ti) | candidatos `NAN_SCRUB`; PRs nvidia1 #82 (`BVH_MISS` + `NAN_SCRUB`), #534 | não alcançado; nenhum fork corrigiu | ESTADO › Relatos externos; VISUAIS › 3.7; MELHORIAS › PRs para a imagem |
| Frames quase brancos entre tomadas da cutscene | desconhecida | — | não investigado | VISUAIS › 7a |
| Samplers estáticos velhos em pipelines da biblioteca | defeito igual ao nvidia1 7fa0e958 | `VICTORY_LIBRARY_SKIP_SAMPLERS` (05d0d716); custa 1.355 pipelines refeitos por rodada | resolvido; a nvidia1 tem | VISUAIS › 7c, 7d; MELHORIAS › Já existe |
| Sample normal contaminado por sampler de comparação | um slot de sampler para os dois modos | 64ec9620 (upstream 2286e03 / nvidia1 26a801e2) | resolvido; a nvidia1 tem | VISUAIS › 7c Lote B, 7d |
| Manchas escuras 16×16 na água (32 lanes) | listas de tiles da luz da água | fxceless cd935520 `WATER_TILE_SLOTS` (porte 85bfbe6d); PRs nvidia1 #221, #742 | porte descartado sem medir (tag `nv-img-descartado`) | MELHORIAS › item 12; Resultados |
| Plantas roxas | sem a estrutura de RT | nvidia1 0721b910; PR #82 | corrigido no upstream depois de d4b5d517 | MELHORIAS › nvidia1/main medida |
| Texturas verdes ou pretas em placas de 8 GB | — | nvidia1 c9c53541 | corrigido no upstream | MELHORIAS › nvidia1/main medida |
| Palmeiras e árvores somem na cutscene do barco com `PORT_CONSTANTS=1` | o lote de clamp lê os argumentos indiretos antes dos passes de culling que os escrevem | 0fb10e73 (clamp sozinho) custa +7 ms | descartado com o porte 1 | MELHORIAS › Diagnóstico 3 |
| Rastro (ghosting) em contornos | FSR acumulando a ~7–10 fps | — | diminui com fps | VISUAIS › 2 |
| Mundo escuro nos primeiros minutos | cache de pipelines frio, pipelines "em construção" | aquecer o cache | conhecido | ESTADO › Receita; O que aprendemos |
| Perfil Series S preto | sem upscaler | FSR/DLSS ligado | conhecido | ESTADO › Receita |
| Cutscenes a 0–2 fps nas trocas de cena | streaming (texturas ~265 ms + disco), não pipelines | — | conhecido | VISUAIS › 7e |
| Distorção de calor, desfragmentação de decalques | — | nenhuma PR corrige (a #490, fechada, deixa a distorção de fora) | aberto | MELHORIAS › PRs para a imagem |

## Como validar imagem

- Captura no mesmo ponto do jogo; o usuário valida jogando (HUD, menus, rastro do FSR só ele julga) (VISUAIS › 6).
- O frame em que o mundo começa varia (2.122–6.206): nunca comparar por número absoluto de frame; usar `VICTORY_CAPTURE_WORLD=1` com `VICTORY_CAPTURE_WORLD_ALSO=...` (ESTADO › Cenário com albedo preto; VISUAIS › 4.2). Comandos em [../receitas.md](../receitas.md).
- Mudanças no tradutor (`crates/victory-shader`) refazem o cache de shaders: juntar todas numa reconstrução, com diretório de cache separado (VISUAIS › 5).
