# Receitas

Comandos exatos para a base atual, o **foxhound** (`C:\dev\foxhound`, desde 2026-12-01). **[caminho mudou]** marca o que as notas antigas citavam com caminho que não existe mais; aqui já está o caminho novo. **[não conferido no foxhound]** = receita herdada das bases nvidia, ainda não usada no foxhound.
Fontes: [ESTADO](arquivo/ESTADO-2026-12-01.md), [MELHORIAS](arquivo/MELHORIAS-NV.md), [VISUAIS](arquivo/ACHADOS-VISUAIS.md), [SUBMIT](arquivo/submit-proto.md), [ADDR](arquivo/addr-proto.md), README, `docs/` e `scripts\play-foxhound.ps1` do upstream. Scripts: [ferramentas/README.md](ferramentas/README.md).

Constantes usadas abaixo:

```powershell
$repo  = 'C:\dev\foxhound'
$game  = "$env:GTA6_DUMP\game_scarlett_master.exe"     # pasta do dump: variável de ambiente GTA6_DUMP
$env:VICTORY_CACHE_DIR = 'C:\dev\victory-cache-foxhound'   # fora do repositório; o play-foxhound.ps1 mantém esta variável
```

O cache **nunca** pode ficar dentro de uma worktree: a camada recusa ("refusing to use ... it is inside the VIctory source tree"; o texto existe no foxhound em `crates/victory-core/src/policy.rs`) (ADDR › Diário 18:12).

**Fork antigo (VIctory-NVIDIA, abandonado em 2026-12-01):** `C:\dev\VIctory-NVIDIA`, cache `C:\dev\victory-cache`, launcher `scripts\play-nvidia.ps1` (`-Exe -SeriesS -Dlss -FrameGen -FgType -NoMenu -More`), rodada automática `notas\ferramentas\run-nv.ps1 -SeriesS -Minutes 15 -Preload` (`-Repo` padrão `C:\dev\VIctory-NVIDIA`), logs `victory-nvidia-*.log`. Mesmos comandos de build. Só para referência.

## 0. Antes de qualquer build, teste ou rodada

```powershell
Get-Process victory -ErrorAction SilentlyContinue   # se existir, espere: outro agente pode estar medindo
```

Nunca duas instâncias do jogo ao mesmo tempo (ESTADO › Rodadas automáticas).

## 1. Build

```powershell
cd C:\dev\foxhound
cargo build --release --locked -p victory                                   # target\release\victory.exe (jogar)
cargo build --locked --profile diag -p victory --features diagnostics       # target\diag\victory.exe (rodadas automáticas); ~2 min incremental aqui
```

