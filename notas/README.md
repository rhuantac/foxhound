# Notas: GTA VI (Xbox Series 1.0.2.1) no foxhound

Ponto de entrada da base de conhecimento. Tudo em `notas/` é nosso; o resto do repositório é o upstream.
Uso pessoal e educacional, com a cópia do jogo do próprio usuário. Nada do jogo entra no repositório ([regra nº 1](../docs/asset-policy.md)).

## O que é

- **Projeto:** rodar o build Xbox Series **1.0.2.1** do GTA VI (`game_scarlett_master.exe`) no PC com uma camada da família VIctory (compatibilidade em Rust sobre D3D12; o código x86-64 do jogo roda nativo, a GPU é traduzida). Desde 2026-12-01 a camada é o **foxhound**.
- **Repositório:** `C:\dev\foxhound`, clone de `readmet3xt-lab/foxhound` (GPL-3.0; upstream `main` 94c3c5f3, 2026-12-01). Fork no GitHub: `rhuantac/foxhound` (público, remote `origin`, criado em 2026-12-01). Remotes: `origin` (rhuantac/foxhound), `upstream` (readmet3xt-lab/foxhound), `arquivo` (= o repositório local antigo `C:\dev\VIctory`, com todas as branches antigas), `nvidia` (= `rhuantac/VIctory-NVIDIA`, o fork abandonado em 2026-12-01, só para referência).
- **Máquina:** RTX 3060 Ti 8 GB (ondas de 32 lanes, orçamento de VRAM ~7,1 GB), i7-8700 (6 núcleos / 12 threads), 32 GB de RAM, Windows 11. Fonte: [ESTADO](arquivo/ESTADO-2026-12-01.md) (cabeçalho) e [victory-contexto](arquivo/victory-contexto.md).
- **Jogo:** `$env:GTA6_DUMP` (imagem `b99f876b`), fora do repositório.

## Direção atual

**Renderer nativo por engenharia reversa da fronteira motor↔GPU:** ver [plano-renderer-nativo.md](plano-renderer-nativo.md) (2026-12-01). Trocar o rastreio genérico de memória (o custo da thread de envio) por hooks que conhecem a semântica de cada escrita do motor, em 5 etapas medidas (≥5% cada).

## Situação agora (2026-12-01)

1. **Base trocada para o foxhound em 2026-12-01, depois de medir.** Cela, Series S, build diag, sem DLSS e sem FSR, 15 min: foxhound com cache frio **71 ms** (16 ms por 1.000 draws, memória estável em ~20 GB) contra **129 ms** do fork VIctory-NVIDIA 5fabb46e com cache quente (29 ms por 1.000 draws, vazando ~38,7 MB/s) e **89 ms** da base antiga `nv-ours` (20 ms por 1.000 draws, com DLSS performance + FSR 3).
2. Rodada do foxhound com cache quente confirmou: **73 ms**, 16 ms por 1.000 draws, memória estável em ~21 GB. A preparação antes dela (compilar os ~83 mil pipelines conhecidos) levou 79 min; depois disso o cache está pronto. Detalhes em [estado.md](estado.md) › Base = foxhound.
3. Melhor resultado não mesclado de antes: `nv-both` (`ADDR_CONSTANTS` + `SUBMIT_LEAN`) **70 ms contra 76** (−8 a −12%) na `nv-ours`, só na cela; código só nas branches do arquivo, não portado nem conferido no foxhound.
4. O VIctory-NVIDIA (`C:\dev\VIctory-NVIDIA`) foi abandonado: continua no disco e como remote `nvidia`, só para referência.
5. Próximo passo: etapa 1 do [plano](plano-renderer-nativo.md) no foxhound (partida de referência na cela, agrupar custos por alocação XMem).

Detalhes em [estado.md](estado.md).

## Ordem de leitura

1. [estado.md](estado.md): onde estamos, números de referência, pendências.
2. [plano-renderer-nativo.md](plano-renderer-nativo.md): a direção.
3. [achados/desempenho.md](achados/desempenho.md): o que já foi medido (não repetir o que falhou).
4. [receitas.md](receitas.md): como compilar, jogar, rodar sem mãos e medir.
5. Conforme a tarefa: [achados/memoria-e-sistema.md](achados/memoria-e-sistema.md), [achados/visuais.md](achados/visuais.md), [achados/forks.md](achados/forks.md), [codigo-arquivado.md](codigo-arquivado.md).

Regras para agentes: [../.claude/CLAUDE.md](../.claude/CLAUDE.md).

## Mapa de `notas/`

