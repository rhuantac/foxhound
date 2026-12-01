# Desempenho: tudo o que foi medido

Antes de propor uma otimização, procure aqui: muita coisa já foi medida e descartada.
Critério combinado com o usuário: **mesclar só com ≥5% de tempo de frame a menos em cena comparável** (mesmo número de draws), repetido nas fases do A/B ou nas janelas de 3 min. Sem ganho: documentar aqui e descartar o código (MELHORIAS › Resultados).

Fontes: [ESTADO](../arquivo/ESTADO-2026-12-01.md), [MELHORIAS](../arquivo/MELHORIAS-NV.md), [ADDR](../arquivo/addr-proto.md), [DESC](../arquivo/desc-proto.md), [SUBMIT](../arquivo/submit-proto.md), [ARQ](../arquivo/ARQUITETURA.md). Bases: `fork-ours` (fxceless + nossos commits, até 2026-11-27; números de 100–350 ms) e `nv-ours` (nvidia1, desde 2026-11-27; números de 70–90 ms). Não compare números entre as duas.

## O que deu certo

- **Trocar de base para o foxhound** (2026-12-01): cela, Series S, diag, sem DLSS/FSR, 15 min; foxhound 94c3c5f3 com **cache frio** 71 ms e 16 ms por 1.000 draws, contra 129 ms / 29 do VIctory-NVIDIA 5fabb46e com cache quente (−45%) e 89 ms / 20 da `nv-ours` com DLSS performance + FSR 3 (−20%). Memória privada estável em ~20 GB (pico 20,1 GB) contra 52,4 GB vazando no 5fabb46e. Rodada quente: **73 ms**, 16 ms por 1.000 draws, 21 GB estáveis ([estado.md](../estado.md) › Base = foxhound).
- **Trocar de base** (`fork-ours` → nvidia1): Series S ~119–150 → 89 ms; texturas por índice 9,6–16,5 GB/min → 256 MB/min (ESTADO › Antes de investir).
- **`nv-both` = `ADDR_CONSTANTS` + `SUBMIT_LEAN`:** 70 ms contra 76 na mesma hora (−8%) e 80–81 mais cedo (−12%); só na cela, **não mesclado** (MELHORIAS › ADDR_CONSTANTS + SUBMIT_LEAN).
- **`ADDR_CONSTANTS` sozinho:** 80 → 73 ms (−8 a −9%), fills 9.850 → 227 por frame (ADDR › Resumo).
- **`perf-int`** (gravação de comandos e cortes): −22,4 ms (±1,2), ~20–25% no `fork-ours` (ESTADO › segunda rodada).
- **`perf-submit`** (conjunto do dia): −19,3 ms (±2,5), ~116 → 97 ms (ESTADO › terceira rodada).
- **Protótipos de rastreio e espelho** (seis switches): 268 → 224 ms (ESTADO › Protótipos).
- **Seções de 2 MiB** (`perf-pool`): tempo em mapear/desmapear ~495 → 11 s por rodada, frames >1 s 141 → 54 s (ESTADO › Travadas).
- **Rebase em nvidia1 8fc22547:** 76–84 ms estáveis por 17 min, sem travadas (MELHORIAS › Resultados).
- **Frames apresentados:** DLSS 3x pelo MFG Unlocker ~29–30 fps na tela, FSR 3 2x ~25 (frame real igual) (MELHORIAS › MFG Unlocker).

## O que não deu certo

