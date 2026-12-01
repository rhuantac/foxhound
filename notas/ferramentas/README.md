# Ferramentas

Scripts copiados de `C:\dev\VIctory\notas-gta6\ferramentas` em 2026-12-01. Como usar cada um no contexto: [../receitas.md](../receitas.md).
Base atual: foxhound (`C:\dev\foxhound`, desde 2026-12-01); logs em `%LOCALAPPDATA%\victory\logs\foxhound-*.log`. Os do build nvidia (fork VIctory-NVIDIA, abandonado) saem em `victory-nvidia-*.log`; `speedstat.py` lê os dois formatos.

**Cuidado com a política de assets:** vários scripts gravam logs e capturas na própria pasta do script (`$s\<Name>.log`, `$s\cap-<Name>`), que agora fica **dentro do repositório**. Logs citam hashes de shader e capturas são imagens do jogo: nunca commitar. Prefira passar uma pasta de saída fora do repositório.

## Python (leitura de logs e medidas)

| Script | O que faz | Entrada | Saída |
|---|---|---|---|
| `speedstat.py` | Resumo de uma rodada: linha WARM (ms/frame = média por linha de 1 s, ms por 1.000 draws) e VOLUMES (MB de cópias, texturas e cópia de volta por frame; texturas por índice; pico de memória privada; RAM livre mínima) | `<log> [<log> ...]` | texto |
| `fases.py` | Tempo de frame por janela de 3 min no mundo, com RAM livre e VRAM acima do orçamento | `<log> [<log> ...]` | texto |
| `ab.py` | Fases do `VICTORY_AB` (build nvidia): mediana por combinação e diferença pareada contra a fase "nenhuma" da mesma volta | `<log> [min_draws=1000]` | texto |
| `abx.py` | Como o `ab.py`, mais a conta da thread de envio por fase e o efeito de cada switch ± erro padrão; vários logs somam voltas | `<log> [<log> ...] [min_draws]` | texto |
| `abfit.py` | A/B do `fork-ours` (`VICTORY_X=ab`, linhas "now in turn") | nomes sem `.log` | texto |
| `trial.py`, `trial2.py` | Lê as linhas "trial of VICTORY_..." do A/B do `fork-ours` (FIT e PAIR no `trial2`); marca `NOISY` se houver `.busy` | nomes sem `.log` | texto |
| `band.py` | ms/frame no mundo em duas faixas fixas de draws (2.200–2.500 e 4.400–5.600), formato `fork-ours` | `<log> ...` | texto |
| `remap.py` | Frames longos: tempo parado e ms por remapeamento (travadas de carregamento, `fork-ours`) | `<log> ...` | texto |
| `syscorr.py` | Cruza `<nome>-sys.csv` do `sysmon.ps1` com as travadas de `<nome>.log` | `<nome>` | texto |
| `prof.py` | Resume o arquivo do `VICTORY_PROFILE` por função, com nomes do PDB (dbghelp do Windows Kits) | `<perfil.txt> [--threads] [--exe] [--top] [--callers] [--drop] [--seconds]` | texto |
| `proftree.py` | Árvore de chamadas do `VICTORY_PROFILE` a partir de uma função (usa o `prof.py`) | `<perfil.txt> --exe <exe> [--threads] [--root] [--depth] [--min]` | texto |
| `cyc.py` | CPU por thread do `victory.exe` em execução: `QueryThreadCycleTime` contra `GetThreadTimes` | `[segundos=30]` | texto |
| `ww.py` | Microbenchmark do `GetWriteWatch` (custo vai com a faixa ou com as páginas achadas) | — | texto |

## PowerShell (rodadas, capturas, sistema)

