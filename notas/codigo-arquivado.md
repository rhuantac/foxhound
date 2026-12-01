# Código arquivado

O código nosso ficou nas branches do repositório antigo `C:\dev\VIctory`, que em `C:\dev\foxhound` é o remote `arquivo`. O fork abandonado VIctory-NVIDIA (`rhuantac/VIctory-NVIDIA`, upstream 5fabb46e) é o remote `nvidia`. Nada disso está no foxhound: busca de texto em `crates/`, `scripts/` e `apps/` em 2026-12-01 não acha `NO_WATCHDOG`, `RAM_LINE`, `DRIVER_CACHE_TRIM`, `ADDR_CONSTANTS`, `SUBMIT_LEAN`, `SUBMIT_SWEEP`, `SUBMIT_OWN_CORE`, `DESC_VALUES`, `POOL_SECTION_KB` nem `SCENE_FRAME_CLOCK` (os mesmos nomes também não estavam no 5fabb46e).

**Portar para o foxhound não foi conferido.** É outra árvore: o `main` do foxhound tem 71 commits (2026-12-01) e não se conferiu se compartilha ancestral com as branches do arquivo (as refs do `arquivo` ainda não foram buscadas neste clone). Os commits abaixo foram escritos sobre a nvidia1 e as medidas são da `nv-ours`; trate cada porte como reescrita num módulo próprio, e meça de novo no foxhound antes de qualquer decisão.
Fontes: [ESTADO](arquivo/ESTADO-2026-12-01.md), [MELHORIAS](arquivo/MELHORIAS-NV.md), [ADDR](arquivo/addr-proto.md), [DESC](arquivo/desc-proto.md), [SUBMIT](arquivo/submit-proto.md); hashes conferidos com `git log` no repositório antigo em 2026-12-01.

## Como recuperar

```powershell
cd C:\dev\foxhound
git fetch arquivo nv-both nv-ours nv-submit          # cria arquivo/<branch>
git log --oneline -5 arquivo/nv-both
git show --stat 37337a7b                               # ver antes de aplicar
git fetch nvidia main                                  # o fork abandonado (5fabb46e + notas), só para consulta

# porte numa branch própria (nunca direto na main), de preferência numa worktree de subagente:
git worktree add C:\dev\foxhound-<tema> -b <tema> main
git -C C:\dev\foxhound-<tema> cherry-pick <commit>     # provavelmente não aplica: ver acima; prefira reescrever

# tags de experimentos descartados:
git fetch arquivo tag nv-ports-descartado
```

As bases antigas estavam 1.700–2.300 commits atrás do VIctory-NVIDIA, e o foxhound é outra árvore: espere conflitos e prefira reescrever o essencial num módulo próprio a forçar o cherry-pick (regra do [plano](plano-renderer-nativo.md) › Custos e riscos: "hooks em módulos próprios para o merge ser barato").

## O que vale portar (ordem sugerida pelo que foi medido)

Avaliação feita para a base nvidia: "o upstream" nesta tabela é o VIctory-NVIDIA 5fabb46e. No foxhound nada disso foi conferido além da busca de nomes acima.