- **Upstream 5fabb46e (2026-11-30) nesta máquina:** 129 ms na cela, 29 ms por 1.000 draws, contra 89 ms / 20 da `nv-ours`; e vaza ~38,7 MB/s de memória comprometida ([estado.md](../estado.md) › Primeiras rodadas no fork). Causa ainda não achada; fork abandonado no mesmo dia (troca para o foxhound, acima).
- **Otimizar a tradução das listas:** +53 ms de CPU nas `victory-list` = +1,0 ms de frame; teto de qualquer desenho da hipótese 4 ~2% (DESC › Resumo).
- **Tirar os guards:** `GUARD_HOT=200` +36,9 ms; com comparação (`SEND_CHANGED`) +18,1 ms (SUBMIT › Sensibilidade 1 e 3).
- **nvidia1 mais nova:** d4b5d517 = 80 ms, igual à `nv-ours`; os switches novos da thread de envio 79 ms (MELHORIAS › nvidia1/main medida).
- **PRs pequenas da nvidia1:** #145 ×0,997, #1038 nada; #1094 ~−3%, #1094+#127 ~−4% (MELHORIAS › Resultados).
- **Orçamento de VRAM do fxceless:** −3,5% (MELHORIAS › Resultados, item 4).
- **Write watch só nas páginas avisadas** (`known.rs`): ×0,998 / ×1,016 (MELHORIAS › Resultados, item 5).
- **Portes 5 e 6 do Belobug/coolfox:** `PORT_CBV` não faz nada nesta árvore; `PORT_GUARD` ×0,983 e um teste travado 6,5 h (MELHORIAS › Resultados).
- **`SUBMIT_OWN_CORE`:** −2,3 ms de mediana, mas tradução +33 ms e p90 +5 (SUBMIT › A/B 5).
- **Envio assíncrono** (`ASYNC_SUBMIT` + `ASYNC_PRESENT`): sem ganho ou pior (+3,7 ms) (ESTADO › Medições 2026-11-25; terceira rodada).
- **Reformas de risco médio no `fork-ours`:** `perf-bind` 146 e `perf-views` 155 contra 150 (ESTADO › Meta de 30 fps).
- **Vice-Tay:** ~120 ms contra 74–78 da `nv-ours` (ESTADO › Antes de investir).

## Catálogo

Veredito: **mesclado** (entrou na base da época), **descartado**, **pendente** (código pronto, decisão ou validação faltando), **não medido**, **diagnóstico** (ferramenta de medida, não otimização). Cena da `nv-ours`: cela, Series S + DLSS quality + FSR 3, salvo indicação.

### Base `nv-ours` (nvidia1), 2026-11-27 a 2026-12-01