| Arquivo | O que tem |
|---|---|
| [README.md](README.md) | Este índice. |
| [estado.md](estado.md) | Estado atual, números de referência, pendências, defeitos da base, histórico datado. |
| [plano-renderer-nativo.md](plano-renderer-nativo.md) | Plano da nova direção (5 etapas, critério ≥5%). Não reescrever aqui; é a cópia de trabalho do artefato. |
| [receitas.md](receitas.md) | Comandos: build, jogar, rodadas automáticas, A/B, capturas, ETW, replay; tabela de `VICTORY_*`. |
| [codigo-arquivado.md](codigo-arquivado.md) | Branches antigas com código nosso, resultado medido, se vale portar, comandos `git`. |
| [achados/desempenho.md](achados/desempenho.md) | Catálogo de todos os experimentos de desempenho e o veredito de cada um. |
| [achados/visuais.md](achados/visuais.md) | Defeitos de imagem: sintoma, causa, correção, estado. |
| [achados/memoria-e-sistema.md](achados/memoria-e-sistema.md) | RAM, VRAM, seções, cache do driver, quedas, TDR, falta de memória. |
| [achados/forks.md](achados/forks.md) | Forks e projetos externos avaliados, com veredito (mais novo primeiro). |
| [ferramentas/README.md](ferramentas/README.md) | Uma linha por script (entrada, saída) e quais ainda apontam para caminhos antigos. |
| `ferramentas/run-fox.ps1` | Rodada automática do foxhound (Series S, diag, `-Dlss off`, `-Fps 1000`, cache `C:\dev\victory-cache-foxhound`, espera até 2 h a preparação). É o script de medição da base atual. |
| `ferramentas/*.py`, `ferramentas/*.ps1` | Scripts de medição e rodada automática (`run-nv.ps1` é do fork VIctory-NVIDIA abandonado). |
| `ferramentas/jogar/` | Scripts de jogar das bases antigas (todos apontam para worktrees que não existem mais). |
| `ferramentas/patches/` | Alterações nunca commitadas (watchdog da `nv-diag`, estado de pipelines mesh da `fork-vis`). |
| [arquivo/README.md](arquivo/README.md) | O que é o arquivo e por que não se edita. |
| `arquivo/ESTADO-2026-12-01.md` | Estado completo antigo (2026-11-23 a 2026-12-01). Fonte principal. |
| `arquivo/MELHORIAS-NV.md` | Levantamento e resultados na base `nv-ours` (2026-11-28/29), hipóteses estruturais. |
| `arquivo/ACHADOS-VISUAIS.md` | Investigação de imagem (base `fork-ours`, 2026-11-26 a 28). |
| `arquivo/ARQUITETURA.md` | Opinião "o que mudar num projeto do zero" e a decisão de esperar o XCL. |
| `arquivo/victory-contexto.md` | Contexto inicial (2026-11-23): máquina, jogo, VIctory × XCL × Leonida. |
| `arquivo/addr-proto.md` | Diário do protótipo `VICTORY_ADDR_CONSTANTS` (hipótese 1). |
| `arquivo/desc-proto.md` | Diário da hipótese 4 (descritores como valores), encerrada. |
| `arquivo/submit-proto.md` | Diário da hipótese 2 (thread de envio), `SUBMIT_LEAN`/`OWN_CORE`. |
| `arquivo/replay-base.txt`, `replay-pace.txt`, `replay-pace-awake.txt` | Saída do `victory.exe replay` de um frame da cela (2026-11-28). |

## Convenções

- Citação de fonte: `ARQUIVO › seção`, por exemplo `ESTADO › Situação atual`. Os arquivos citados estão em [arquivo/](arquivo/). Abreviações: ESTADO = `ESTADO-2026-12-01.md`, MELHORIAS = `MELHORIAS-NV.md`, VISUAIS = `ACHADOS-VISUAIS.md`, ARQ = `ARQUITETURA.md`, CONTEXTO = `victory-contexto.md`, ADDR/DESC/SUBMIT = os `*-proto.md`.
- **[V]** medido ou lido no código/log; **[I]** inferência. Números entre rodadas separadas variam (76–81 ms com o mesmo exe na mesma noite): só A/B na mesma rodada vale para efeitos pequenos.
- Caminhos que **não existem mais** desde a limpeza de 2026-12-01: `C:\dev\VIctory-nv`, `C:\dev\VIctory-main`, `C:\dev\VIctory-nv-up`, `C:\dev\victory-cache-nv`, `C:\dev\victory-cache-main`, `C:\dev\xcl`, `C:\dev\xcl-nvidia`, e todo arquivo `*.log`, `.etl`, `.csv` citado nas notas antigas. Worktrees `C:\dev\VIctory-<nome>` e caches de teste já tinham sumido em 2026-11-26 e 2026-11-29 (ESTADO › Situação atual, limpeza de 2026-11-29). Ainda existem: `C:\dev\VIctory` (arquivo), `C:\dev\ffx-sdk`.
- Desde 2026-12-01 (troca para o foxhound): `C:\dev\VIctory-NVIDIA` e o cache dele `C:\dev\victory-cache` continuam no disco, mas são só o fork abandonado; não trabalhe neles. A base é `C:\dev\foxhound`, com cache `C:\dev\victory-cache-foxhound`; worktrees `C:\dev\foxhound-<tema>`, caches `C:\dev\victory-cache-<tema>`. Os logs do foxhound saem em `%LOCALAPPDATA%\victory\logs\foxhound-*.log` (os do fork, `victory-nvidia-*.log`).
