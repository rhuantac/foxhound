# Memória (RAM, VRAM) e sistema

Fontes: [ESTADO](../arquivo/ESTADO-2026-12-01.md), [MELHORIAS](../arquivo/MELHORIAS-NV.md), [SUBMIT](../arquivo/submit-proto.md), [DESC](../arquivo/desc-proto.md), [VISUAIS](../arquivo/ACHADOS-VISUAIS.md), [replay-base.txt](../arquivo/replay-base.txt). Onde diz "upstream 5fabb46e", foi lido no código deste fork em 2026-12-01.

## Seção única de memória e o lock do kernel (`MiRebuildLargePages`)

- **Causa das travadas de carregamento [V, ETW do kernel, 235 s]:** a memória do jogo era UMA seção de 6,1 GiB com dezenas de milhares de views de 64 KiB. O reconstrutor de páginas grandes do Windows (`nt!MiRebuildLargePages` → `MiTrimSection` → `MiViewMayContainPage`, thread de trabalho do processo System) segura o lock da seção enquanto confere TODAS as views (~2,4 ms por página movida), e todo `NtMapViewOfSectionEx`/`NtUnmapViewOfSectionEx` precisa desse lock exclusivo: 55.625 chamadas esperaram ≥1 ms, 140 s no rastreio. Não reproduzia fora do jogo e variava 2× entre rodadas (ESTADO › Travadas de carregamento).
- **Correção (`perf-pool`, `VICTORY_POOL_SECTION_KB`, padrão 2048; `0` = seção única; `ab` = metade de cada):** ~3.100 seções de 2 MiB. Chamadas ≥1 ms: 0,04–0,06% nas pequenas contra 3,9–7,6% na grande. Tempo em mapear/desmapear ~495 → 11 s por rodada; frames >1 s 141 → 54 s; mundo aos ~107 s (antes 150–200 s). O usuário confirmou a melhora.
- **Descartado (não revisitar):** disputa de disco (`perf-stream`), número de syscalls (`VICTORY_REMAP_LEAN`), falta de RAM (`perf-ram`), working set, prioridade/afinidade, desmontagem de tabela de páginas, nossos locks e proteções.
- **Na base nvidia1:** a `nv-ours` ainda criava a seção de 6,1 GiB; o porte ficou em baixa prioridade porque ajuda travadas e carregamento, não fps (MELHORIAS › Baixa prioridade). `POOL_SECTION_KB` não existe no upstream 5fabb46e. Medir travadas no fork novo antes de portar.
- Sobram ~54–72 s de frames >1 s por rodada, origem não investigada (ESTADO › segunda rodada).

## Cache de shaders do driver NVIDIA (`.nvph`)

- **`fork-ours` (2026-11-26):** o arquivo `.nvph` de 8 GB em `%LOCALAPPDATA%\NVIDIA\DXCache` ocupava 7,9 GB do processo; com o trim, jogo 22–24 GB → ~16 GB e RAM disponível ≥8,6 GB (ESTADO › Travadas).
- **nvidia1 (2026-11-27):** o build deles também mapeia o `.nvph`, então 16 GB, ~9,5 GB residentes; o PC chegava a 213–242 MB livres (ESTADO › Situação atual, memória).
- **Correção (nossa):** `crates/victory-gpu/src/ram.rs`: linha de memória a cada 10 s (`VICTORY_RAM_LINE`) e trim das páginas do `.nvph` (`VICTORY_DRIVER_CACHE_TRIM`, abaixo de `VICTORY_DRIVER_CACHE_TRIM_BELOW_MB`=8192), ligados por padrão. Commits: 87603c5d, e308705a, 99cb068b (`fork-ours`) → 6d8bcfbe → c9e60fdc → **fc9f6b53** (`nv-ours`).
- **Medido (Series S, DLSS + FSR 3):** 5,8 → 14,2 GB livres em 10 s; RAM livre mínima 242 → 1.470 MB, típica ~3,4 GB. Falta uma rodada longa (15+ min).
- **Alternativa:** apagar o `.nvph` resolve também, ao custo de o driver recompilar os shaders. O `DXCache` foi apagado na limpeza de 2026-11-29 (ESTADO › Situação atual).
- **No foxhound (base desde 2026-12-01):** não existe; o fork VIctory-NVIDIA abandonado também não tinha (fc9f6b53 conflitava em `xmem.rs`). Na 1ª rodada do foxhound a RAM livre não caiu abaixo de 4,3 GB, então o trim pode nem ser necessário; medir em sessão longa antes de portar. Ver [../codigo-arquivado.md](../codigo-arquivado.md).

## RAM livre observada