| # | O quê | Commits | Resultado medido | Vale portar? | Cuidados |
|---|---|---|---|---|---|
| 1 | `VICTORY_NO_WATCHDOG`: desarma o watchdog do jogo (build 1.0.2.1, bytes conferidos antes de remendar) | `nv-up` 20d668fd (também 9867a02c na `nv-addr`; cópia não commitada em `ferramentas/patches/nv-diag-watchdog.rs` + `nv-diag-nao-commitado.patch.txt`) | sem ele 2 de 3 partidas caem na inicialização; com ele uma partida sem queda; necessário para capturar replay | **sim**, pequeno (módulo `crates/victory-loader/src/watchdog.rs` + 3 linhas em `lib.rs` e `windows.rs`) | só build 1.0.2.1; o upstream já limita esperas de pipeline de compute (`pipeline/make.rs`), mas não desarma o watchdog |
| 2 | Linha de RAM a cada 10 s e trim do cache de shaders do driver (`VICTORY_RAM_LINE`, `VICTORY_DRIVER_CACHE_TRIM`, `_BELOW_MB`=8192), `crates/victory-gpu/src/ram.rs` | `nv-ours` fc9f6b53 | RAM livre mínima 242 → 1.470 MB; 5,8 → 14,2 GB livres em 10 s; frame não comparado | **sim** | conflita em `xmem.rs` com o upstream novo (ESTADO › Situação atual, 2026-12-01); falta rodada de 15+ min |
| 3 | `VICTORY_SUBMIT_LEAN` / `SUBMIT_SWEEP`: o olhar de 1 milhão de slots do `slot_evict` sai da thread de envio, com espera de 2/4/8/16 s quando nada é solto; diagnósticos `SUBMIT_LOAD`, `SUBMIT_NO_SWEEP` (`host/submit_diag.rs`) | `nv-submit` dd67c4a8 | média −3 a −5 ms, mediana 0, p90 −8 a −15; frame mais longo de cada segundo 142 → 103 ms | **sim, se** a base ainda tiver o soluço de 1 por segundo (conferir o frame mais longo por segundo e o p90 antes); no foxhound `VICTORY_SLOT_EVICT` não aparece (busca de texto) | uma cópia ociosa pode ficar até 16 s a mais na placa; não testado andando com VRAM sob pressão |
| 4 | `VICTORY_ADDR_CONSTANTS`: CBV de tabela lido cru por endereço num root SRV, sobre a cópia na placa do heap de 174 MB do jogo | `nv-both` 37337a7b + 7a34716e (= `nv-addr` 091fc7b4 + b68ecc6d) | 80 → 73 ms (−8,8%); com o `LEAN` 70 contra 76 | **sim, depois de validar** exterior, vegetação, água e cutscene | muda `victory-shader` → refaz o cache inteiro; a 1ª versão derrubou a placa; a leitura crua não tem fim de view; nenhum teste cobre o caminho |
| 5 | `VICTORY_DESC_VALUES`: deixa em paz tabelas só de constant buffers; diagnósticos `DESC_CENSUS`, `DESC_LOAD` | `nv-desc` 9ae30059 | −0,6 ms (ruído) | só junto do 4; o `DESC_LOAD` vale como ferramenta | — |
| 6 | `VICTORY_SUBMIT_OWN_CORE` | `nv-submit` 62d5ca87 | mediana −2,3 ms, tradução +33 ms, p90 +5 | **não** ("não ligar") | — |
| 7 | 4 commits do tradutor (local waves para wave64 de 32 KiB de LDS, PR #822 da nvidia1) | `nv-ours` 425aad6f, ef527987, 5c42724c, a4e9893e | o único shader que não traduzia passou a traduzir | **provavelmente não**: o upstream tem código de "local waves" em `victory-shader`; conferir no log do foxhound se sobra "no wave32 lowering for this wave64 program" (a mensagem existe no foxhound, em `victory-shader/src/emit/mod.rs`) | refaz o cache |

## Branches no arquivo

### Base nvidia1 (2026-11-27 a 29)

| Branch | Ponta | O que é |
|---|---|---|
| `nv-ours` | a4e9893e | base de jogar até 2026-12-01: nvidia1 f4608f0c + fc9f6b53 + os 4 do tradutor. Tags `nv-ours-antes-f4608f0c`, `nv-ours-antes-822`, `nv-ours-antes-rebase-8fc2`, `nv-ours-antes-5fabb46e` |
| `nv-diag` | a4e9893e | igual à `nv-ours`; o `NO_WATCHDOG` dela nunca foi commitado (está em `ferramentas/patches/`) |
| `nv-addr` | b68ecc6d | `nv-ours` + 9867a02c (`NO_WATCHDOG`) + 091fc7b4, b68ecc6d (`ADDR_CONSTANTS`) |
| `nv-desc` | 9ae30059 | `nv-addr` + `DESC_VALUES` e diagnósticos |
| `nv-up` | 20d668fd | nvidia1 d4b5d517 + `NO_WATCHDOG` |
| `nv-submit` | 62d5ca87 | `nv-up` + dd67c4a8 (`SUBMIT_SWEEP`/`LEAN`) + 62d5ca87 (`OWN_CORE`) |
| `nv-both` | 7a34716e | `nv-submit` + 37337a7b, 7a34716e (`ADDR_CONSTANTS`); conflitos pequenos resolvidos em `draw.rs` e `shader_cache.rs` |
| `nv-main` | 41adb551 | só nvidia1 (v2026.11.29.05), nada nosso |
| `nv-upstream` | 5fabb46e | só nvidia1 = o `main` do fork VIctory-NVIDIA (abandonado; remote `nvidia`) |

**Experimentos descartados (tags no arquivo):** `nv-ports-descartado` (0fb10e73: `PORT_CBV` 3e86ac8f, `PORT_GUARD` db6f400b, `PORT_CONSTANTS_ORDER` 0fb10e73), `nv-img-descartado` (85bfbe6d: `WAVE_FAR_EXITS` 10a9819c, `NAN_SCRUB` 9e9310f6, `WATER_TILE_SLOTS` 85bfbe6d), `nv-prs-descartado` (523f940c: PR #145 + #1038), `nv-prs2-descartado` (1334b664: PR #1094 + #127). Sem ref: 56a4053d (orçamento de VRAM do fxceless) e 42377045 (`known.rs`) só existem enquanto o reflog do repositório antigo guardar; para salvar, criar uma branch no `C:\dev\VIctory` antes de buscar (MELHORIAS › Resultados).

### Base `fork-ours` (fxceless, até 2026-11-27)

| Branch | Ponta | O que é |
|---|---|---|
| `fork-ours` | 2232acd5 | base antiga consolidada (inclui `perf-pool`, `perf-int`, `perf-submit`, `fork-tex`, `vis-ab`). Tags `fork-ours-antes-*` (perf, pool, int, submit, vis) |
| `fork-main` | 0b0074e0 | fxceless puro, para comparar |
| `fork-vis` | 3c2860e4 | vidro (3c2860e4) + cascatas (9409315f); mudança não commitada em `ferramentas/patches/fork-vis-nao-commitado.patch.txt` (estado de pipelines mesh) |
| `vis-a`, `vis-b`, `vis-ab`, `vis-air`, `vis-clob`, `vis-tail` | dda3f591, e1094c5d, 2232acd5, bf2e5f5b, 08143714, 89960565 | lotes de imagem (VISUAIS › 7d–7g) |
| `fork-tex` | 5546e8a6 | albedo preto (mesclado) |
| `fork-amb`, `fork-ambient` | ad06a549, 7f62304c | luz ambiente adaptativa (não mesclada) / constante |
| `fork-wave64` | 23c1f392 | wave64 no fluxo console |
| `perf-pool` | f59f4d11 | seções de 2 MiB (`POOL_SECTION_KB`) + relógio de cutscene `auto` + portes do coolfox + trim do driver |
| `perf-maps` | 9e098cb5 | instrumentação das travadas, não mesclada |
| `perf-int`, `perf-submit`, `perf-all2` | 9e35fba7, f490923a, 2b60d8c4 | consolidações (ver [achados/desempenho.md](achados/desempenho.md)) |
| `perf-bind`, `perf-views`, `perf-desc`, `perf-acct` | 8cbc9111, 4a63450d, ccd262fb, 830d0216 | sem ganho, não mesclados |
| outras `perf-*` | — | experimentos já consolidados ou descartados; ver `git branch` no arquivo e ESTADO |
| `keep-sync`, `keep-bisect` | b4464919, 9c5ffdc6 | commits soltos preservados |
| `test-main` | 060d5396 | base mais antiga (Marvisak + portes, ~2,3 s/frame) |

**Ideias do `fork-ours` que nem o VIctory-NVIDIA nem o foxhound têm** (nomes conferidos por busca em 2026-12-01, nos dois): `VICTORY_POOL_SECTION_KB` (travadas de carregamento), `VICTORY_SCENE_FRAME_CLOCK` (pool INSTANCE_LIST), `VICTORY_KEYS_UNTIL_WORLD` (o VIctory-NVIDIA tinha `VICTORY_KEYS_FROM=world`; o foxhound, nenhum dos dois), `VICTORY_REFLECT_MISS(_EVERY)`, `VICTORY_UPLOAD_AT_SUBMIT`, `VICTORY_CAPTURE_TRIGGER`. Só portar se o defeito aparecer no foxhound.

## Patches nunca commitados

- `ferramentas/patches/nv-diag-watchdog.rs` + `nv-diag-nao-commitado.patch.txt`: o `NO_WATCHDOG` da `nv-diag` (mesma ideia do 20d668fd). Contém o BLAKE3 curto do build e os bytes conferidos em dois offsets: assinatura de bytes, permitida pela política; não acrescentar disassembly.
- `ferramentas/patches/fork-vis-nao-commitado.patch.txt`: grava `state` em pipelines mesh (`pipeline/host.rs`), útil para diagnóstico de ops; base `fork-ours`.
