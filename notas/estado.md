# Estado atual

Atualizado em 2026-12-01. Atualize este arquivo (e o achado correspondente em [achados/](achados/)) sempre que um resultado chegar.
Fontes: [ESTADO](arquivo/ESTADO-2026-12-01.md), [MELHORIAS](arquivo/MELHORIAS-NV.md), [SUBMIT](arquivo/submit-proto.md), [ADDR](arquivo/addr-proto.md).

## Base = foxhound (2026-12-01)

**Decisão do usuário em 2026-12-01, depois de medir:** a base passa a ser o foxhound. As notas foram copiadas como estavam para `C:\dev\foxhound`; o fork VIctory-NVIDIA fica como histórico (seção abaixo).

### Por quê: comparação na mesma cena

Cela do início, Series S, build diag, **sem DLSS e sem FSR**, 15 min de jogo, Enter automático; leitura com `speedstat.py`. [V]

| Rodada | Frame (linha WARM do `speedstat`) | Draws | ms por 1.000 draws | Volumes por frame | Memória privada | RAM livre mínima do PC |
|---|---|---|---|---|---|---|
| **foxhound 94c3c5f3, cache frio** (`run-fox.ps1`, `-Fps 1000`; `foxhound-20261201-113700.log`) | **71 ms** | 4.356 | **16** | cópias 91 MB, texturas 20 MB, volta 21,7 MB | pico 20,1 GB, estável (última 19,9 GB) | ≥4,3 GB |
| foxhound 94c3c5f3, cache quente (`foxhound-20261201-131240.log`) | **73 ms** (p25 72, p75 76) | 4.420 | **16** | cópias 92 MB, texturas 20 MB, volta 21,7 MB | 21,0 GB, estável | 3,4 GB |
| VIctory-NVIDIA 5fabb46e, cache quente (`victory-nvidia-20261201-105415.log`) | 129 ms | 4.393 | 29 | cópias 39 MB, texturas 24 MB, volta 1,0 MB | pico 52,4 GB, crescendo ~38,7 MB/s | 178 MB |
| Base antiga `nv-ours`, com DLSS performance + FSR 3 (`victory-nvidia-20261129-202413.log`) | 89 ms | 4.532 | 20 | — | 22,4 GB depois de ~100 min | — |

Mais da rodada fria do foxhound [V]: na linha WARM, preparo (`prep`) 60 ms e cópia de volta (`back`) 22 ms por frame; texturas por índice 112 MB/min no mundo; nenhuma exceção no log; 6 linhas "no room"; 1.113 pipelines sendo montados no início do mundo, 0 no fim.

- Mesmo com cache frio, o foxhound fica **45% abaixo** do fork (71 contra 129 ms) e **20% abaixo** da `nv-ours` (71 contra 89 ms, esta com DLSS/FSR ligados), com ~16 ms por 1.000 draws contra 29 e 20.
- Memória estável em ~20 GB, contra o vazamento do fork (52,4 GB em 15 min, RAM livre a 178 MB).
- Volumes diferentes: o foxhound copia mais por frame (91 contra 39 MB; volta 21,7 contra 1,0 MB) e ainda assim é mais rápido. Não investigado por quê.

### O que é o foxhound