**Vazamento no upstream 5fabb46e (2026-12-01):** memória comprometida do processo cresce ~38,7 MB/s, linear, com cache quente e sem pipelines sendo montados: 52,4 GB de pico em 15 min de cela, ~12,9 GB residentes, RAM livre mínima 178 MB ([estado.md](../estado.md) › Primeiras rodadas no fork). Na `nv-ours` o crescimento médio era ~3 MB/s (22,4 GB em ~100 min).

| Situação | RAM livre do PC | Fonte |
|---|---|---|
| upstream 5fabb46e, sem DLSS/FSR, 15 min de cela | 97–178 MB | estado.md › Primeiras rodadas no fork |
| nvidia1, DLSS + FSR 3, sem trim | 213–242 MB | ESTADO › Situação atual |
| MFG Unlocker com o navegador aberto | 256 MB | MELHORIAS › MFG Unlocker |
| `PORT_CONSTANTS=1`, primeiros 3 min | mínimo 609 MB | MELHORIAS › Achado da noite |
| rodadas `SUBMIT_LEAN` ligado e desligado | 118–200 MB | SUBMIT › Rodadas separadas |
| rodadas do orçamento de VRAM | 5,9 GB (com porte) contra 2,2 GB | MELHORIAS › Resultados, item 4 |
| replay de um frame | 5.921 MB de RAM do PC usados pelo processo | replay-base.txt (notas finais) |

**Falta de memória (`E_OUTOFMEMORY`), `fork-ours`:** texturas de material acumulando e a biblioteca de pipelines (1,2 GB) serializada na RAM (ESTADO › O que aprendemos).

## VRAM

- **Orçamento da 3060 Ti:** ~7.082–7.108 MB (replay-base.txt: "budget 7082 MB"; SUBMIT › Achado: 7.394 MB em uso de 7.108). No replay da cela: 6.591 MB usados.
- **`fork-ours`:** placa no teto (~6,8 de 7,1 GB); render targets ~2,8 GB; `VICTORY_DISPLAY_MODE=1920x1080` não encolhe os alvos (~3,1 GB) (ESTADO › Cenário com albedo preto). A regra "recusar quando cheio" causou o albedo preto (ARQ › item 1).
- **Series S no `fork-ours`:** render targets ~1,4 GB, ~3,7 GB livres (ESTADO › Meta de 30 fps). A conta de espaço reservava ~2,2 GB para alvos e buffers que o 720p não cria. Com `VICTORY_CARD_ROOM_FOR_TARGETS_MB=1400 VICTORY_CARD_ROOM_FOR_BUFFERS=0 VICTORY_TEXTURE_ROOM_PERCENT=94`: recusas 375 → 0, cópias refeitas 19,2 mil → 13,8 mil. Virou código em `VICTORY_SERIES_S_BUDGET` (1c984378, `vis-a`; targets 3072 → 1400, 90 → 94%, buffers off) (VISUAIS › 7c, 7d).
- **nvidia1:** reserva 3.072 MB para render targets no Series S; DLSS e FSR 3 criam alvos próprios, então medir antes de baixar (MELHORIAS › item 14). Na rodada do rebase a VRAM ficou ~1,5 GB abaixo do orçamento por 17 min; o problema que o orçamento do fxceless resolve (0,8–1,0 GB acima, frames 90 → 160 ms em partidas longas) não apareceu na cela (MELHORIAS › Resultados). MFG 3x: de ~1,2 para ~0,65 GB abaixo do orçamento (+~550 MB). `nv-main` 41adb551: avisos de placa sem espaço para texturas novas, ~250 draws descartados por quadro (ESTADO › Situação atual).
- **`slot_evict` com a placa acima da linha** (7.394 de 7.108 MB, sempre nesta máquina): olha 1 milhão de slots por segundo e solta 0 de 51,8 mil texturas "ociosas" (SUBMIT › Achado).
- **Heap de views:** a NVIDIA limita a 1.000.000 de views; o heap do jogo tem 1.245.184 slots; o host espelha 737.855 (1.000.000 − 262.144 dinâmicos); 507.329 ficam além (DESC › Fase 1).

### Janelas e buffers na placa (padrões do upstream 5fabb46e)

- `VICTORY_CARD_WINDOWS_MB` (memória do alocador do jogo copiada para a placa): padrão pelo orçamento: **nenhum abaixo de 8 GiB**, 9% (até 1.024 MB) a partir de 8 GiB, 2.560 acima de 12 GiB, 5.120 a partir de 20 GiB (`crates/victory-gpu/src/shadow.rs` `default_window_card_mb`; README, tabela de `VICTORY_*`). Com orçamento de ~7,1 GB, **a 3060 Ti cai em 0** [I: pela conta, não visto em log].
- `VICTORY_CARD_BUFFERS_MB`: até 12 GiB de orçamento, 18% dele entre 512 e 2.048 MB (`shadow.rs` `default_card_limits_mb`); para ~7,1 GB dá ~1.278 MB [I: conta].
- victory-linux-nvidia (RTX 5070 12 GB): `VICTORY_CARD_BUFFERS_MB=1536` + `VICTORY_CARD_WINDOWS_MB=1024` levaram 110–120 → 58 ms segundo o autor; pedem placa de 10–14 GB (ESTADO › Outros forks, 2026-12-01). Nunca testado na 3060 Ti.