| Script | O que faz | Entrada | Saída |
|---|---|---|---|
| `run-fox.ps1` | **Rodada automática da base atual (foxhound):** `scripts\play-foxhound.ps1` com build diag, `-Dlss off`, `-Fps 1000` e Enter pelos menus (`VICTORY_KEYS`); cache `C:\dev\victory-cache-foxhound`; espera até 2 h pela preparação do launcher (shaders + `victory warm`), reconhece o jogo pelo ` run ` na linha de comando, tenta de novo se cair nos 2 primeiros minutos, fecha depois de `-Minutes` | `-Minutes -SeriesS -Res -Repo -CacheDir -More -Tries` | tempo de preparação e caminho do log (`foxhound-*.log`) |
| `run-nv.ps1` | **Só para o fork VIctory-NVIDIA abandonado** (`-Repo` padrão `C:\dev\VIctory-NVIDIA`, `play-nvidia.ps1`). Rodada automática do build nvidia: launcher + Enter pelos menus (`VICTORY_KEYS`), tenta de novo se cair na inicialização, fecha depois de `-Minutes` | `-Minutes -Res -Dlss -SeriesS -FrameGen -FgType -FrameGenX -Mfg -CacheDir -More -Tries -Repo` | caminho do log em `%LOCALAPPDATA%` |
| `fila-ablacao-nv.ps1` | Fila de rodadas Series S desligando grupos de opções do launcher deles, mais uma do `fork-ours` (nunca rodou) | `-Minutes` | `fila-ablacao-nv.txt` na pasta do script |
| `run-vt.ps1` | Rodada automática do fork Vice-Tay | `-Minutes -Tries -More` | log em `%LOCALAPPDATA%` |
| `run-ours.ps1` | Rodada automática do `fork-ours` usando um script de jogar | `-Name -Minutes -SeriesS` | `<Name>.log` na pasta do script |
| `run-auto.ps1` | Rodada automática genérica do `fork-ours` (DRED ligado por padrão!, capturas, lista de pulos) | `-Name -Minutes -Exe -Keys -NoCapture -CacheDir -SkipFile -LoopLimit -NoDred -ExtraArgs` | `<Name>.log` e `cap-<Name>` na pasta do script |
| `speedrun.ps1` | Rodada de tempo do `fork-ours`: sem DRED, espera a máquina ficar quieta, grava `.busy` se houver `cargo`/`rustc` | `-Name -Extra "A=1;B=2" -Minutes -Exe -ExtraArgs -SkipFile -Dred -CacheDir` | `<Name>.log`, `<Name>.busy` na pasta do script |
| `medir-xcl.ps1` | Rodada do XCL (PR #2057) com as chaves do autor | `-Name -Seconds -PressUntil -Extra -Exe -Game` | `<Name>.xcl.log`, `report.json` na pasta do script |
| `capturas.ps1` | Captura a tela inteira a cada `-Every` s enquanto o jogo roda | `-Out -Every -StartAfter` | `.jpg` em `-Out` |
| `capturas-janela.ps1` | Captura só a janela do jogo (`PrintWindow`) | `-Out -Every -StartAfter` | `.jpg` em `-Out` |
| `sysmon.ps1` | Contadores do sistema por segundo (páginas, RAM, disco, working set) | `-Out <csv> -Seconds` | CSV |

## `jogar/` (scripts de jogar das bases antigas)

| Script | Base | Estado |
|---|---|---|
| `jogar-gta6-nv.ps1` | `nv-ours` | aponta para `C:\dev\VIctory-NVIDIA\scripts\play-foxhound.ps1`, que não existe lá (o VIctory-NVIDIA tem `play-nvidia.ps1`); não serve para o foxhound (parâmetros e caminhos de SDK da nvidia); os comentários com datas descrevem a worktree antiga |
| `jogar-gta6-series-s.ps1`, `jogar-gta6.ps1`, `jogar-gta6-series-s-novo.ps1` | `fork-ours` | exe `C:\dev\VIctory-forkport` e cache `C:\dev\victory-cache-visab`, que não existem mais; servem como registro dos switches usados |
| `jogar-gta6-series-s-visual.ps1` | `vis-ab` | exe `C:\dev\VIctory-visa`, que não existe mais |

## `patches/`

Alterações nunca commitadas: `nv-diag-watchdog.rs` + `nv-diag-nao-commitado.patch.txt` (`VICTORY_NO_WATCHDOG` da `nv-diag`) e `fork-vis-nao-commitado.patch.txt` (estado de pipelines mesh). Ver [../codigo-arquivado.md](../codigo-arquivado.md).

## Caminhos fixos

**Atualizados em 2026-12-01, antes da troca para o foxhound** (só a constante; lógica intacta). Todos ainda apontam para `C:\dev\VIctory-NVIDIA`, o fork abandonado: o `prof.py` precisa de `--exe C:\dev\foxhound\target\diag\victory.exe` para perfis do foxhound.

| Script | Antes | Agora |
|---|---|---|
| `run-nv.ps1` | `C:\dev\VIctory-nv` (cabeçalho, `-Repo`, `VICTORY_STREAMLINE_DIR`, cópia do `victory-settings.txt`, `VICTORY_FIDELITYFX_DIR`); cache `C:\dev\victory-cache-nv` | `C:\dev\VIctory-NVIDIA`; `C:\dev\victory-cache` |
| `prof.py` | `--exe` padrão e comentário em `C:\dev\VIctory-nv\target\diag\victory.exe` | `C:\dev\VIctory-NVIDIA\target\diag\victory.exe` |
| `run-vt.ps1` | SDKs em `C:\dev\VIctory-nv\{amd-sdk,nvidia-sdk}` | `C:\dev\VIctory-NVIDIA\...` |
| `jogar/jogar-gta6-nv.ps1` | `C:\dev\VIctory-nv\...` (SDK, `winmm.dll`, launcher, comentários); cache `C:\dev\victory-cache-nv` | `C:\dev\VIctory-NVIDIA\...`; `C:\dev\victory-cache` |

**Ainda apontam para caminhos antigos ou inexistentes** (não são constantes simples, ou mudar exigiria decisão):

| Script | Caminho | Por que ficou |
|---|---|---|
| `jogar/jogar-gta6-nv.ps1` | `C:\dev\VIctory-NVIDIA\scripts\play-foxhound.ps1` | não existe no VIctory-NVIDIA; script da base `nv-ours`, guardado como registro. (O `run-nv.ps1` foi corrigido em 2026-12-01 para `play-nvidia.ps1` e o ` run ` na linha de comando; vale só para o fork abandonado.) |
| `jogar/jogar-gta6-series-s-visual.ps1` | `C:\dev\VIctory\notas-gta6\ferramentas\cap-jogo` e `capturar.txt` | trocar para `notas\ferramentas` poria capturas do jogo **dentro do repositório**; o exe do script (`C:\dev\VIctory-visa`) também não existe |
| `run-auto.ps1`, `speedrun.ps1` | `C:\dev\VIctory-forkport\target\diag\victory.exe`, `C:\dev\victory-cache-fork`, `C:\dev\pix\bvh-hashes.txt`, um scratchpad antigo | base `fork-ours`; nada disso existe |
| `run-ours.ps1` | `C:\dev\VIctory\jogar-gta6*.ps1` | base `fork-ours` (os scripts ainda existem em `C:\dev\VIctory`, o exe não) |
| `run-vt.ps1` | `C:\dev\VIctory-vicetay`, `C:\dev\victory-cache-vicetay` | worktree do fork Vice-Tay, apagada |
| `medir-xcl.ps1` | `C:\dev\xcl-nvidia\target\release\xcl.exe` | XCL apagado em 2026-12-01 |
| `jogar/jogar-gta6*.ps1` (`fork-ours`) | `C:\dev\VIctory-forkport`, `C:\dev\victory-cache-visab`, `C:\dev\ffx-sdk\dll` | base antiga |
| vários | `$env:GTA6_DUMP` | caminho do jogo, continua válido |