| Mudança | Origem | Medido | Veredito | Fonte |
|---|---|---|---|---|
| Trocar de base para nvidia1 64d4931b | fork trustno1-coder/VIctory-NVIDIA | Series S quente 89 ms contra ~119–150 do `fork-ours`; texturas por índice 256 MB/min contra 9,6–16,5 GB/min; ~3 GB enviados contra ~43 GB | mesclado (adotada como base) | ESTADO › Antes de investir; Situação atual |
| `VICTORY_LEVELS_ON_DEMAND=0` (launcher deles) | nvidia1 | níveis de mip todos de uma vez: textura nítida | mesclado (padrão do launcher) | ESTADO › Situação atual |
| Rebase em nvidia1 8fc22547 (inclui `VICTORY_TEARING`, "~2 fps a mais" segundo eles) | nvidia1 | 76–84 ms estável por 17 min; 17,5 ms por 1.000 draws; VRAM ~1,5 GB abaixo do orçamento | mesclado (tag `nv-ours-antes-rebase-8fc2`) | MELHORIAS › Resultados |
| `FAULT_UNLOCKED`, `GUARD_HOT` (A/B) | já na base | sem diferença acima do ruído (só 3 voltas) | descartado (seguem desligados) | MELHORIAS › Resultados |
| Orçamento de VRAM (`POOL_GATE`/`POOL_FULLEST`, porte 56a4053d) | fxceless 2eade68c | −3,5% (medianas 79/75/77/75/75/74 contra 84/77/80/80/78/76); placa nunca passou do orçamento nesta cena | descartado (<5%) | MELHORIAS › Resultados, item 4 |
| Write watch só nas páginas avisadas (`KNOWN_CLEAN`/`STALE_KNOWN`, 42377045) | nosso `known.rs` f73aa214 | ×0,998 / ×1,016 por draw; volume conferido 2,76 → 0,07 GB/frame, fora do caminho crítico | descartado | MELHORIAS › Resultados, item 5 |
| Lock da fila de texturas | ideia nossa | 340–970 ms de espera a cada 5 s, mas a thread de envio não espera nele: ~6–11 ms de CPU, 0 de frame | não feito | MELHORIAS › Resultados, item 7 |
| `UPLOAD_AT_SUBMIT` (5cb332ec), `TEXTURE_RETRY` (3e97f7fd), `PIPELINE_COMPUTE_WAIT` (51143a49) | nossos, do `fork-ours`/coolfox | ×0,984 a ×1,014 (ruído); os contadores nunca dispararam em 15 min | descartado | MELHORIAS › Resultados |
| `PORT_GUARD` (db6f400b) | Belobug | ×0,983 (−1,4 ms); teste com o porte travou 6,5 h | descartado (tag `nv-ports-descartado`) | MELHORIAS › Resultados |
| `PORT_CBV` (3e86ac8f), `PORT_CBV_PLACE` | Belobug/coolfox | 0 constant buffers no lugar nesta árvore; ×0,997 | descartado | MELHORIAS › Resultados |
| `PORT_CONSTANTS_ORDER` (0fb10e73) | coolfox | +10,9% por draw (+7,1 ms) | descartado | MELHORIAS › Resultados |
| `VICTORY_PORT_CONSTANTS=1` (porte 1, já na base, F1 → CONSTANTS HEAP IN PLACE) | Belobug/coolfox | 66,9 contra 74–77 ms (−10%); 185 MB no lugar, ~9 mil cópias/frame a menos; vegetação some na cutscene do barco no fork de origem | descartado pelo usuário ("não gosto dela", 2026-11-28); não propor de novo | MELHORIAS › Achado da noite; Hipóteses estruturais |
| Leva de imagem `WAVE_FAR_EXITS`, `NAN_SCRUB`, `WATER_TILE_SLOTS` | nossos/fxceless | não medível na cela | descartado (tag `nv-img-descartado`) | MELHORIAS › Resultados |
| PR #145 (AVX2 nas comparações, `VICTORY_AVX_RUNS`) | nvidia1 | ×0,997 (+0,0 ms) | descartado (tag `nv-prs-descartado`) | MELHORIAS › Medido em 2026-11-28 (tarde) |
| PR #1038 (buffer de rascunho de 21 MB vigiado) | nvidia1 | 79–81 ms, igual à base | descartado (tag `nv-prs-descartado`) | idem |
| PR #1094 (refresh sem lock) | nvidia1 | 77/78/77/78 contra 79/81/80/80: ~−3% | descartado (tag `nv-prs2-descartado`); juntar se outras PRs também derem 2–4% | MELHORIAS › #1094 e #127 |
| PR #1094 + #127 (`VICTORY_ASK_FIRST=1`) | nvidia1 | 75/78/76/77: ~−4% | descartado (tag `nv-prs2-descartado`) | idem |
| PRs #1066 (`SUBMIT_SPLIT`, +3–4% segundo o autor), #697, #1184 (`LAZY_LAND`, +7% sobre #1038 segundo o autor), #1157 | nvidia1 | — | não medido | MELHORIAS › PRs do caminho crítico |
| PRs puladas: #1134, #1133, #1137, #1202, #1193, #501, #1062, fxceless #1496, #1468, #1503, #1481/#1482, Marvisak #3754 | vários | — | não medido (motivo de cada uma na fonte) | MELHORIAS › Pular |
| PR #822 (único shader que não traduzia passa a traduzir) | nvidia1 | cidade 64–136 ms com 2.000–8.000 draws (não comparável); sem queda | mesclado (compatibilidade; tag `nv-ours-antes-822`) | MELHORIAS › #822 testada |
| DLSS quality + FSR 3 2x | nvidia1 + SDKs NVIDIA/AMD | frame real 79 ms, igual a sem DLSS (CPU ~61 ms de preparo); ~20–25 fps na tela | em uso | ESTADO › Situação atual |
| DLSS 3x pelo MFG Unlocker v1.7.2 | mod de terceiros | 3,0 frames gerados por real; ~29–30 fps na tela; real ~78–80 ms; +~550 MB VRAM | em uso (opcional) | MELHORIAS › MFG Unlocker |
| Hipótese 1 só constantes, `VICTORY_ADDR_CONSTANTS=1` (37337a7b + 7a34716e) | nosso, `nv-addr`/`nv-both` | 80 → 73 ms (−8,8%); 18 → 16 ms por 1.000 draws; thread de envio 77,5 → 70,5 ms; tradução igual (428 ms) | pendente (só a cela; refaz o cache de shaders) | ADDR › Resumo; MELHORIAS › Protótipo da hipótese 1 |
| Primeira versão do `ADDR_CONSTANTS` (091fc7b4, refresh em blocos de 64 KiB) | nosso | placa removida aos 3,3 min (`0x887A0006`) | descartado (corrigido na b68ecc6d) | ADDR › Diário 17:33 |
| Hipótese 4, `VICTORY_DESC_VALUES=1` (9ae30059) | nosso, `nv-desc` | −0,6 ms pareado (−0,8%); rodada separada 75 contra 73 | descartado (encerrada) | DESC › Resumo |
| Desenhos da hipótese 4: remapear slots, índices no shader, cache de tabela por conteúdo (acerto 26%), cache de view por registro | nosso | só no papel; nenhum remove a maioria das 6,8 mil tabelas refeitas com <2.500 linhas | descartado | DESC › Desenhos comparados |
| `VICTORY_DESC_LOAD` (carga artificial nas listas) | diagnóstico nosso | +53 ms de tradução = +1,0 ms de frame, 0 na thread de envio | diagnóstico | DESC › Quanto o tempo de frame depende |
| nvidia1/main d4b5d517 (`nv-up`) | nvidia1 | 80 ms, igual à `nv-ours` (80) | descartado (não atualizar por desempenho) | MELHORIAS › nvidia1/main medida |
| `WIDE_CHUNK=8`, `ASK_FIRST=1`, `WAIT_SPIN=200`, `PLACED_FILLS=1` (juntos) | nvidia1 | 79 ms contra 80; thread de envio 72,4 → 71,4 | descartado | MELHORIAS › nvidia1/main medida; SUBMIT › Por que os switches |
| `GUARD_HOT=200` (sensibilidade) | nvidia1 | +36,9 ms de frame (thread de envio +37,5) | descartado | SUBMIT › Sensibilidade 1 |
| `SEND_CHANGED=1` (+ `GUARD_HOT`) | nvidia1 | sozinho 84,8 ms contra 78–80; com `GUARD_HOT` +18,1 ms; 130–180 MB comparados para 3 MB subirem | descartado | SUBMIT › Sensibilidade 3 |
| `VICTORY_SUBMIT_NO_SWEEP` / `SUBMIT_LOAD` | diagnóstico nosso | sem sweep: média −2,7 ms, p90 102 → 90; carga +5,0 ms → +3,9 de frame | diagnóstico | SUBMIT › Sensibilidade 2 |
| `VICTORY_SUBMIT_LEAN=1` (+ `SUBMIT_SWEEP`, dd67c4a8) | nosso, `nv-submit` | média −2,9 ± 1,2 ms; mediana +0,5 ± 0,9; p90 −7,9; frame mais longo de cada segundo 142 → 103 ms | pendente (junto do `ADDR` em `nv-both`) | SUBMIT › A/B 5 |
| `VICTORY_SUBMIT_OWN_CORE=1` (62d5ca87) | nosso, `nv-submit` | mediana −2,3 ± 0,3 ms; tradução +33 ms; p90 +5 | descartado ("não ligar") | SUBMIT › A/B 5 |
| `LEAN` + `OWN_CORE`, rodadas separadas | nosso | 81 → 78 ms (−3,7%) | descartado como par | SUBMIT › Rodadas separadas |
| `ADDR_CONSTANTS` + `SUBMIT_LEAN` (`nv-both`) | nosso | 70 ms contra 76 da mesma hora (−8%) e 80–81 mais cedo (−12–13%); janelas 76/70/70/68 | pendente (validar exterior e cutscene; candidata a base) | MELHORIAS › ADDR_CONSTANTS + SUBMIT_LEAN |
| nvidia1/main 41adb551 (`nv-main`) | nvidia1 | 88–93 ms com ~4.500 draws, sem referência na mesma hora, cache frio do driver | não comparável | ESTADO › Situação atual |
| Fundir draws indiretos | ideia | replay: ~2 µs por draw indireto, não ~15 | descartado | MELHORIAS › Diagnóstico 2 |
| Nossos passes na placa (hash, comparação, clamp) | nosso | 1,7 ms no frame de 36,2 ms | nada a cortar | MELHORIAS › Diagnóstico 2 |
| Memória toda no lugar (`OpenExistingHeapFromAddress`) | fxceless#1387, Marvisak#3777, nvidia1#1223 | negativo nesses projetos em NVIDIA discreta: 2–3× mais lento | descartado (não medido aqui) | MELHORIAS › Derrubadas |
| Mutex de `retire_resource` | nosso, perfil | ~18 ms de thread, não de frame | não feito | MELHORIAS › Diagnóstico 1 |
| Thin LTO + `codegen-units=1` | coolfox 6d813b46 | — | não medido | MELHORIAS › item 16 |
| Views nulas copiadas de prontas | nosso 4cb9f8a8, 1d3aebbd | −6,8 ms no `fork-ours`; aqui estimado ~1–2 ms [I] | não portado | MELHORIAS › Baixa prioridade |