## Quedas, TDR e travamentos

| Evento | Causa | Correção | Fonte |
|---|---|---|---|
| Queda na inicialização (`0xc0000005`, escrita em 0x0, `+0x2215c35`), ~35–40 s depois de abrir, 2 de 3 partidas na nvidia1 | watchdog do jogo: 30 batidas de 1 s sem a thread principal avançar; inicialização lenta (as que caem levam 31,6–33,7 s até a queda; as boas 5,3–17,3 s; a primeira depois de uma pausa cai) | `VICTORY_NO_WATCHDOG=1` (nosso d37f819 no `fork-ours`; `nv-up` 20d668fd); nunca apareceu nas 111 rodadas do `fork-ours` | ESTADO › Situação atual; MELHORIAS › item 1 |
| Queda em `+0x23cf683` durante captura (parada de 85 s) | o mesmo watchdog, pelo manipulador | idem | MELHORIAS › Diagnóstico 2 |
| No upstream 5fabb46e | não há `NO_WATCHDOG`; há limite de espera por pipelines de compute na primeira rodada (`VICTORY_PIPELINE_COMPUTE_WAIT_MS`, 3000; `pipeline/make.rs` cita a mesma queda) | — | código do upstream |
| Travou na inicialização 6 s depois de abrir, sem log | não identificada (mesmo ponto da queda conhecida) | morto à mão | SUBMIT › Incidente |
| Placa removida `0x887A0006` aos 3,3 min | primeira versão do `ADDR_CONSTANTS` (refresh em blocos de 64 KiB sobre escritas em voo) [I] | b68ecc6d: 38 min sem erro | ADDR › Diário |
| `DEVICE_HUNG` em 2 de 3 rodadas (`fork-tex`) num draw indireto de malha que pega texturas por índice | suspeita: escritas de slot do heap com comandos em voo | `VICTORY_SLOT_WRITES` adiado; controle `=now` | ESTADO › Correção do albedo preto |
| TDR com ray tracing | travessia de BVH lendo a memória do jogo pela PCIe | RT desligado; 64 shaders de BVH numa lista de pulos (base `test-main`) | ESTADO › O que aprendemos |
| Pool INSTANCE_LIST cheio (45.000) em ~11 min → `int3` em `+0x5149aec` | relógio da cutscene segue o áudio com o mundo a 0,5–3 fps | `VICTORY_SCENE_FRAME_CLOCK=4` ou `auto` (pool ~20 mil; 26,5 mil em 22 min com `auto`). Não existe no upstream 5fabb46e; as notas não registram o estouro na base nvidia1 | ESTADO › Receita; segunda rodada |
| Jogo trava na seleção de conta depois de queda de GPU | — | reiniciar o PC | ESTADO › Regras |
| "Controle desconectado" | o jogo pareava com o pad substituto do teclado | e2f7a83 (um gamepad só, `fork-ours`) | ESTADO › Nossos commits; O que aprendemos |
| Fila parada 6,5 h | `cargo test` travado (teste do `PORT_GUARD`) e `run-nv` esperando não haver cargo | rodar testes com `timeout` e filas com limite de espera | MELHORIAS › Nota de operação |

**Taxa de queda na inicialização:** 2 de 3 partidas (2026-11-27); nas 11 partidas analisadas em 2026-11-28, a primeira depois de uma pausa cai e a seguinte funciona. Com `NO_WATCHDOG`, uma partida sem queda (as duas anteriores sem ele caíram) (MELHORIAS › item 1; Diagnóstico 2). `run-nv.ps1` tenta de novo até 3 vezes.

## Testes instáveis conhecidos

`watch::tests::faults_that_take_no_lock_tell_the_same` (nvidia1, 1 em 4 rodadas completas) (SUBMIT › Testes). Da base antiga: `indirect::tests::warp_budget_saturates...`, `inplace::warp_a_title_buffer_in_place...`, `frame::tests::waits_end_on_ticks...`, `tests/fidelityfx.rs` (um pixel), `profile::tests::stacks_that_mean_nothing...` (violação de acesso na suíte em série com diagnóstico); o binário de testes às vezes morre em testes WARP (ESTADO › Meta de 30 fps; terceira rodada; Correção do albedo preto; VISUAIS › 6).