- O build diag é obrigatório para `VICTORY_KEYS`, `VICTORY_AB`, linhas de frame, capturas e `VICTORY_RECORD`; sem ele a rodada automática fica parada no menu (ESTADO › segunda rodada; README do foxhound e `docs/replay.md`).
- Launcher gráfico (opcional): `scripts\build-launcher.ps1` → `target\launcher\Foxhound.exe` (compilador C# do .NET Framework do Windows); `-Package` também compila o `victory.exe` no perfil `dist` e monta um .zip. Não usamos para medir.
- Testes [não conferido no foxhound]: `cargo test --locked -p victory-gpu --features diagnostics` e `-p victory-shader`; rodar com limite de tempo (um teste travou 6,5 h; MELHORIAS › Nota de operação).
- Qualquer mudança em `crates/victory-shader/src` troca todas as chaves do cache de shaders, mesmo com o switch desligado (ADDR › Diário). Experimentos de tradutor: cache separado (`C:\dev\victory-cache-<tema>`).
- Não usar `VICTORY_SHADER_LOOP_LIMIT`: entra na chave do cache (ESTADO › Receita).

## 2. Arquivos de terceiros (download: pedir aprovação ao usuário)

**Decisão do usuário (2026-12-01): sem DLSS e sem FSR por enquanto, nenhum download de SDK.** A tabela abaixo é das bases nvidia; no foxhound o `play-foxhound.ps1` procura o Streamline em `VICTORY_STREAMLINE_DIR` (padrão do script: `C:\dev\sdk\streamline-sdk-v2.14.16\bin\x64`) e roda sem DLSS se não achar.

| O quê | Como (bases nvidia) | Observação |
|---|---|---|
| DLSS (NVIDIA Streamline) | `.\Get-NVIDIA-DLSS.cmd` → `nvidia-sdk\` (git-ignored) | antes era v2.14.16 em `C:\dev\VIctory-nv\nvidia-sdk` [caminho mudou] |
| FSR 3 (FidelityFX SDK **2.4.0**) | `scripts\get-amd-fsr.ps1` → `amd-sdk\FidelityFX\bin` | os DLLs do 2.0.0 carregam mas todo preparo do FSR 3 falha (ESTADO › Situação atual). `C:\dev\ffx-sdk\dll` ainda tem o 2.0.0 da base antiga |
| MFG Unlocker (dashdogy, v1.7.2) | `scripts\get-mfg-unlocker.ps1` ou `victory.exe get-mfg` → `%LOCALAPPDATA%\victory\mfg-unlocker` | mod de terceiros; download aprovado em 2026-11-28 |

## 3. Jogar

Launcher do foxhound: `scripts\play-foxhound.ps1`. Parâmetros: `-Exe` (o `.exe` do jogo ou a pasta dele), `-Build diag|release` (padrão `release`), `-SeriesS`, `-Res 1440|3440|1080to1440|4k` (perfil Series X; padrão `1440`), `-Dlss off|dlaa|quality|balanced|performance`, `-FrameGen` (DLSS Frame Generation, RTX 40 em diante), `-Fps <1..1000>`, `-PrepareOnly`, `-NoPrepare`, `-More @{...}`.

```powershell
& "$repo\scripts\play-foxhound.ps1" -Exe $game -SeriesS -Dlss off                      # jogar: Series S, sem DLSS (decisão atual)
& "$repo\scripts\play-foxhound.ps1" -Exe $game -SeriesS -Dlss off -Build diag -Fps 1000 # medir: diag, sem o limite de 30 fps do jogo
& "$repo\scripts\play-foxhound.ps1" -Exe $game -SeriesS -Dlss off -PrepareOnly         # só traduzir shaders e compilar pipelines
& "$repo\scripts\play-foxhound.ps1" -Exe $game -SeriesS -Dlss off -More @{VICTORY_X='1'} # switches a mais (por cima dos do script)
```

- **`-Fps`:** padrão `0` = o limite de 30 fps que o próprio jogo pede. Para medir, sempre `-Fps 1000` (vira `VICTORY_FRAME_INTERVAL_US`), como no `run-fox.ps1`, para o limite nunca entrar na conta.
- **Preparação antes de abrir o jogo** (pulada com `-NoPrepare`): (1) `victory.exe shaders <pasta do jogo>` traduz os shaders, uma vez por build do `victory.exe` e por conjunto de switches (o carimbo fica em `%LOCALAPPDATA%\victory\prepared-<build>.txt`; trocar um switch em `-More` refaz a passada, ~meio minuto se já estiver tudo traduzido); (2) `victory.exe warm` compila todos os pipelines que partidas anteriores anotaram (`VICTORY_PIPELINE_BOOK=1`). Num cache que já tem ~83 mil pipelines anotados, o passo 2 levou **79 min** aqui (2026-12-01, 2ª partida num cache novo); nas seguintes só compila o que faltar. Depois o jogo abre como `victory.exe run <exe> --console series-s|series-x --execute`.
- O script **apaga** todo `VICTORY_*` do ambiente antes de começar, menos `VICTORY_CONFIG`, `VICTORY_GAME_DIR`, `VICTORY_CACHE_DIR`, `VICTORY_DATA_DIR` e `VICTORY_STREAMLINE_DIR`: switches a mais só por `-More`.
- Os switches padrão do foxhound estão no próprio `play-foxhound.ps1`, cada um com um comentário. Não copiar para as notas os que citam hashes de shader (regra nº 1).
- F1 abre as configurações durante o jogo (README do foxhound). Onde elas ficam salvas e se valem por cima do script: não conferido.
- Launcher gráfico `Foxhound.exe` (`scripts\build-launcher.ps1`): para jogar; tem uma linha "Cache folder" (`VICTORY_CACHE_DIR`). Não usamos para medir.
- Logs: `%LOCALAPPDATA%\victory\logs\foxhound-*.log`; a 1ª linha lista console, build e todos os switches da partida.
- **Bases nvidia (histórico):** a 3060 Ti faz DLSS Super Resolution; DLSS 3x só pelo MFG Unlocker (copiar `MFGUnlocker.dll` como `winmm.dll` ao lado do `victory.exe`; ~29–30 fps na tela, frame real igual, +~550 MB de VRAM; MELHORIAS › MFG Unlocker). O F1 da nvidia salvava em `victory-settings.txt` na pasta do repositório, por cima das opções do script. Os scripts de `ferramentas\jogar\` são dessas bases e não funcionam no foxhound.

## 4. Rodada automática (sem ninguém no controle)

- **Teclas:** `VICTORY_KEYS` (só diag) aperta Enter pelos menus. Agenda usada em todos os scripts: Enter a cada 5 s de 15 a 180 s, depois a cada 10 s de 190 a 360 s:
  ```powershell
  $keys = (((3..36) | % { "$($_ * 5):Enter" }) + ((19..36) | % { "$($_ * 10):Enter" })) -join ','
  ```
  O `VICTORY_KEYS_UNTIL_WORLD` era só do `fork-ours` e o `VICTORY_KEYS_FROM=world` só da nvidia: nenhum dos dois aparece no foxhound (busca de texto, 2026-12-01). As teclas contam a partir da abertura do jogo, depois da preparação.
- **Script:** `notas\ferramentas\run-fox.ps1 -SeriesS -Minutes 15 [-Res 1440] [-More "VICTORY_AB='20,VICTORY_X'"] [-Repo <worktree>] [-CacheDir <cache>] [-Tries 3]`. Fixo: build diag, `-Dlss off`, `-Fps 1000`; cache padrão `C:\dev\victory-cache-foxhound`. Espera até **2 h** pela preparação do launcher (tradução + `victory warm`) e reconhece o jogo pelo `victory.exe` com ` run ` na linha de comando (os auxiliares da preparação não contam). Tenta de novo até 3 vezes se o jogo cair nos 2 primeiros minutos; fecha a janela antes de matar (para salvar a biblioteca de pipelines). Imprime o tempo de preparação e, no fim, o caminho do log.
- Um cache novo deixa a 1ª rodada "fria": ~1.100 pipelines sendo montados no início do mundo (2026-12-01). A 2ª partida compila antes de abrir tudo o que a 1ª anotou. Compare frio com frio e quente com quente.
- A rodada fica sempre na cela do começo (capturas a cada 45 s confirmaram, nas bases nvidia): sem água, exterior nem cutscene (MELHORIAS › Resultados).
- `speedstat.py` lê o formato de log do foxhound e o da nvidia.

## 5. Medir e A/B

**Critério combinado com o usuário: ≥5%** de tempo de frame a menos em cena comparável (mesmo número de draws), repetido nas fases do A/B ou nas janelas de 3 min. Abaixo disso: documentar em [achados/desempenho.md](achados/desempenho.md) e descartar.

```powershell
python notas\ferramentas\speedstat.py <log>            # linha WARM (mediana das linhas de 1 s com ≥2.000 draws e ≤20 pipelines em montagem), ms por 1.000 draws, VOLUMES; lê logs do foxhound e da nvidia
python notas\ferramentas\fases.py <log> [<log> ...]    # janelas de 3 min com RAM livre e VRAM acima do orçamento
python notas\ferramentas\ab.py <log> [min_draws]       # fases do VICTORY_AB: mediana por combinação e diferença pareada por volta
python notas\ferramentas\abx.py <log> [<log> ...]      # idem + conta da thread de envio por fase; efeito de cada switch ± erro padrão
```

- **A/B na mesma rodada (diag):** `VICTORY_AB='20,VICTORY_X[,VICTORY_Y...]'` (segundos por fase, até 8 switches). Rodar ≥15 min (3 voltas não bastam; MELHORIAS › Resultados, item 3). Switches que não podem trocar no meio (blocos já criados ficam, perguntas ao kernel iniciadas) exigem rodadas separadas (MELHORIAS › item 4; #1094 e #127).
- **Ruído:** rodadas separadas do mesmo exe deram 76–81 ms na mesma noite; efeitos de 1–3 ms só pareados (MELHORIAS › ADDR_CONSTANTS + SUBMIT_LEAN).
- **Leia mediana e média:** `speedstat.py` dá média por linha de 1 s; soluços de 1 por segundo só aparecem na média e no p90 (SUBMIT › Achado).
- **Volumes antes de ms** ao comparar bases ou forks: MB de cópias e texturas por frame, texturas por índice por minuto, pico de memória privada, RAM livre mínima (ESTADO › Antes de investir).
- **Sem DRED** (`VICTORY_D3D12_DRED` custa 54–86 ms/frame) e sem `VICTORY_CAPTURE_WORLD` em rodada de tempo (salva 1 frame a cada 8) (ESTADO › Medições 2026-11-25; ADDR › Diário).
- **Teste de carga** antes de otimizar fora da thread de envio: os diagnósticos `VICTORY_DESC_LOAD=<ns>` (branch `nv-desc`) e `VICTORY_SUBMIT_LOAD=1` + `VICTORY_SUBMIT_LOAD_US=300` (branch `nv-submit`) só existem no arquivo (MELHORIAS › Hipótese 4; SUBMIT › Sensibilidade 2).
- **Perfil por amostragem:** `VICTORY_PROFILE=<de>,<até>,<ms>,<arquivo>` (ex.: `420,540,5,...`), depois
  `python notas\ferramentas\prof.py <perfil.txt> --threads victory-list --exe $repo\target\diag\victory.exe` e
  `python notas\ferramentas\proftree.py <perfil.txt> --exe <exe> --threads victory-submit --root "Host::submit" --depth 7 --min 0.5`. Precisa do PDB do exe que gravou o perfil (MELHORIAS › Diagnóstico 1; SUBMIT › Ferramentas novas).
- **CPU por thread:** `python notas\ferramentas\cyc.py 30` com o jogo rodando (ciclos contra `GetThreadTimes`) (SUBMIT › O outro lado).
- **Travadas:** `python notas\ferramentas\remap.py <log>`; `notas\ferramentas\sysmon.ps1 -Out <x>-sys.csv -Seconds 900` + `python notas\ferramentas\syscorr.py <x>` (formato do log do `fork-ours`). Só comparação dentro da mesma rodada vale (ESTADO › Travadas).

## 6. Capturas

Sempre numa pasta **fora** do repositório (capturas são derivadas do jogo).

- Frames do VIctory: `VICTORY_CAPTURE=<pasta>` (frames em potência de dois na base nvidia), `VICTORY_DUMP_TARGETS=1` (alvos). `VICTORY_CAPTURE_WORLD=1` + `VICTORY_CAPTURE_WORLD_ALSO=300,500,...` (frames depois do início do mundo; no `fork-ours`). Na nvidia o `CAPTURE_WORLD` salva 1 a cada 8 frames: não usar em rodada de tempo (ADDR › Diário; VISUAIS › 4.2).
- Captura sob demanda `VICTORY_CAPTURE_TRIGGER=<arquivo>` era do `fork-ours` (1b81ba06); no upstream existe o arquivo-gatilho `go` do `VICTORY_RECORD` (`docs/replay.md`).
- Tela: `notas\ferramentas\capturas-janela.ps1 -Out <pasta> -Every 45` (só a janela do jogo) ou `capturas.ps1` (tela inteira).

## 7. ETW (esperas no kernel)

O **usuário** roda, em PowerShell de administrador (peça cedo quando uma thread bloquear no kernel):

```powershell
wpr -start CPU -filemode
# ... reproduzir ...
wpr -stop C:\caminho\fora-do-repo\x.etl
```

Análise com `xperf` (Windows Performance Toolkit instalado). Os scripts de análise ficavam em `C:\dev\etw-work` (apagado na limpeza de 2026-11-29) (ESTADO › Travadas; Situação atual). Foi assim que se achou o `MiRebuildLargePages` ([achados/memoria-e-sistema.md](achados/memoria-e-sistema.md)). Para fechar contas de CPU, um ETW com trocas de contexto (MELHORIAS › Diagnóstico 1); a conta do jogo acabou fechada por `cyc.py`.

## 8. Replay de um frame [não conferido no foxhound]

Gravar (diag; `docs/replay.md` do upstream):

```powershell
$env:VICTORY_RECORD = 'C:\dev\victory-replay'   # fora do repositório; a captura da cela tinha 4,6 GB
$env:VICTORY_RECORD_AT = '420'                  # segundos depois do device, ou f<frame>; ou criar o arquivo C:\dev\victory-replay\go
```

A captura parou 85 s e o watchdog do jogo derrubou a partida na base sem `NO_WATCHDOG` (MELHORIAS › Diagnóstico 2).

Repetir:

```powershell
& $repo\target\diag\victory.exe replay C:\dev\victory-replay --loops 7 --timing detailed
# experimentos: --skip-clamps, --batch-clamps, --skip-hash-passes, --one-submit, --buffers vram|sysmem, --pace 2, --awake
```

Carregar leva ~4 min na primeira vez (pipelines 158 s), ~16–36 s depois. Resultado da cela: 36,2 ms de placa por frame ([arquivo/replay-base.txt](arquivo/replay-base.txt)).

## 9. Comparar forks de ponta a ponta (regra de 2026-11-27)

1. `git fetch --all`; ver quem andou.
2. Rodar a nossa base e cada fork que andou na mesma cena (Series S, Enter automático, 10–12 min), com o launcher de cada um; ~15 min por fork, um por vez, mesmas opções (sem DLSS/FSR, sem limite de fps). Modelos: `run-fox.ps1` (a base), `run-nv.ps1` (fork VIctory-NVIDIA abandonado), `run-vt.ps1`. Compare frio com frio e quente com quente: o foxhound compila os pipelines conhecidos antes de abrir.
3. Ler com `speedstat.py` (incluindo VOLUMES).
4. Registrar em [achados/forks.md](achados/forks.md); se outro fork estiver claramente à frente, avisar o usuário antes de continuar.

## 10. Worktrees para subagentes

```powershell
git -C C:\dev\foxhound worktree add C:\dev\foxhound-<tema> -b <branch> main
git fetch arquivo <branch-antiga>        # código antigo: ver codigo-arquivado.md
```

Cada worktree com o seu cache `C:\dev\victory-cache-<tema>` se mexer no tradutor (rodar com `run-fox.ps1 -Repo C:\dev\foxhound-<tema> -CacheDir C:\dev\victory-cache-<tema>`). Um cache novo refaz a preparação inteira (tradução + pipelines), que pode levar dezenas de minutos.

## 11. Ghidra (engenharia reversa do plano)

Instalado em 2026-12-01: Ghidra 12.2 (`ghidra_12.2_PUBLIC_20261016.zip` da release oficial da NSA, SHA-256 `2c2cd776…be67` conferido) em `C:\dev\ferramentas-re\ghidra_12.2_PUBLIC`. Roda com o JDK 26 da máquina. Heap padrão: 16 GB na interface (`ghidraRun.bat`), 20 GB no headless (`support\analyzeHeadless.bat`). Projeto: `C:\dev\ghidra-gta6`, **fora do repositório**.

```powershell
$gh = 'C:\dev\ferramentas-re\ghidra_12.2_PUBLIC'
# Importar e analisar uma vez (horas; o exe tem 120 MB). Não rodar junto com medições do jogo: distorce os números.
& "$gh\support\analyzeHeadless.bat" C:\dev\ghidra-gta6 gta6 -import "$env:GTA6_DUMP\game_scarlett_master.exe" -log C:\dev\ghidra-gta6\analise.log
# Depois: scripts sobre o projeto já analisado, sem reanalisar.
& "$gh\support\analyzeHeadless.bat" C:\dev\ghidra-gta6 gta6 -process game_scarlett_master.exe -noanalysis -readOnly -scriptPath <pasta> -postScript <Script.java|.py>
& "$gh\ghidraRun.bat"                    # interface gráfica
```

- Saídas de script (listas de funções, xrefs, pseudo-C) vão para uma pasta de rascunho fora do repositório. No repositório entram só offsets com nomes nossos, assinaturas de bytes e descrições em palavras ([regra nº 1](../docs/asset-policy.md)).
- Ponte região → função sem debugger: o `titlewrite`/`faultbook` do VIctory anotam as falhas de escrita na memória vigiada, e o `write_sites` (`VICTORY_WRITE_SITES=<arquivo>`) grava o offset da instrução do jogo que escreveu. O Ghidra entra para entender a função nesse offset.
- Opcionais não instalados: REA (`morluto/rea`, MCP que liga o agente ao Ghidra; o setup altera a configuração do agente, o usuário instala se quiser) ou GhidraMCP; x64dbg para breakpoints de hardware. PIX já está instalado (capturas da etapa 4, fora do repositório).

## Tabela de `VICTORY_*`

"Upstream" = aparece em `crates/` ou `scripts/` do fork VIctory-NVIDIA (5fabb46e), conferido por busca de texto em 2026-12-01. Recomendações e medidas abaixo são das bases nvidia.

**No foxhound** (busca de texto em `crates/`, `scripts/` e `apps/`, 2026-12-01): `VICTORY_KEYS_FROM`, `WIDE_CHUNK`, `WAIT_SPIN`, `PLACED_FILLS`, `SLOT_EVICT` e `NAN_SCRUB` **não aparecem**; os outros nomes da primeira tabela abaixo aparecem; os da segunda (nossos, arquivados) não. O `play-foxhound.ps1` liga por padrão, entre outros, `VICTORY_GUARD_HOT=50`, `VICTORY_FAULT_UNLOCKED=1`, `VICTORY_ASK_FIRST=1`, `VICTORY_LEVELS_ON_DEMAND=0` e `VICTORY_PIPELINE_BOOK=1`, ao contrário de algumas recomendações abaixo: no foxhound, fique com o padrão do launcher até medir.

### Para jogar e medir na base nvidia (histórico)

| Switch | Valor recomendado | Por quê | Upstream | Fonte |
|---|---|---|---|---|
| `VICTORY_CACHE_DIR` | `C:\dev\victory-cache` (nomeado) | cache próprio; com pasta nomeada o launcher não apaga shaders de outra versão | sim | ESTADO › Situação atual; README |
| `VICTORY_KEYS` | agenda acima | rodada sem mãos (só diag) | sim | ESTADO › Rodadas automáticas |
| `VICTORY_AB` | `20,VICTORY_X,...` | A/B na mesma rodada (só diag) | sim | MELHORIAS › Resultados |
| `VICTORY_PROFILE` | `de,até,ms,arquivo` | perfil por amostragem | sim | MELHORIAS › Diagnóstico 1 |
| `VICTORY_RECORD`, `VICTORY_RECORD_AT` | pasta fora do repo | replay | sim | `docs/replay.md` |
| `VICTORY_D3D12_DRED` | não definir em rodada de tempo | custa 54–86 ms/frame | sim | ESTADO › Medições 2026-11-25 |
| `VICTORY_CAPTURE_WORLD` | não usar em rodada de tempo | salva 1 frame a cada 8 | sim | ADDR › Diário |
| `VICTORY_LEVELS_ON_DEMAND` | o do launcher (era `0`: textura nítida; no 5fabb46e o `play-nvidia.ps1` passa `auto`) | textura | sim | ESTADO › Situação atual; `scripts\play-nvidia.ps1` |
| `VICTORY_PORT_CONSTANTS` | `0` (padrão) | −10%, mas some vegetação; rejeitado pelo usuário | sim | MELHORIAS › Hipóteses estruturais |
| `VICTORY_GUARD_HOT` | desligado | +37 ms | sim | SUBMIT › Sensibilidade 1 |
| `VICTORY_SEND_CHANGED` | desligado | pior (84,8 contra 78–80 ms) | sim | SUBMIT › Sensibilidade 3 |
| `VICTORY_FAULT_UNLOCKED` | desligado | sem diferença | sim | MELHORIAS › Resultados |
| `VICTORY_ASK_FIRST`, `WIDE_CHUNK`, `WAIT_SPIN`, `PLACED_FILLS` | padrão | sem ganho (79 contra 80 ms) | sim | MELHORIAS › nvidia1/main medida |
| `VICTORY_SLOT_EVICT` | `1` (launcher) | custa um frame de 110–160 ms por segundo sem o nosso `SUBMIT_LEAN` | sim | SUBMIT › Achado |
| `VICTORY_TEARING` | padrão (ligado) | "~2 fps" segundo eles; `=0` desliga | sim | MELHORIAS › item 2 |
| `VICTORY_NAN_SCRUB` | desligado; testar só para a tela branca | não validado | sim | MELHORIAS › item 11 |
| `VICTORY_CARD_WINDOWS_MB`, `VICTORY_CARD_BUFFERS_MB` | padrão (0 e ~18% do orçamento na 3060 Ti [I]) | `1024`/`1536` ajudaram numa placa de 12 GB; nunca testado em 8 GB | sim | [achados/memoria-e-sistema.md](achados/memoria-e-sistema.md) |
| `VICTORY_STREAMLINE_DIR`, `VICTORY_FIDELITYFX_DIR` | só se os SDKs estiverem fora do repo | DLSS, FSR 3 | sim | README; ESTADO › Situação atual |
| `VICTORY_SHADER_LOOP_LIMIT` | nunca | entra na chave do cache | sim | ESTADO › Receita |

### Nossos, só nas branches do arquivo (ver [codigo-arquivado.md](codigo-arquivado.md))

| Switch | Valor recomendado | Medido | Fonte |
|---|---|---|---|
| `VICTORY_NO_WATCHDOG` | `1` | tira a queda de inicialização (2 de 3 partidas) | MELHORIAS › item 1 |
| `VICTORY_RAM_LINE`, `VICTORY_DRIVER_CACHE_TRIM` (`_BELOW_MB`=8192) | ligados (padrão no porte) | RAM livre mínima 242 → 1.470 MB | ESTADO › Situação atual |
| `VICTORY_ADDR_CONSTANTS` | `1` depois de validar exterior/cutscene | 80 → 73 ms | ADDR › Resumo |
| `VICTORY_SUBMIT_LEAN` (liga `SUBMIT_SWEEP`) | `1` | média −3 a −5 ms, p90 −8 a −15 | SUBMIT › A/B 5 |
| `VICTORY_SUBMIT_OWN_CORE` | não ligar | mediana −2,3 ms, tradução +33 ms | SUBMIT › A/B 5 |
| `VICTORY_DESC_VALUES` | inofensivo; só junto do `ADDR` | −0,6 ms (ruído) | DESC › Resumo |
| `VICTORY_DESC_LOAD`, `VICTORY_DESC_CENSUS`, `VICTORY_SUBMIT_LOAD`, `VICTORY_SUBMIT_NO_SWEEP` | diagnóstico | — | DESC; SUBMIT |
| `VICTORY_POOL_SECTION_KB` | `2048` (`fork-ours`) | travadas: mapear 495 → 11 s | ESTADO › Travadas |
| `VICTORY_SCENE_FRAME_CLOCK` | `auto` (`fork-ours`) | evita estouro do pool INSTANCE_LIST | ESTADO › Receita |

### Base `fork-ours` (histórico; valores dos scripts `jogar-gta6*.ps1`)

`VICTORY_INDIRECT_WINDOW=1`, `VICTORY_COPY_PLAIN=1`, `VICTORY_QUEUE2=1`, `VICTORY_TEXTURE_NO_WAIT=1`, `VICTORY_MIRROR_FAST=1`, `VICTORY_MIRROR_STRIPES=1`, `VICTORY_LOOKUP_SHARED=1`, `VICTORY_ALIAS_LAZY=1`, `VICTORY_ABSENT_HELD=1` (se a imagem sair errada, desligar primeiro `ABSENT_HELD` e `MIRROR_STRIPES`), `VICTORY_AMBIENT=on` (0.3 na cela ao entardecer), `VICTORY_REFLECT_MISS=1`, `VICTORY_AMBIENT_AIR=1`, `VICTORY_PAGE_WRITES=1`, `VICTORY_SCENE_FRAME_CLOCK=auto`, `VICTORY_NO_WATCHDOG=1`, `VICTORY_BACK_OWN_VIEW=1` e `VICTORY_WC_NO_BACK=1` (risco de imagem; `-Seguro` tira), Series S: `VICTORY_CARD_ROOM_FOR_TARGETS_MB=1400`, `VICTORY_CARD_ROOM_FOR_BUFFERS=0`, `VICTORY_TEXTURE_ROOM_PERCENT=94`, `VICTORY_FIDELITYFX_DIR=C:\dev\ffx-sdk\dll`. Não ajudavam: `VICTORY_ASYNC_SUBMIT`, `VICTORY_GUARD_RUNS`. Muitos desses nomes não existem no upstream (os equivalentes da nvidia estão em MELHORIAS › Já existe na nv-ours) (ESTADO › Receita de execução; terceira rodada; `ferramentas\jogar\`).