- `readmet3xt-lab/foxhound`, GPL-3.0, 2.342 estrelas em 2026-12-01; upstream `main` 94c3c5f3 (2026-12-01). Números dos autores (não rodados aqui): 33,3 ms na Series X 1440p com DLSS Quality, Ryzen 7 7800X3D + RTX 4070 SUPER.
- Clone em `C:\dev\foxhound`; `main` = upstream + `notas/` + `.claude/`. Remotes `origin` (rhuantac/foxhound), `upstream`, `arquivo` (= `C:\dev\VIctory`), `nvidia` (= `rhuantac/VIctory-NVIDIA`). Fork no GitHub: `rhuantac/foxhound` (público, remote `origin`, criado em 2026-12-01).
- Sem `CLAUDE.md`/`AGENTS.md` próprios. Mesma política de assets (`docs/asset-policy.md`, `cargo xtask policy`; a lista de extensões permitidas inclui `.cs`). Há um `.githooks/pre-commit` versionado, mas `core.hooksPath` não está configurado neste clone (conferido em 2026-12-01).
- Launcher `scripts\play-foxhound.ps1`: antes de abrir o jogo traduz os shaders (uma vez por build e por conjunto de switches) e compila todos os pipelines que partidas anteriores pediram (`victory warm`); depois roda `victory.exe run <exe> --console <series-s|series-x> --execute`. Padrão `-Fps 0` = o limite de 30 fps do próprio jogo: para medir, `-Fps 1000`. Também há um launcher gráfico (`launcher\`, `scripts\build-launcher.ps1` → `Foxhound.exe`). Comandos em [receitas.md](receitas.md).
- Nenhum código nosso entrou. Busca de texto em `crates/`, `scripts/` e `apps/` (2026-12-01): `VICTORY_NO_WATCHDOG`, `RAM_LINE`, `DRIVER_CACHE_TRIM`, `ADDR_CONSTANTS`, `SUBMIT_LEAN`, `SUBMIT_SWEEP`, `SUBMIT_OWN_CORE`, `DESC_VALUES`, `POOL_SECTION_KB`, `SCENE_FRAME_CLOCK` não aparecem. O foxhound é outra árvore: portar o código arquivado não foi conferido ([codigo-arquivado.md](codigo-arquivado.md)).

## Fork VIctory-NVIDIA (abandonado em 2026-12-01)

Base de 2026-12-01 de manhã até a troca para o foxhound no mesmo dia. Continua em `C:\dev\VIctory-NVIDIA` (cache `C:\dev\victory-cache`) e como remote `nvidia`, só para referência.

- `C:\dev\VIctory-NVIDIA` = `rhuantac/VIctory-NVIDIA`, `main` = upstream `trustno1-coder/VIctory-NVIDIA` 5fabb46e (2026-11-30) + `notas/` + `.claude/`.
- Compilado em 2026-12-01: `target\release` (6 min 38 s) e `target\diag` (10 min), sem erro. Cache de shaders: `C:\dev\victory-cache` (25.789 shaders, 196 não traduzem; biblioteca de pipelines 113 MB).
- Nenhum código nosso entrou ainda. Conferido em 2026-12-01: `DRIVER_CACHE_TRIM`, `VICTORY_RAM_LINE`, `ADDR_CONSTANTS`, `SUBMIT_LEAN` não existem no upstream; nesta reorganização também se conferiu que `VICTORY_NO_WATCHDOG`, `SUBMIT_SWEEP`, `SUBMIT_OWN_CORE`, `DESC_VALUES`, `POOL_SECTION_KB` e `SCENE_FRAME_CLOCK` não aparecem em `crates/` nem `scripts/`. O que portar: [codigo-arquivado.md](codigo-arquivado.md).
- Mudanças do upstream que afetam os nossos scripts (ESTADO › Situação atual, 2026-12-01): o launcher agora é `scripts\play-nvidia.ps1` (não existe mais `play-foxhound.ps1`); um cache de shaders feito por outro tradutor é apagado na partida, exceto num `VICTORY_CACHE_DIR` nomeado; o porte de memória fc9f6b53 conflita em `xmem.rs`.
- `run-nv.ps1` corrigido em 2026-12-01: usa `play-nvidia.ps1`, espera o `victory.exe` com ` run ` na linha de comando, passa `-NoMenu`, aceita `-Preload`; padrão sem DLSS e sem FSR (decisão do usuário, 2026-12-01). `speedstat.py` aceita o texto novo da linha de frame ("dropped N draws or dispatches").

### Primeiras rodadas no fork (2026-12-01): upstream 5fabb46e é mais lento aqui e vaza memória

Cela do início, Series S, build diag, **sem DLSS e sem FSR**, `run-nv.ps1 -SeriesS -Minutes 15 -Preload`, 15 min de jogo cada. [V]

| Rodada | Frame (WARM, `speedstat`) | Draws | ms por 1.000 draws | Volumes por frame | Memória privada (pico) | RAM livre mínima |
|---|---|---|---|---|---|---|
| 1, cache frio (`victory-nvidia-20261201-103430.log`) | 132 ms | 4.367 | 30 | cópias 40 MB, texturas 26 MB, volta 1,1 MB | 41,8 GB | 97 MB |
| 2, cache quente (`victory-nvidia-20261201-105415.log`) | **129 ms** | 4.393 | **29** | cópias 39 MB, texturas 24 MB, volta 1,0 MB | **52,4 GB** | 178 MB |
| Base antiga `nv-ours`, mesma cela (`victory-nvidia-20261129-202413.log`, com DLSS performance + FSR 3) | 89 ms | 4.532 | 20 | — | 22,4 GB depois de ~100 min | — |

- **~45% mais lento por draw** que a `nv-ours` na mesma cela (29 contra 20 ms por 1.000 draws). DLSS/FSR na rodada antiga pesam na placa, não na thread de envio; a comparação é aproximada, mas a diferença é grande demais para vir disso.
- **Vazamento de memória comprometida:** ~38,7 MB/s (~2,3 GB/min) linear a partir do 5º minuto da rodada quente, sem pipelines sendo montados; a `nv-ours` crescia ~3 MB/s em média. Só ~12,9 GB ficam na memória física; o resto vai para o arquivo de paginação, e a RAM livre do PC cai a 97–178 MB.
- VRAM no orçamento (6,9 de ~7,0 GB) e 7,7 GB de memória do PC compartilhada com a placa na rodada quente.
- Switches que só a rodada nova tem: `VICTORY_BVH_MISS=1`, `VICTORY_NAN_SCRUB=1`, `VICTORY_SAMPLED_MARKS=1`. A antiga tinha DLSS performance, FSR 3 2x e `VICTORY_TEXTURE_ROOM_PERCENT=80`.
- Preload num cache novo só traduz shaders (207 s); os pipelines vêm da lista que a 1ª partida grava. Na 2ª: 1.330 pipelines em 262 s.

## Números de referência (base antiga `nv-ours`, a4e9893e)

`nv-ours` = nvidia1 `f4608f0c` + fc9f6b53 (memória) + 4 commits da PR #822 (ESTADO › Situação atual). Cena: a cela do início, Series S, Enter automático.

| Medida | Valor | Fonte |
|---|---|---|
| Frame, `speedstat.py` (média por linha de 1 s), Series S + DLSS quality + FSR 3 | 79–81 ms por janela de 3 min; 17,7–18,0 ms por 1.000 draws | MELHORIAS › Resultados (base `134111`) |
| Frame, mediana dos frames | ~70–75 ms (ESTADO); 78,5 ms na rodada `182346` (2ª metade) | ESTADO › Situação atual (hipótese 2); SUBMIT › Achado |
| Draws na cela | ~4.450 | MELHORIAS › Hipóteses estruturais |
| Series S, diag, sem DLSS e sem geração de frames (2026-11-27, base 64d4931b) | 82 ms de mediana no mundo; 89 ms quente em ~3.800 draws | ESTADO › Situação atual |
| Series X 4K (mesmo dia) | 156 ms; 144 ms quente em ~5.000 draws | ESTADO › Situação atual |
| DLSS quality + FSR 3 2x | frame real 79 ms (igual a sem DLSS), ~20–25 fps na tela | ESTADO › Situação atual |
| DLSS 3x pelo MFG Unlocker | ~29–30 fps na tela, frame real igual, ~550 MB a mais de VRAM | MELHORIAS › MFG Unlocker |
| Thread de envio | ~70–75 ms por frame, ocupada ~93%; o frame responde 1:1 a ela | SUBMIT › Resumo; MELHORIAS › Diagnóstico 1 |
| Placa | ~54–56% ocupada; frame capturado custa 36,2 ms na placa (replay) | MELHORIAS › Onde o frame vai; SUBMIT › O outro lado; MELHORIAS › Diagnóstico 2 |
| CPU | jogo 3,4–3,5 núcleos; processo 8,8 lógicos de 12 (6 físicos saturados) | SUBMIT › O outro lado |
| RAM livre do PC com trim do cache do driver | mínimo 242 → 1.470 MB; típica ~3,4 GB | ESTADO › Situação atual (memória) |
| Melhor protótipo (`nv-both`) | 70 ms contra 76 na mesma hora (80–81 mais cedo) | MELHORIAS › ADDR_CONSTANTS + SUBMIT_LEAN |

O plano cita "~64% ocupada, parada ~39 ms": esse número não está no arquivo; as medidas registradas são 54–56% e "34,7 ms por frame sem nada nosso na fila" (SUBMIT › Conta da thread de envio).

## Pendências abertas

| Item | Situação | Onde |
|---|---|---|
| Rodada do foxhound com cache quente (mesmas condições da fria) | **feita**: 73 ms, 16 ms por 1.000 draws, memória estável (preparação de 79 min antes dela) | acima |
| Etapa 1 do plano no foxhound: partida de referência na cela, agrupar refreshes/guards/cópias por alocação XMem, top 10 regiões, Ghidra | não começada | [plano](plano-renderer-nativo.md) › Primeiro passo |
| Questão: o log do foxhound liga cada refresh à alocação XMem, ou precisa de contador novo? | aberta | plano › Primeiro passo |
| Por que o foxhound copia mais por frame (91 contra 39 MB; volta 21,7 contra 1,0 MB) e mesmo assim é mais rápido | não investigado | acima |
| Ghidra: primeira análise do `game_scarlett_master.exe` | não começada (outra sessão; nunca durante uma rodada de medição) | [receitas.md](receitas.md) › Ghidra |
| Criar fork do foxhound no GitHub | não decidido | — |
| Portar `ADDR_CONSTANTS` + `SUBMIT_LEAN` e validar exterior, vegetação, água e cutscene | pendente (decisão do usuário; só a cela foi medida, na `nv-ours`); no foxhound não conferido se ainda faz sentido | [codigo-arquivado.md](codigo-arquivado.md) |
| `VICTORY_NO_WATCHDOG` (queda de inicialização das bases nvidia) | não existe no foxhound; a rodada fria do foxhound não teve exceção, mas 1 partida não diz se a queda sumiu | MELHORIAS › Próximo passo sugerido |
| Trim do cache do driver: rodada longa (15+ min) | nunca feita | ESTADO › Situação atual (memória) |
| ~~Corrigir `run-nv.ps1` para o launcher novo~~ | feito em 2026-12-01; script agora só do fork abandonado | seção do fork |
| Por que a base nvidia achava 51,8 mil texturas "ociosas" a cada `slot_evict` | não investigado; `VICTORY_SLOT_EVICT` não aparece no foxhound (busca de texto) | SUBMIT › Achado |
| ~~Medir o upstream 5fabb46e de ponta a ponta antes de qualquer coisa nossa~~ | feito em 2026-12-01: 129 ms, vazamento; fork abandonado | seção do fork |
| Imagem: tela branca depois da fuga do banco; rosto vermelho passageiro; armários pretos | não alcançado / aberto (base antiga) | [achados/visuais.md](achados/visuais.md) |
| Texturas que demoram ou faltam ao virar a câmera | pedido do usuário, aberto desde 2026-11-26 | ESTADO › Travadas de carregamento |

Fora da fila por decisão do usuário: `VICTORY_PORT_CONSTANTS=1` (−10%, mas some vegetação) — "não gosto dela", 2026-11-28; não propor de novo (MELHORIAS › Hipóteses estruturais).

## Defeitos conhecidos

**foxhound:** ainda não caracterizado. Na rodada fria (1 partida, 15 min): nenhuma exceção, 6 linhas "no room", memória estável. [V]

**Bases nvidia antigas (`nv-ours`, VIctory-NVIDIA)**, para conferir no foxhound quando aparecerem:

- **Queda na inicialização:** `0xc0000005` com escrita em 0x0 em `+0x2215c35` da imagem, ~35–40 s depois de abrir, em 2 de 3 partidas (Series S e Series X 1440p). É o watchdog do jogo (30 batidas de 1 s sem a thread principal avançar). Nas 11 partidas de 2026-11-28, as que caíram levaram 31,6–33,7 s entre "D3D12.X device" e a queda; as boas, 5,3–17,3 s; a primeira depois de uma pausa cai [V]. Causa da lentidão provável: driver abrindo o `.nvph` de 16 GB com disco frio [I]. Nunca apareceu nas 111 rodadas do `fork-ours` (que tinha `NO_WATCHDOG`). ESTADO › Situação atual; MELHORIAS › Lista ordenada, item 1.
- **Watchdog também derruba capturas** (`+0x23cf683`) quando a captura fica parada 85 s (MELHORIAS › Diagnóstico 2).
- **Uma vez travou na inicialização** (parado 6 s depois de abrir, logo após "D3D12.X device", sem log) (SUBMIT › Incidente).
- **`slot_evict` na base nova** olha 1 milhão de slots uma vez por segundo na thread de envio: um frame de 110–160 ms por segundo, 0 texturas soltas (SUBMIT › Achado). Contorno: `SUBMIT_LEAN` (arquivado).
- **MFG Unlocker:** a opção do F1 só carrega o mod pelo `victory play`; pelo script é preciso copiá-lo como `winmm.dll`. Numa rodada a geração caiu para 1,0x aos 6 min, com o navegador por cima (não confirmado) (MELHORIAS › MFG Unlocker).
- **RAM livre baixa:** 118–242 MB em várias rodadas (sem trim, ou com navegador aberto) (ESTADO › Situação atual; SUBMIT › Rodadas separadas).
- **Testes instáveis:** `watch::tests::faults_that_take_no_lock_tell_the_same` (1 em 4 rodadas completas) (SUBMIT › Testes). Da base antiga: ver [achados/memoria-e-sistema.md](achados/memoria-e-sistema.md).

## Histórico

Uma linha por marco, mais novo primeiro.

- **2026-12-01, rodada das 11h37 em diante:** **nova base = foxhound** (`readmet3xt-lab/foxhound` 94c3c5f3, clone `C:\dev\foxhound`; fork no GitHub `rhuantac/foxhound` (público, remote `origin`)). Rodada fria: 71 ms, 16 ms por 1.000 draws, memória estável em ~20 GB; rodada quente pendente. Notas copiadas como estavam para o clone novo; `run-fox.ps1` escrito.
- **2026-12-01, rodadas das 10h34 e 10h54:** fork VIctory-NVIDIA (upstream 5fabb46e) medido na cela: 132 ms frio, 129 ms quente, 29 ms por 1.000 draws, vazamento de ~38,7 MB/s (52,4 GB em 15 min). **Abandonado** no mesmo dia.
- **2026-12-01:** fork novo `rhuantac/VIctory-NVIDIA` (upstream 5fabb46e); notas reorganizadas em `notas/`; plano do renderer nativo; leitura de VIctory-xmem, victory-linux-nvidia, blackbebecomp e RTX-Memory-Shim (nada aplicável); pastas do XCL apagadas. Antes disso, no repositório antigo, o upstream 5fabb46e ficou na branch `nv-upstream`, sem rebase (ESTADO › Situação atual).
- **2026-11-29, 22h:** `nv-main` (nvidia1 41adb551) compilada e rodada uma vez: 88–93 ms com ~4.500 draws, comparação inválida; `run-nv.ps1` quebra com o launcher novo (ESTADO › Situação atual).
- **2026-11-29:** limpeza de disco, otimização pausada; leitura da auditoria de memória unificada da nvidia1 e do VIctory-xmem: não se aplica a NVIDIA no Windows (ESTADO › Situação atual).
- **2026-11-29, madrugada:** `nv-both` (`ADDR_CONSTANTS` + `SUBMIT_LEAN`) = 70 ms contra 76 (MELHORIAS › ADDR_CONSTANTS + SUBMIT_LEAN).
- **2026-11-28/29, noite:** hipótese 2 (thread de envio) sem alvo ≥10%; `SUBMIT_LEAN` 81 → 78 ms entre rodadas (SUBMIT › Resumo).
- **2026-11-28, noite:** nvidia1 d4b5d517 medida = 80 ms, igual à `nv-ours`; hipótese 4 encerrada (+53 ms de CPU nas listas = +1,0 ms de frame); `ADDR_CONSTANTS` 80 → 73 ms (MELHORIAS, três últimas seções).
- **2026-11-28, fim da tarde:** PR #822 mesclada na `nv-ours` (a4e9893e); perfil das threads e replay (placa 36,2 ms/frame); hipóteses estruturais (MELHORIAS › Hipóteses estruturais).
- **2026-11-28, tarde:** MFG Unlocker (3x, ~29 fps na tela); PRs #145/#1038 sem efeito, #1094/#127 −3/−4% (descartadas) (MELHORIAS › Resultados).
- **2026-11-28, meio-dia:** `nv-ours` = nvidia1 f4608f0c + fc9f6b53 (ESTADO › Situação atual).
- **2026-11-28, madrugada:** rebase em nvidia1 8fc22547 mesclado (76–84 ms estáveis por 17 min); orçamento de VRAM, `known.rs`, correções pequenas e portes 5/6 descartados; `PORT_CONSTANTS=1` dá −10% e fica fora (MELHORIAS › Resultados).
- **2026-11-28:** Vice-Tay medido (~35% mais lento que a `nv-ours`); `vis-ab` mesclado no `fork-ours` (2232acd5) (ESTADO › Antes de investir; ESTADO › nota 2026-11-28).
- **2026-11-27, noite:** **nova base = fork nvidia1** (`nv-ours`): 89 ms contra ~119–150 do `fork-ours`, texturas por índice 256 MB/min contra 9,6–16,5 GB/min; DLSS + FSR 3; porte do trim de memória (ESTADO › Situação atual; Antes de investir).
- **2026-11-27:** migração para o XCL adiada (ARQ › Migrar para o XCL?); `fork-ours` → `perf-submit` f490923a (−19,3 ms, ~116 → 97 ms) (ESTADO › terceira rodada); `vis-ab` (lotes A+B de imagem) (VISUAIS › 7d).
- **2026-11-26, noite:** `fork-ours` → `perf-int` 9e35fba7 (−20–25%, ~8,5 → ~10–10,5 fps) (ESTADO › segunda rodada).
- **2026-11-26, tarde:** travadas de carregamento resolvidas com seções de 2 MiB (`perf-pool` f59f4d11) e trim do cache do driver (ESTADO › Travadas de carregamento).
- **2026-11-26, manhã:** `fork-ours` → `perf-all2` 2b60d8c4: Series S 150 ms (ESTADO › Meta de 30 fps).
- **2026-11-26:** luz ambiente adaptativa (`fork-amb`) rejeitada; análise de arquitetura (ESTADO › fork-amb; ARQ).
- **2026-11-25, noite:** correção do albedo preto (`fork-tex`) mesclada; protótipos de velocidade 268 → 224 ms (ESTADO › Correção do albedo preto; Protótipos).
- **2026-11-25:** DRED custa 54–86 ms por frame; `fork-next` descartado (ESTADO › Medições 2026-11-25; Tentativa de base nova).
- **2026-11-23:** contexto inicial; VIctory escolhido contra XCL e Leonida (CONTEXTO).