### Base `fork-ours`, 2026-11-25 a 2026-11-27 (números de 100–380 ms)

| Mudança | Origem | Medido | Veredito | Fonte |
|---|---|---|---|---|
| `VICTORY_D3D12_DRED=1` (ligado pelo `run-auto.ps1`) | — | custa 54–86 ms/frame: 212 contra 266; 296 contra 382 | regra: medir sem DRED | ESTADO › Medições 2026-11-25 |
| `ASYNC_SUBMIT` + `ASYNC_PRESENT` | — | 202 leve / 315 pesada, sem ganho; 766 frames longos contra 104; no `perf-all2` 167 contra 150 | descartado | ESTADO › Medições 2026-11-25; Meta de 30 fps |
| `REFRESH_ONCE` 278, `VIEW_KNOWN` 273, `MERGE_RUNS=4096` 270, `WIDE_REFRESH` 277 | — | dentro do ruído da base | descartado | ESTADO › Medições 2026-11-25 |
| `MIRROR_FAST` + `MIRROR_STRIPES` + `LOOKUP_SHARED` | nosso `perf-mirror` | 268 → 248 ms | mesclado (3a09472) | ESTADO › Protótipos |
| `ALIAS_LAZY` + `ABSENT_HELD` + `GUARD_RUNS` | nosso `perf-track` | 268 → 242 ms; os seis juntos 224 | mesclado (`GUARD_RUNS` saiu depois: sem ganho) | ESTADO › Protótipos; terceira rodada |
| `fork-next` (merge fxceless 6d20eed + LTO fino) | fxceless | 251 sem LTO / 236 com, contra 224 (não confiável) | descartado a pedido do usuário | ESTADO › Tentativa de base nova |
| `perf-hoist` (`HOIST_CLAMPS`, fxceless #1184, + `HOIST_ORDER`) | fxceless + nosso | jogo nunca rodado | descartado (apagado) | ESTADO › Tentativa de base nova |
| `CARD_HASH_WIDE`+`CARD_HASH_LEN`, `INDIRECT_GATHER`, `JOIN_PARTS`; fxceless #1188, #1138; Marvisak #2825, 3e10052c | vários | — | não medido | ESTADO › Tentativa de base nova |
| `fork-tex` (mips sob demanda, `PICKED`, `ROOM_RELEASE`, `SLOT_WRITES`) | nosso | mediana 350 ms, igual; corrige o albedo preto | mesclado (e12121a6) por imagem | ESTADO › Correção do albedo preto |
| Seções de 2 MiB (`VICTORY_POOL_SECTION_KB=2048`) | nosso `perf-pool` | mapear/desmapear ~495 → 11 s; frames >1 s 141 → 54 s; mundo aos ~107 s (antes 150–200) | mesclado (f59f4d11); não existe na base nvidia1 | ESTADO › Travadas |
| `perf-stream`, `REMAP_LEAN`, `perf-ram`, working set, prioridade/afinidade, "âncoras" | nosso | nenhum efeito nas travadas | descartado | ESTADO › Travadas |
| Portes do coolfox: view por seção nas leituras de disco, fila no submit, locks separados | coolfox | ms por pedido de disco 11,2 → 2,3 | mesclado (`perf-fix`) | ESTADO › Travadas |
| Hash na placa (`perf-hash`) | nosso | envio-e-hash ~26 → ~6 ms; comparação ~11 → 1,5 ms | mesclado (`perf-all`) | ESTADO › Meta de 30 fps |
| `FILL_SCOPED`, `COPY_PLAIN_SMALL`, `HEAP_SYNC_WIDE` (`perf-cpu`) | nosso | ~3% no Series X (217 contra 224) | mesclado (`HEAP_SYNC_WIDE` desligado depois) | ESTADO › Meta de 30 fps |
| `perf-all2` (`perf-all` + `perf-cpu2`) | nosso | 150 contra 159 ms (Series S, FSR) | mesclado (2b60d8c4) | ESTADO › Meta de 30 fps |
| `perf-desc`; `HEAP_SYNC_WIDE=0`+`HEAP_PASS_WIDE=0`; `WIDE_REFRESH=1`; `INPLACE=1`; `INPLACE=2` | nosso | 152; 154; 146 (ruído); 155; 175 (pior) | descartado | ESTADO › Meta de 30 fps |
| `perf-bind` (cache de bind por lista) | nosso | 146 contra 150; gravação 372 → 367 ms | descartado (não mesclado) | ESTADO › Meta de 30 fps |
| `perf-views` (slots nulos em grupos de 16) | nosso | 155 contra 150; sincronização ~78 → 31 ms | descartado (não mesclado) | ESTADO › Meta de 30 fps |
| `perf-acct` (`VICTORY_THREAD_ACCOUNT=1`) | nosso | processo ~955 ms de CPU por frame de ~153 | diagnóstico | ESTADO › Meta de 30 fps |
| `perf-int` = `perf-struct` + `perf-quick` + `perf-rec` + `perf-ibatch` | nosso | −22,4 ms (±1,2); `perf-rec` −22,6; `perf-quick` −7,7; `HEAP_SYNC_RUNS`+`NULL_COPIES`+`REFRESH_SKIP` −6,8 | mesclado (9e35fba7) | ESTADO › segunda rodada |
| `HEAP_SYNC_WIDE` +0,9, `HEAP_PASS_WIDE` +4,6 | nosso | pior | descartado (desligados) | ESTADO › segunda rodada |
| `STALE_SCOPED`/`STALE_KNOWN` +1,8, `TABLE_COPY` −2,2 | nosso | neutros | mesclado (ligados, inofensivos) | ESTADO › segunda rodada |
| `INDIRECT_BATCH` | nosso `perf-ibatch` | placa 67,7 → 49,7 ms (S), 105,1 → 86,5 (X); frame igual (CPU limita) | mesclado (a nvidia1 tem `INDIRECT_BATCH=2`) | ESTADO › segunda rodada; MELHORIAS › Já existe |
| `perf-cheap` (`CLOCK_SPARSE`, `SCRATCH_ALLOC`, `NOTE_QUIET`, `PLACED_MEMO`) | nosso | −4,0 (±1,4) | mesclado | ESTADO › terceira rodada |
| `KEPT_APART` | nosso | −4,5 (±1,4) | mesclado | idem |
| `SNAP_KEEP` + `MAPPED_BATCH` + `ASK_VIEWS_ONCE` | nosso | −3,0 (±1,5) | mesclado | idem |
| `BACK_OWN_VIEW` | nosso | −9,2 (±3,2) | mesclado desligado; script ligava (risco de imagem) | idem |
| `WC_NO_BACK` | nosso | −11,2 (±1,3), o melhor do dia; imagem não validada | mesclado desligado; script ligava | idem |
| `VIEW_LOCAL`, `TABLE_REUSE`, `HEAP_PASS_KNOWN`, `HEAP_SYNC_AHEAD`, `FUSE`, `GUARD_HOT` | nosso | +0,4; −0,4; +2,3; −0,7; −0,6; +1,5 | descartado (desligados) | idem |
| `LAND_AWAY`, `HEAP_READ_PLACE`+`HELPER_PRIORITY`+`WAKE_FEW` | nosso | −1,6 (±1,2) juntos | mesclado (inofensivos) | idem |
| `ASYNC_SUBMIT=ab` com `FUSE=1` | — | +3,7 (±1,4) | descartado | idem |
| Geração de frames FSR 3.1.5 (`VICTORY_FRAMEGEN=1`, `perf-fg`) | nosso | 7,7 reais → 15,4 apresentados; ~1,3 ms de placa por frame gerado | mesclado (qualidade não julgada) | idem |
| Conjunto `perf-submit` | nosso | −19,3 ms (±2,5), ~116 → 97 ms | mesclado (f490923a) | idem |
| Wave64 no fluxo console (dfded6b + 23c1f39) | nosso + upstream/Belobug | computes recusados 35 → 8; ~122 programas | mesclado (compatibilidade) | ESTADO › Wave64 |
| Clamps indiretos em lote (ccab973…, PR #120); 788ea46 (falta de slots dinâmicos de descritor); marcação de slots do "port 2"; `INDIRECT_BATCH` modo 2 | Belobug / nosso | — | não medido (ficaram como próximos passos do `fork-ours`) | ESTADO › Próximos passos sugeridos; segunda rodada (Em aberto) |
| Refrescar cópias antes do envio | nosso (agente de submissão) | ~35 ms de CPU em jogo, estimado | não feito | ESTADO › terceira rodada (Pendências) |

## Lições

- **2026-11-27: compare forks de ponta a ponta e olhe volumes, não só ms.** Passamos dias cortando 5–10 ms por opção no `fork-ours` (~150 ms) enquanto o nvidia1 fazia ~85 ms na mesma máquina; o nosso reenviava 9,6–16,5 GB/min de textura contra 256 MB/min. O número estava em toda linha de frame e nenhum resumo o mostrava (ESTADO › Antes de investir). Receita em [../receitas.md](../receitas.md).
- **O gargalo é a thread de envio, na CPU.** Ela trabalha ~70–75 ms por frame, nunca fica ociosa, e o frame responde ~1:1 ao que entra ou sai dela (+3,8 → +3,9; −4,8 → −4,7; +37,5 → +36,9). A placa fica ~54–56% ocupada e o frame capturado custa 36,2 ms nela (SUBMIT › Resumo; MELHORIAS › Diagnóstico 2). O plano cita ~64%; esse número não está no arquivo.
- **O custo é descobrir, não copiar:** só 13 MB sobem e 13 MB voltam por frame; para achá-los a camada faz ~21,7 mil refreshes sobre 16,5 GB nominais e consulta o write watch sobre 9 GB (MELHORIAS › O teto). É o argumento do [plano](../plano-renderer-nativo.md).
- **CPU fora da thread de envio quase não conta:** +53 ms nas listas = +1,0 ms de frame. Regra: antes de otimizar algo fora da thread de envio, repetir o teste de carga (`VICTORY_DESC_LOAD`/`VICTORY_SUBMIT_LOAD`) (MELHORIAS › Hipótese 4).
- **Máquina saturada:** jogo 3,4–3,5 núcleos, processo 8,8 lógicos de 12. Mover trabalho para outra thread não encurta o frame; no `fork-ours`, ~1 ms de frame por ~6 ms de CPU removidos (ESTADO › terceira rodada; SUBMIT › O outro lado).
- **Teto realista nesta CPU:** ~1,5–2× (de ~78 para ~40–50 ms), não uma ordem de grandeza; o mesmo i7-8700 com RTX 5070 Ti faz 68–72 ms (nvidia1#657). Abaixo de ~42–45 ms de thread de envio o limite passa para o jogo [I] (MELHORIAS › O teto; SUBMIT › O outro lado).
- **Leia o número certo:** os "80 ms" do `speedstat.py` são média por linha de 1 s; a mediana dos frames é ~70–75 ms. O sweep da base nova (um frame de 110–160 ms por segundo) só aparece na média e no p90 (SUBMIT › Achado).
- **Ruído entre rodadas:** até 2× no `fork-ours`; 76–81 ms com o mesmo exe na mesma noite na `nv-ours`. Efeitos de ~1–3 ms só com A/B na mesma rodada (MELHORIAS › ADDR_CONSTANTS + SUBMIT_LEAN; ESTADO › segunda rodada).
- **Custos escondidos da medição:** DRED 54–86 ms; `VICTORY_CAPTURE_WORLD` salva um frame a cada 8 no mundo (ADDR › Diário 18:12); outro agente compilando invalida a rodada (`.busy`).
- **A cela parada não mostra tudo:** defeitos de imagem e pressão de VRAM só aparecem andando, em exterior e cutscene (MELHORIAS › Resultados, leva de imagem).
