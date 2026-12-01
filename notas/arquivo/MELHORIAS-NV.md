# Melhorias para a base `nv-ours` (levantamento de 2026-11-28)

Base: `C:\dev\VIctory-nv`, branch `nv-ours` = `nvidia1/main` a4d05e7f + o nosso 6d8bcfbe (trim de memória).
Fontes: as nossas notas (`ESTADO.md`, `ACHADOS-VISUAIS.md`, `ARQUITETURA.md`), os commits do `fork-ours`, os logs de hoje da `nv-ours` (`%LOCALAPPDATA%\victory\logs\victory-nvidia-20261127-234610.log` e `-231800.log`) e os outros forks (fetch de 2026-11-28; `belobug` e `avatarmanz` pediram login no GitHub e ficaram com as refs antigas).
**[V]** = conferido no código ou no log. **[I]** = inferido.

## Onde o frame vai hoje (Series S, DLSS + FSR 3, mundo, >= 2.000 draws)

- Frame real ~88 ms (78 na rodada anterior); a GPU fica ~54% ocupada. O gargalo é a CPU.
- **O caminho crítico é a thread que envia as submissões** (`VICTORY_ASYNC_SUBMIT`): trabalha 86 de 89 ms **[V]**. Por isso, tirar trabalho dela deve encurtar o frame quase 1:1 **[I]** (no `fork-ours` era ~1 ms de frame para cada 6 ms de CPU).
  - Dentro dela: refreshes 25,7 ms; cópias e preenchimentos 7,0; cópias na memória da placa 13,1 (~10,5 de espera pela placa **[I]**); perguntas ao write watch 10,8; envio 4,3.
- CPU total: ~690 ms de usuário + 113 de kernel por frame (~9 núcleos lógicos ocupados).
  - Tradução das listas (`VICTORY_THIN`): 442 ms em ~35,8 mil chamadas (11,5 µs cada), em threads auxiliares.
  - Lock dos guards: 174 ms de espera por frame, 80 deles em faltas de escrita.
  - `GetWriteWatch`: 352 chamadas cobrindo **7,7 GB, 7,67 GB sem mudança**, 39,5 ms (o nosso `fork-ours` olhava 90 MB).
  - Lock da fila de texturas: ~24 ms por frame de espera, 74% em "noting a slot's record".

## Lista ordenada

### Primeiro: barato e de alto valor

1. **Desligar o watchdog do jogo (`VICTORY_NO_WATCHDOG`, nosso d37f819c).** Acaba com a queda na inicialização.
   - **Causa [V]:** em `+0x2215c35` o jogo faz `mov dword ptr [0], 0; int3` de propósito. É o fim do laço do watchdog: 30 batidas de `Sleep(1000)` sem a thread principal avançar. rbx=0 e rcx=0x4189374bc6a7f0 (constante de divisão por 1000) são do próprio laço.
   - **Gatilho [V]:** nas 11 partidas de hoje, todas as que caíram levaram 31,6–33,7 s entre "D3D12.X device" e a queda, sem chegar a "host device on the card". As que funcionaram levaram 5,3–17,3 s. A primeira partida depois de uma pausa cai, e a seguinte funciona. A lentidão provável é o driver abrindo o `.nvph` de 16 GB com o disco frio **[I]**.
   - **Porte:** ~60–100 linhas no loader (`hooks.rs` + a chamada em `windows.rs`). Os bytes são conferidos contra a build 1.0.2.1. O cache de shaders não muda. A `nv-ours` já tem um ajudante de patch em `crates/victory-loader/src/console_insn.rs:183`.
   - **Medir:** 6 partidas a frio com o patch e 6 sem; contar quedas em `+0x2215c35`.
2. **Rebase na `nvidia1/main` atual** (52 commits depois de a4d05e7f, hoje 8fc22547) **[V]**:
   - **Estabilidade:**
     - use-after-free de textura com alias (74d6f240) e em `pending_with` (4902d456);
     - build de pipeline que entra em pânico não trava quem espera (4f5ae578);
     - erros de fence e dispositivo perdido deixam de ser ignorados (e205498c);
     - slots de descritor vazados (1d3b4143).
   - **Lanes de 32 (NVIDIA):** c1d81790, 78e99b92 e a12e0ae2.
   - **Tearing do DXGI:** "~2 fps a mais" (8fc22547, `VICTORY_TEARING=0` desliga).
   - **Atenção:** mexe no tradutor, então refaz parte do cache de shaders.
3. **A/B de opções que a `nv-ours` já tem, mas desligadas (porte zero):**
   - `VICTORY_FAULT_UNLOCKED=1`, contra os 174 ms de espera no lock dos guards (`watch.rs:1072-1093`; o log mostra 0 faltas pelo caminho sem lock);
   - `VICTORY_GUARD_HOT`: no `fork-ours` piorou 1,5 ms, mas a base agora é outra.
   - **Medir:** com o A/B da própria `nv-ours` (`VICTORY_AB='20,VICTORY_X'`, troca a cada 20 s numa rodada só) via `run-nv.ps1 -More`.
4. **Orçamento de VRAM (fxceless 2eade68c, `VICTORY_POOL_GATE`/`VICTORY_POOL_FULLEST`)** **[V ausente]**.
   - **Problema que resolve:** em partidas longas a placa passava 0,8–1,0 GB do orçamento enquanto 1,5–2,6 GB ficavam livres dentro de blocos de textura. Os frames iam de ~90 para ~160 ms, com travadas acima de 1 s.
   - **Resultado deles:** numa RTX 4070, ficou em 8,0–8,7 GB de 10.
   - **Por que importa aqui:** numa placa de 8 GB deve pesar mais **[I]**.
   - **Porte:** ~700 linhas em 8 arquivos. O fxceless foi refeito em cima do VIctory-NVIDIA, então o porte é quase direto.

### Depois: o caminho crítico da CPU

5. **Estreitar as perguntas ao write watch (o nosso `known.rs`: f73aa214 + a parte `STALE_KNOWN` de 8df74ac8).**
   - **Sintoma:** o mesmo que medimos ("9,3 GB olhados para copiar 192 MB"). Na `nv-ours`: 7,7 GB olhados, 7,67 GB sem mudança **[V]**.
   - **Ganho esperado:** até ~10 ms no caminho crítico, mais ~25 ms de CPU das outras threads **[I]**.
   - **Porte:** médio-grande, ~800 linhas em `watch.rs`/`shadow.rs`, que divergiram. **Risco:** se uma escrita passar despercebida, fica dado velho.
6. **Ports de renderização do Belobug e do coolfox** **[V ausentes]**:
   - **Números:** medidos numa RX 7900 XTX, Series S: de 57–75 ms para 44,9 ms com os ports 1, 2, 5, 6 e 7. A `nv-ours` já tem o 1 (desligado) e o 7.
   - **Port 5, `VICTORY_PORT_CBV`** (Belobug 3920dc26 / coolfox c7fff541): constant buffers lidos no lugar, ~22 mil preenchimentos por frame a menos, −4,7 ms. ~480 linhas.
   - **Port 6, `VICTORY_PORT_GUARD`** (Belobug 9d723e88, 00ab2acf, 8f02bf74): lock dos guards compartilhado e planejamento dos refreshes fora da thread de envio, −2 ms. Ataca as duas maiores esperas daqui. ~950 linhas.
   - **Correção de ordem do port 1** (coolfox 2652705a + 76c4a286): necessária antes de ligar o 1. ~80 linhas.
   - **Ressalva:** nenhum deles foi medido numa NVIDIA.
7. **Lock da fila de texturas** (~24 ms de espera por frame, quase tudo em "noting a slot's record").
   - Nada nosso cobre isso. Ideia: anotações por thread, descarregadas uma vez por lista.
   - Em seguida, as esperas de residência (`resident`/`mapped`, `host.rs:229-360`).
8. **Thread de envio em pipeline** (estrutural).
   - Preparar os refreshes da submissão N+1 enquanto a N é enviada, e tornar assíncronas as buscas de comparação na placa.
   - É a reforma 4 do `ARQUITETURA.md`. Grande.

### Imagem: juntar numa leva só (todas mexem no tradutor e refazem o cache de shaders)

9. **Vidro e translúcidos:** o pré-filtro de transmissão alfa (nosso 3c2860e4, que depende do fluxo console wave64 dfded6bb + 23c1f392).
   - Na `nv-ours`, um shader de compute não traduz, com "code at 0x0: no wave32 lowering for this wave64 program" (`emit/mod.rs:761`). É a mesma assinatura do nosso caso **[I]**.
   - **Porte:** grande e arriscado.
10. **Sombras em cascata exatas em 32 lanes** (nosso 9409315f, `ir.rs`) **[V ausente]**. Porte médio.
11. **Limpeza de NaN/Inf** (`VICTORY_NAN_SCRUB`, nosso e1094c5d). Candidata para a tela branca e para o moletom estourado. Eles tinham e removeram. Porte pequeno.
12. **Manchas escuras de 16×16 na água em lanes de 32** (fxceless cd935520, `WATER_TILE_SLOTS`) **[V ausente]**. ~200 linhas.

### Pequenos (só GPU, não refazem o cache)

13. **Corrida no upload da pele** (rostos vermelhos, pretos ou pontilhados; nosso 08143714 `VICTORY_UPLOAD_AT_SUBMIT`).
    - Na `nv-ours`, a decisão tomada na submissão (`PRELUDE_UPLOADS`) não confere `host_wrote` (`texture.rs:998`, `host.rs:8026`) **[I]**.
    - **Correção:** um filtro.
14. **Reserva de memória do Series S** (nosso 1c984378). A `nv-ours` reserva 3.072 MB para render targets (`resource.rs:1855`).
    - DLSS e FSR 3 criam alvos próprios, então é preciso medir antes de baixar.
15. **`TEXTURE_RETRY`** (6af3f675): hoje uma textura recusada pelo host não é tentada de novo (`resource.rs:1299`).
16. **Thin LTO + `codegen-units=1`** (coolfox 6d813b46). Duas linhas no `Cargo.toml`; o build fica mais lento; ganho não medido.
17. **Despacho espera o pipeline de compute** (coolfox 2a1965f2 = fxceless a42b627e). Evita mistura velha na tela por minutos depois de uma compilação de 4,4 s.

### Baixa prioridade

- **Views nulas copiadas de prontas** (4cb9f8a8, 1d3aebbd): no nosso deu −6,8 ms. Aqui a sincronização já roda de lado, então seria ~1–2 ms **[I]**, com porte grande.
- **Memória do jogo em seções de 2 MiB** (`POOL_SECTION_KB`, f59f4d11): ajuda em travadas e no carregamento, não em fps. A `nv-ours` ainda cria uma seção de 6,1 GiB.
- **Os nossos cortes de gravação** (`perf-rec`, `perf-cheap`): a `nv-ours` já tem versões próprias da maior parte (`QUICK_FIND`, locks por slot, hash de endereço, pool de scratch). Medir com o `VICTORY_PROFILE` antes de portar qualquer coisa.
- **Upstream e04c0781** (tabela de constantes depois das instruções) e **d1dfbbd4** (espaço abaixo de 4 GiB livre de alocações do host): medidos em Vulkan/vkd3d. O efeito em D3D12 nativo é incerto.

## Já existe na `nv-ours` (não portar) [V]

- **Escrita e memória:** `WC_NO_BACK`; `BACK_OWN_VIEW` (= `LAND_BESIDE`); `HEAP_READ_PLACE` (= `SYNC_IN_PLACE`); `HEAP_SYNC_AHEAD` (= `HEAP_SYNC_ASIDE`/`AT_SUBMIT`).
- **Espelhamento e watch:** `MIRROR_FAST` (= `QUICK_MIRROR`); `LOOKUP_SHARED`; `ALIAS_LAZY` (= `OPEN_ONE_VIEW`); `ABSENT_HELD` (= `KNOWN_HOLES`); `ASK_VIEWS_ONCE` (= `ASK_ONCE`); `REFRESH_SKIP`.
- **Envio e threads:** hash da placa com 64 threads; `HELPER_PRIORITY`; `INDIRECT_BATCH=2`; os portes do DirectStorage.
- **Imagem:** reflexos que erram (`AMBIENT_SPECULAR`); `AMBIENT_AIR`; slot de sampler por modo; samplers estáticos fora da biblioteca; sem blend em alvos inteiros; planos de interface do Series S; `PAGE_WRITES`.
- **Memória:** o trim do cache do driver (nosso, já mesclado).
- **Sem ganho no nosso; não portar:** `FUSE`, `GUARD_RUNS`, `HEAP_PASS_WIDE`, `VIEW_LOCAL`, `TABLE_REUSE`.

## Resultados (2026-11-28, rodadas automáticas sem ninguém no controle)

**Critério combinado com o usuário:** mesclar só com ganho expressivo, isto é, **5% ou mais** de tempo de frame a menos em cena comparável (mesmo número de draws), repetido nas fases do A/B ou nas janelas de 3 min. Imagem e estabilidade valem quando o defeito some no log ou na captura sem piorar nada. Sem ganho: documentar e descartar o código.
Ferramentas: `run-nv.ps1 -SeriesS -Dlss quality -FrameGen [-Repo <worktree>] [-More "VICTORY_AB='20,...'"]`, `fases.py` (janelas de 3 min com RAM e VRAM) e `speedstat.py`.

| Item | Como foi medido | Resultado | Decisão |
|---|---|---|---|
| 2. Rebase em `nvidia1/main` 8fc22547 | Rodada de 18 min (log `victory-nvidia-20261128-003159.log`) | 76–84 ms estável por 17 min no mundo, sem travadas; 17,5 ms por 1.000 draws (contra 24–29 na a4d05e7f, em cenas diferentes); VRAM ~1,5 GB abaixo do orçamento o tempo todo | **Mesclado**: `nv-ours` = 8fc22547 + c9e60fdc. Para voltar: tag `nv-ours-antes-rebase-8fc2` e os exes `victory-antes-8fc2.exe` |
| 3. `FAULT_UNLOCKED`, `GUARD_HOT` | A/B de 20 s numa rodada; a janela foi fechada aos 7 min, então só houve 3 voltas no mundo | Sem diferença acima do ruído (draws de 830 a 5.943 entre as fases) | **Seguem desligadas** (já eram). Para repetir: A/B de 15 min ou mais |
| 4. Orçamento de VRAM (fxceless 2eade68c, porte `56a4053d`) | Duas rodadas separadas de 18 min (o A/B distorce: blocos criados com a opção desligada ficam). Base `003159` contra `nv-pool` `005239` | Medianas por janela de 3 min: 79/75/77/75/75/74 contra 84/77/80/80/78/76 (**−3,5%**); p90 77 contra 84; 16,9 contra 17,5 ms por 1.000 draws. A placa **nunca passou do orçamento** em nenhuma das duas (−1,3 a −1,5 GB), então o problema que o commit resolve não aparece nesta cena. A RAM livre também foi diferente (5,9 contra 2,2 GB), o que pesa a favor da rodada com porte | **Descartado** (abaixo de 5%). Pode valer em sessões longas jogando de verdade, com troca de área. O commit fica em `git show 56a4053d` enquanto o reflog guardar |
| 5. Write watch só nas páginas avisadas (porte do nosso `known.rs` f73aa214 + `STALE_KNOWN`, commit `42377045`) | A/B de 20 s por 16 min, 46 fases no mundo, 11 voltas (`victory-nvidia-20261128-012135.log`, `ab.py`) | `KNOWN_CLEAN`: ×0,998 por draw contra a fase sem nada da mesma volta (−0,2 ms). Com as duas opções: ×1,016 (+0,9 ms). O volume conferido nos refreshes caiu de 2,76 GB para 0,07 GB por frame, mas isso não está no caminho crítico. A consulta ao kernel da submissão (8,7 ms) continua, porque só o kernel sabe das escritas do jogo | **Descartado**. Lição: na `nv-ours` os refreshes já rodam em várias threads ("8534 on several threads") e 8.108 de 9.134 já são pulados por "known to copy nothing" |
| 7. Lock da fila de texturas (protótipo) | Só investigação de código e log (`012135`); nada implementado | O lock é `HostHeap::textures` (`descriptor/host.rs`, `queue_site::WRITE` em `queue_texture`). Quem o pega são as 8 threads do `THIN`, as do jogo e a dos registros dos heaps: 50–56 mil vezes e 340–970 ms de espera a cada 5 s (os 1,3–2,7 s eram só no carregamento). A thread de envio **não** espera nele: o `Job::go` dela nunca chama `HostHeap::queue`, e a espera dela pelos registros dos heaps é de 0,04–0,09 ms por frame. Tirar o lock pouparia ~6–11 ms de CPU somados, mas não tempo de frame | **Não feito** (fora do caminho crítico) |
| 13, 15, 17. Correções pequenas: `UPLOAD_AT_SUBMIT` (5cb332ec), `TEXTURE_RETRY` (3e97f7fd), `PIPELINE_COMPUTE_WAIT` (51143a49), na worktree `nv-small` | A/B de 20 s das três (8 combinações) por 15 min, 44 fases no mundo, 5–6 voltas (`victory-nvidia-20261128-082229.log`, `ab.py`) | Todas as combinações entre ×0,984 e ×1,014 por draw contra a fase sem nada (−0,8 a +0,9 ms): ruído. Os três contadores (que logam já na 1ª ocorrência) **não apareceram nenhuma vez**, ou seja, os defeitos que elas corrigem (upload sobre textura que a placa escreveu, textura recusada por falta de memória, dispatch sem pipeline pronto) não aconteceram nesta cena em 15 min | **Descartado** (worktree e branch apagados). Os commits estavam no fork-ours/nosso histórico de origem; só voltam a valer se aparecer o defeito (procurar no log as mensagens "uploads skipped at submission", "made when tried again", "waited past the frame's budget") |
| Portes 5 e 6 (`PORT_CBV` 3e86ac8f, `PORT_GUARD` db6f400b, de Belobug/coolfox) e o ordenamento do porte 1 (`PORT_CONSTANTS_ORDER` 0fb10e73), worktree `nv-ports` | Três rodadas de 15 min: `084224` (CBV=1, A/B de `PORT_GUARD`), `090015` (`PORT_CONSTANTS=1`, A/B de `PORT_CONSTANTS_ORDER`), `091744` (`PORT_CONSTANTS=1` + CBV=1, A/B de `PORT_CBV_PLACE`, cortada aos 7 min) | `PORT_GUARD`: ×0,983 por draw (−1,4 ms), e o teste `no_write_through_another_view_is_lost_with_port_6` **travou 6,5 h** (deadlock no teste com o porte ligado). `PORT_CBV`: **não faz nada nesta árvore**: 0 constant buffers lidos no lugar, todos copiados como antes (sem o porte 1: 10.318 "not in place"; com ele: 9.171 "not on 16 bytes"); `PORT_CBV_PLACE` ×0,997. `PORT_CONSTANTS_ORDER` (a correção das palmeiras sumidas na cutscene do barco): **+10,9%** por draw (+7,1 ms) | **Descartado** tudo. O código fica na tag local `nv-ports-descartado` |
| Leva de imagem: `WAVE_FAR_EXITS` (sombras em cascata, 10a9819c), `NAN_SCRUB` (9e9310f6), `WATER_TILE_SLOTS` (85bfbe6d), worktree `nv-img` | Não medido: a rodada automática fica sempre na cela do começo (capturas de tela a cada 45 s confirmaram), onde não há água, sombra externa nem manchas pretas para ver | Sem como mostrar o defeito sumindo sem alguém jogando | **Descartado** (tag local `nv-img-descartado`; os originais estão na fork-ours: 9409315f, e1094c5d, cd935520). Refazer quando o usuário vir o defeito jogando |

**Achado da noite: o porte 1 ligado dá −10%.** A `nv-ours` já tem o porte 1 (`VICTORY_PORT_CONSTANTS=1`, item "CONSTANTS HEAP IN PLACE" do menu F1, desligado por padrão e só vale ao reiniciar). Na rodada `090015`, com ele ligado e o ordenamento antigo (que é o da `nv-ours`), a mediana foi **66,9 ms** (15,1 ms por 1.000 draws), contra 74–77 ms das rodadas sem ele na mesma cena (16,7–17,2 ms por 1.000 draws), em 21 voltas pareadas. O porte coloca 185 MB da memória gráfica do jogo no lugar e evita ~9 mil cópias por frame. **Ressalva:** com esse ordenamento, no fork de origem (coolfox), palmeiras e árvores sumiam por vários frames na cutscene da missão do barco; a correção (0fb10e73) devolve o tempo todo, então não há ganho com ela. Também houve um mínimo de 609 MB de RAM livre no PC nos primeiros 3 min. **Não mudei o padrão.** Para experimentar jogando: F1 → CONSTANTS HEAP IN PLACE → ligado → reiniciar, e olhar se falta vegetação nas cutscenes.

**MFG Unlocker na 3060 Ti (2026-11-28, tarde; download aprovado pelo usuário):** mod de terceiros (dashdogy/MFG-Unlocker v1.7.2, `scripts\get-mfg-unlocker.ps1` deles, hash conferido; DLL de 15 MB em `%LOCALAPPDATA%\victory\mfg-unlocker`) que libera a geração de frames do DLSS em RTX 20/30.
- **Como carregar:** a opção do F1 (`VICTORY_MFG_UNLOCKER=1`) só carrega o mod pelo `victory play`, e o `play-foxhound.ps1` (e o nosso `jogar-gta6-nv.ps1`) usa `victory run`, então pelo script ela não faz nada. O que funciona: copiar `MFGUnlocker.dll` como `winmm.dll` ao lado do `victory.exe` e iniciar com `-FrameGen -FgType dlss -FrameGenX 3`. `run-nv.ps1` ganhou `-FgType`, `-FrameGenX` e `-Mfg` (este último só serve para `victory play`).
- **Medido (log `victory-nvidia-20261128-121056.log`):** o mod reconhece a placa ("supported-for-adapter"; o painel dele, que abre com Backspace, mostra "Applied 3x, limit 6x"). Gerou **3,0 frames por frame real** (~9,7 reais → ~29–30 fps na tela, contra ~25 do FSR 3 2x). O frame real ficou igual ao do FSR 3 (~78–80 ms de mediana; o gargalo é a CPU), o p90 um pouco pior, e a VRAM livre caiu de ~1,2 GB para ~0,65 GB abaixo do orçamento (~550 MB a mais).
- **Ressalva:** a partir dos 6 min caiu para 1,0x (nenhum frame gerado) até o fim. Coincidiu com o usuário passando a usar o navegador por cima do jogo, então provavelmente a geração para quando a janela fica coberta, mas isso não foi confirmado. A RAM livre do PC chegou a 256 MB, porém com o navegador aberto junto: não dá para culpar o mod.
- O `winmm.dll` foi tirado de `target\diag` depois do teste, para não alterar as próximas medições.

**PRs do caminho crítico (revisão só de leitura, 2026-11-28 tarde; nenhuma medida num i7-8700 + 3060 Ti):**

| Ordem | PR (nvidia1) | O que faz | Ganho segundo o autor | Risco de imagem | Aplica na nv-ours |
|---|---|---|---|---|---|
| 1 | #145 | Comparação rápida (AVX2) nos refreshes e na cópia de volta, mesmo resultado | Thread de envio −2,4 ms | baixo | sim |
| 2 | #1038 | Buffer de rascunho de 21 MB da GPU passa a ser vigiado, sem cópia inteira (~40 MB/frame) | ~+5% (RTX 3070, Series S) | baixo | sim |
| 3 | #1094 ou #1157 (uma das duas) | Refresh que não copia nada (~85%) deixa de pegar lock; a #1157 também divide o lock em 64 | +8,3% / −1,8 ms de preparo | médio | sim |
| 4 | #127 | Consulta de write watch ao kernel numa thread à parte (`VICTORY_ASK_FIRST=1`) | consulta de 4,3–5,4 ms escondida | baixo/médio | sim |
| 5 | #1184 (precisa da #1038) | Bytes da GPU daquele buffer só entram na memória do jogo se a CPU tocar (`VICTORY_LAZY_LAND=1`) | +7% sobre a #1038 | médio | não (porte manual) |
| 6 | #697 | A consulta da submissão segura só as páginas que pergunta | não medido | baixo/médio | sim |
| 7 | #1066 | Prepara a próxima submissão enquanto a anterior vai (`VICTORY_SUBMIT_SPLIT`) | +3–4% | baixo/médio | sim |

**Medido em 2026-11-28 (tarde), base `nv-ours` fc9f6b53 (nvidia1 f4608f0c):** base sozinha (log `134111`) 79–81 ms por janela de 3 min, 17,7–18,0 ms por 1.000 draws, cópias 26,6 ms/frame. Com #145 + #1038 (branch `nv-prs`, log `135840`, A/B de 20 s do #145 por `VICTORY_AVX_RUNS`, 21 voltas): #145 ×0,997 (+0,0 ms); a #1038 sempre ligada deu 79–81 ms e 17,7–17,8 ms por 1.000 draws, cópias 26,9 ms: **nenhuma das duas mudou nada aqui** (o buffer de 40 MB/frame que a #1038 evita não aparece nesta base ou nesta cena). **Descartadas** (tag local `nv-prs-descartado`). As outras da tabela ficam para depois, com a mesma medição.

**#1094 e #127 (mesmo dia, branch `nv-prs2`, rodadas separadas, porque nenhuma das duas pode ser trocada no meio):** janelas de 3 min depois da primeira, contra a base `134111` (79/81/80/80 ms, 17,7–18,1 ms por 1.000 draws):
- só a #1094 (log `142030`): 77/78/77/78 ms, 17,2–17,9 → **cerca de −3%**;
- #1094 + #127 com `VICTORY_ASK_FIRST=1` (log `143759`): 75/78/76/77 ms, 17,1–17,3 → **cerca de −4%** (a #127 ligou: 16 consultas por frame começadas em paralelo, nenhuma refeita).

Nenhuma queda nem erro. Fica abaixo dos 5% do critério, e comparar rodadas diferentes tem ±2% de ruído. A #1094 mexe em 750 linhas de travas sem lock (risco médio de dado velho, que só apareceria jogando). **Não mesclado**; código na tag local `nv-prs2-descartado`. Se outras PRs pequenas também derem 2–4%, vale juntar todas e medir de novo.

Pular: #1134 e #1133 (sobrepostas à #1094/#1157), #1137 (não medida, caiu), #1202 (só no carregamento), #1193 (triple buffering: CPU-bound), #501 (lê dados de 2 frames atrás: risco alto), #1062 e fxceless #1496 (só memória de ray tracing, que está desligado), fxceless #1468 (piorou a média), #1503, #1481/#1482 (diagnóstico), Marvisak #3754 (mesmo lock do `FAULT_UNLOCKED`, ≤2%). Cada uma tem que ser medida com A/B na nossa cena e conferida jogando numa cutscene com vegetação.

**PRs da nvidia1 para o que falta na imagem (levantamento de 2026-11-28, só leitura; nenhuma medida aqui):**
- Correção: o único shader que não traduz na base, `6b82bc7d22016cb5`, é `vfx_triangleClip:CS_CollectTriangles_Meshlets` (efeitos), não o pré-filtro do vidro como dizia o item 9.
- #822 (+249 linhas, só `lower.rs`): faz exatamente esse shader traduzir para 32 lanes (reserva por atômico de LDS, LDS cheio); "nada que traduzia antes muda". Melhor primeira candidata.
- #348 (+3.137, `VICTORY_WAVE_PAIRS=1`, desligado): forma "em par" (uma thread roda as lanes n e n+32) para ele e para a luz da água `6871d6e4b3ac9a10`.
- #1296 (+4.650, cada parte com switch): tradutor wave64 "dobrado"; o autor mediu numa RTX 5070 Ti: de 22 programas recusados para 1, 175 exatos; sombras em escada, rastro de pontos em cutscenes, barba e cabelo em retalhos e rosto preto somem.
- Sombras em cascata em escada: #281 (`VICTORY_WAVE_WIDE_AUTO`) ou a #1296.
- Manchas e NaN: #82 (`VICTORY_BVH_MISS`: plantas roxas sem a estrutura de ray tracing, mais `NAN_SCRUB`), #534 (cor NaN no compositor e HDR acima de 65504 virando preto). Nada disso existe na base hoje.
- Água: a luz da água está ligada na base, sem a correção dos slots (manchas de 16×16): #221 (pequena) ou #742 (+2.936, com a forma em par).
- Ray tracing: #1046 e #403 mexem no construtor da estrutura, que continua desligado e quebrado nesta base; grande.
- Distorção de calor e desfragmentação de decalques: nenhuma PR corrige; a #490 (fechada) mantém a distorção de fora.

**#822 testada (2026-11-28, fim da tarde; branch `nv-822` na worktree `C:\dev\VIctory-nv-822`, mantida):** aplicou sem conflito; 174 testes do tradutor passaram. No jogo (log `victory-nvidia-20261128-152440.log`), o `6b82bc7d22016cb5` passou a traduzir ("shader translated") e o pipeline dele foi feito. O usuário jogou essa partida, foi até a cidade e entrou na água: nenhuma queda (a janela foi fechada por ele). O tempo de frame não dá para comparar com a base (cena diferente): na cidade, 64–136 ms com 2.000–8.000 draws, com picos de 324 ms a 10.770 draws (22–36 ms por 1.000 draws, contra 17–18 na cela). O usuário achou a imagem normal: **mesclada** na `nv-ours` (fast-forward para a4e9893e), release e diag recompilados. Para voltar: tag `nv-ours-antes-822` e os exes `victory-antes-822.exe`.

**Nota de operação:** a fila da noite parou 6,5 h porque um `cargo test` do agente dos portes travou (o teste do porte 6) e o `run-nv` esperava não haver cargo rodando. Na próxima vez, rodar testes com `timeout` e a fila com limite de espera.

**O que está no caminho crítico (para quem retomar o item 8):** a thread de envio (a de 16,1 submissões por frame) trabalha ~79 ms por frame e sempre tem lista traduzida esperando (13,9 na fila em média, até 35); a tradução não é o gargalo. O tempo dela vai para write watches (~31,6 ms por frame), movimentos (10,9 ms), espera pelo lock da submissão (9,1 ms) e o resto das submissões (~55 ms dentro delas). O porte do `known.rs` (item 5) não tocou essa parte. Próximo passo barato: um balde por thread em `LOCK_WAITS` e um perfil (`VICTORY_PROFILE`) só dessa thread.

## Ordem sugerida

1 → 2 → 3 → 4 → 5/6 (medir cada um com A/B na mesma rodada) → leva de imagem (9–12, uma reconstrução só do cache) → os pequenos.

## Hipóteses estruturais e três diagnósticos (2026-11-28, fim da tarde)

Pedido do usuário: ganhos de ordem de grandeza, não de milissegundos. Três pesquisas só de leitura (código da `nv-ours`, projetos similares, plataforma e comunidade) e três diagnósticos medidos. Base: `nv-ours` a4e9893e, Series S, DLSS quality + FSR 3, cena da cela (~4.450 draws, 79 ms de mediana).

### O teto (pesquisa)

- **Não há ordem de grandeza em fps nesta CPU.** O i7-8700 tem ~70–75% do throughput do chip do console (Cinebench R20 multi: 3.547 contra 4.834 do Ryzen 7 4700G, mesmo Zen 2 com 8 MB de L3). Com camada de custo zero, o piso estimado é ~26–45 ms, conforme a CPU do próprio jogo seja 142 ou 250 ms por frame.
- **Comunidade:** o mesmo i7-8700 com RTX 5070 Ti faz 68–72 ms (nvidia1#657); os nossos ~78 ms são o estado da arte desta CPU. Os melhores relatos (~37–40 ms) são de i5-13600K + RTX 4080 (fxceless#1268) e 9900X3D + RTX 5080 (fxceless#1379). Trocar um Ryzen 5 3600 por um 5800X3D deu 61 → 44 ms (nvidia1#159).
- **A ordem de grandeza está no custo da camada:** ~550 ms de CPU por frame contra ~157 ms do jogo. Só 13 MB sobem e 13 MB voltam por frame; para achá-los a camada faz ~21,7 mil refreshes sobre 16,5 GB nominais e consulta o write watch sobre 9 GB. O custo é de descoberta, não de cópia.

### Hipóteses, da maior para a menor (ganhos estimados, não medidos)

1. **Endereço como identidade:** espelho da memória do jogo na VRAM indexado por endereço (modelo da `SharedMemory` da Xenia e das janelas esparsas do XCL), com constantes lidas pelo shader por endereço (o `USER_VIEW_BIAS` já existe em `victory-shader/src/emit/shader.rs:87`). Elimina o bind completo a cada draw. Tradução 410 → 60–100 ms de CPU; frame ~76 → ~45–50 ms junto com a 2. Risco alto, refaz o cache de shaders, 3–5 mil linhas.
2. **Tirar os guards do caminho de escrita do jogo:** classificar a memória por uso, vigiar só onde a escrita da CPU importa, hash por bloco para o que a placa escreve. No XCL a varredura caiu de 10 para 0,8 ms por submissão.
3. ~~**Fechar o porte 1** (constantes no lugar, −10% já medido)~~ **Descartada pelo usuário em 2026-11-28** ("não gosto dela"); não propor de novo. O diagnóstico 3 fica só como registro.
4. **Descritores como valores** (heap global, índice dentro do descritor do console, como no XCL): elimina o espelho slot a slot (250 mil slots olhados para 10 mil espelhados por frame). ~60 ms de CPU, fora do caminho crítico. Atenção ao limite de 1 milhão de descritores da NVIDIA.
5. **Trocar a CPU.**

**Derrubadas:**
- **Memória toda no lugar** (`OpenExistingHeapFromAddress`): resultado negativo repetido em NVIDIA discreta (fxceless#1387, Marvisak#3777, nvidia1#1223). A placa lê pela PCIe, os frames ficaram 2–3× mais lentos e `VirtualProtect` falha nessa memória. Só serve para dados pequenos e quentes, como o anel de constantes.
- **Frames em voo:** as submissões já vão à frente (0 ms de espera pela placa no log); o cabeçalho de `host.rs:4-6` está desatualizado.
- **Listas no formato do console:** a chamada do jogo já só anota palavras (`list/thin.rs`); o custo é o bind.
- **Fusão de draws indiretos:** derrubada pelo diagnóstico 2.

### Diagnóstico 1: perfil das threads (`VICTORY_PROFILE`, 120 s no mundo, log `victory-nvidia-20261128-155712.log`)

Arquivo `ferramentas\prof-list-1.txt`; leitor novo `ferramentas\prof.py` (nomes pelo PDB; `--threads`, `--drop`, `--callers`). O perfil não mudou o tempo de frame (79 ms).

- **As 8 `victory-list` ficam ociosas 50% do tempo** (esperando lista). Em média 3,98 estão ocupadas: ~314 ms de thread por frame.
- **Do tempo ocupado:**
  - `State::bind` 76,5% (~240 ms), quase todo por `execute_indirect` (62,6%);
  - criar views por lista, `HostHeap::make_listed`, 28,4% (~89 ms), com `make_twinned` 14,4% e `buffer_srv` 9,8%;
  - `draw::readable` 20,2% (~63 ms), `shadow::lookup` 8,1%;
  - dentro do driver da NVIDIA e do D3D12 (criação de views, `CopyTextureRegion`, `Close`) ~27% (~85 ms);
  - espera em mutex 12,2% (~38 ms). O maior é o de `host::retire_resource`, chamado por `HostHeap::keep`: 5,6% (~18 ms). Depois `resource::texture_at` e `HostHeap::dynamic`, 1,5–1,8% cada.
- **Conclusão:** ~40% da tradução é fazer e aposentar views do host a cada draw, e 20% é perguntar se cada buffer está legível. É o que as hipóteses 1 e 4 eliminam. O mutex de `retire_resource` é um corte barato (~18 ms de thread, não de frame).
- **Thread de envio:** ocupada ~93%; 91% dentro de `Host::submit`. Refreshes (`shadow::wide`) 25,7% (~20 ms por frame), consulta ao write watch (`watch::ask_once`) 12% (~9,5 ms), lock dos guards 3,9% (~3 ms).
- **Em aberto, e importante para o teto:** as 50 threads do jogo somam 401 s de CPU em 120 s pelo `GetThreadTimes` (3,3 núcleos), mas 85% das amostras delas estão em `NtWaitForSingleObject` e só 4,3% em código do jogo. As duas medidas não concordam, e a conta do ETW de 2026-11-26 dava ~2,3 núcleos. Não sei qual está certa; um ETW com trocas de contexto resolve. Se a amostragem estiver certa, o jogo pede bem menos CPU do que se supunha e o teto sobe.

### Diagnóstico 2: custo na placa com o `replay` (frame capturado em `C:\dev\victory-replay\capture-1`, 4,6 GB)

- **A base `nv-ours` não consegue capturar:** a captura fica parada 85 s copiando a memória da placa e o watchdog do jogo derruba a partida em `+0x23cf683`. Foi preciso portar o `VICTORY_NO_WATCHDOG` (item 1 da lista acima) numa worktree à parte: `C:\dev\VIctory-nv-diag`, branch `nv-diag`, módulo novo `crates/victory-loader/src/watchdog.rs` + 3 linhas em `lib.rs` e `windows.rs`, **sem commit**. Com ele a partida também não caiu na inicialização (uma partida só; as duas anteriores sem ele caíram na primeira tentativa).
- **Frame capturado:** 43 submissões, 300 listas, 4.606 comandos de desenho.
- **O frame inteiro custa 36,2 ms na placa** com as submissões uma atrás da outra (mediana de 7; `ferramentas\replay-base.txt`). Por tipo: dispatches de compute 12,97 ms (2.564); draws indiretos de malha 6,59 ms (3.286, **~2 µs cada**); dispatches indiretos 4,56; draws 3,26; cópias PC → placa 1,69; nossos passes de hash e comparação 0,93; nossos clamps 0,77; barreiras 0,59.
- **Com 2 ms de pausa depois de cada submissão** (`--pace 2`): 31,4 ms ocupados; com `--awake`, 32,1. A placa não fica mais lenta por receber o trabalho espaçado, e manter os clocks altos não muda nada.
- **Conclusões:**
  - fundir draws indiretos **não vale**: os "~15 µs por draw" das notas antigas não se confirmam (são ~2 µs);
  - os nossos passes na placa (hash, comparação, clamp) somam 1,7 ms: não há o que cortar ali;
  - a placa permite ~28–30 fps reais nesta cena, antes de DLSS, geração de frames e do trabalho da outra fila (4.612 listas não capturadas). Hoje o limite é só a CPU.
- **Para usar de novo:** `victory.exe replay C:\dev\victory-replay --loops 7 --timing detailed` (com `VICTORY_CACHE_DIR`); carregar leva ~4 min (pipelines 158 s). Experimentos prontos: `--skip-clamps`, `--batch-clamps`, `--skip-hash-passes`, `--one-submit`, `--buffers vram|sysmem`.

### Diagnóstico 3: as palmeiras com o porte 1 (só evidência existente; não reproduzido aqui)

- **Causa já provada na origem:** o commit 0fb10e73 (coolfox 2652705a, eaad2f1f, 76c4a286) registra que o lote de clamp lê os argumentos indiretos antes dos passes de culling do jogo que os escrevem, quando a placa lê a memória no lugar (rodadas pop-5, pop-11 a pop-13 deles). Abrir o lote depois do último shader que pode gravar não bastou (pop-15); só o clamp sozinho, sem lote, resolveu, e é isso que custa os +7 ms.
- **Segundo suspeito, não verificado:** com o porte 1 ligado, o log `090015` mostra por frame 9.066 fills (3,1 MB) e **6 cópias de buffer do jogo (36,7 KB) feitas na CPU** sobre a memória no lugar. O `port.rs:46-51` assume que essas leituras não dependem do que uma submissão em voo escreve.
- **Caminho para um conserto barato:** o diagnóstico 2 mostra que os clamps custam só 0,77 ms de placa no frame; os +7 ms do clamp sozinho são de CPU ou de ordem das submissões, não de placa. O `replay --batch-clamps` contra `--skip-clamps` nesta captura diz onde está o custo, sem o jogo. Confirmar a imagem exige alguém jogando a cutscene do barco.

### Próximo passo sugerido

1. Decidir sobre o `NO_WATCHDOG` na `nv-ours` (já está pronto na `nv-diag`; a queda de inicialização é o defeito conhecido da base).
2. ETW com trocas de contexto para fechar a conta de CPU do jogo: define se o teto é ~45 ms ou bem melhor.
3. Protótipo da hipótese 1 só para buffers de constantes (leitura por endereço no shader), medido com A/B: é o menor passo que ataca os ~40% de criação de views.

O porte 1 (hipótese 3) saiu da fila por decisão do usuário.

## Protótipo da hipótese 1, só constantes (2026-11-28, noite)

Worktree `C:\dev\VIctory-nv-addr`, branch `nv-addr` (3 commits locais sobre `nv-ours` a4e9893e: 9867a02c `VICTORY_NO_WATCHDOG`, 091fc7b4 e b68ecc6d o protótipo). Switch `VICTORY_ADDR_CONSTANTS=1`, desligado por padrão; 433 linhas no total, ~360 do protótipo. Notas do subagente: `ferramentas\addr-proto.md`. Nada mesclado na `nv-ours`.

**Resultado [V, conferido pelo `speedstat.py`]: 80 → 73 ms de mediana na cela (−8 a −9%), 18 → 16 ms por 1.000 draws.** Logs `victory-nvidia-20261128-182346.log` (desligado) e `...-183831.log` (ligado), mesmo exe, Series S + DLSS quality + FSR 3, caches separados em `C:\dev\victory-cache-nv-addr`. Abaixo do critério de protótipo (~10%), acima do critério de merge (5%).

- **Como funciona:** o CBV de tabela vira leitura crua num root SRV; o host liga o endereço do CB na cópia de placa do heap de 174 MB do jogo (que já existia, atualizada por `Refresh` a cada submissão). 100% dos CBs de tabela (~14,4 mil/frame) foram por endereço, fallback 0.
- **De onde veio o ganho:** da thread de envio (77,5 → 70,5 ms): fills por frame 9.850 → 227, planejamento dos fills na placa 9,0 → 1,2 ms. **A tradução nas `victory-list` não barateou** (428 ms somados nas duas): o caminho direto custa o mesmo que refazer a tabela. A hipótese "ler por endereço elimina o `bind`" não se confirmou nesta forma.
- **O que sobra:** 6,8 mil tabelas/frame ainda refeitas por estarem além do heap do host (limite de 1.000.000 de views da NVIDIA). Isso é a hipótese 4 (descritores como valores), não a 1.
- **Chave do cache:** inclui o hash dos fontes do tradutor (`shader_cache.rs:59`); qualquer mudança em `victory-shader/src` troca todas as chaves, mesmo com o switch desligado. Mesclar isto na `nv-ours` refaz o cache de shaders.
- **Falha da primeira versão (091fc7b4):** placa removida aos 3,3 min de mundo (`0x887A0006`, log `...-173257.log`); causa provável (não provada) o `Refresh` arredondado a 64 KiB passando por cima de escritas de shaders em voo. A b68ecc6d (refresh só dos bytes do CB) rodou 38 min sem erro.
- **Não verificado:** qualquer cena além da cela (exterior, vegetação, água, cutscenes, skinning); a leitura crua não tem fim de view (offset além do CB lê vizinho em vez de zero); testes só com o switch desligado (295 + 514 passaram); imagem comparada a olho num único par de frames.

**Conclusão:** não seguir para a reforma completa da hipótese 1 por este caminho. Opções em aberto (decisão do usuário): (a) manter só o switch pelos −8–9%, depois de validar exterior e cutscene; (b) atacar as tabelas além do heap (hipótese 4), que é onde o `bind` de fato está.

## Hipótese 4 (descritores como valores): encerrada na fase de desenho (2026-11-28, noite)

Worktree `C:\dev\VIctory-nv-desc`, branch `nv-desc` (um commit local, 9ae30059, 389 linhas só em `victory-gpu`, sobre a `nv-addr`). Notas do subagente: `ferramentas\desc-proto.md`. Nada mesclado.

**A medida que fecha a questão [V]: o tempo de frame quase não responde à CPU das `victory-list`.** Carga artificial de +53 ms de tradução por frame (`VICTORY_DESC_LOAD`, A/B em fases de 20 s na mesma rodada, log `victory-nvidia-20261128-194123.log`) custou +1,0 ms de frame e 0 ms na thread de envio. Logo, eliminar toda a criação de views (~75–85 ms de thread) daria ~1,5 ms (~2%) no melhor caso [inferência]. Isso derruba também o que restava da hipótese 1: **otimizar a tradução não baixa o frame nesta máquina; o caminho crítico é a thread de envio (~70 ms).**

- **Por que "além do heap":** o heap de views do jogo tem 1.245.184 slots; na NVIDIA o host espelha 737.855 (1.000.000 − 262.144 dinâmicos; `descriptor\host.rs:1875/1959/2024`). O anel de tabelas por draw do jogo anda por igual nos 507 mil slots de fora, 23–27 mil slots distintos por frame; 56% trocam de registro a cada uso.
- **Desenhos avaliados:** remapear não cabe (507 mil slots em uso contra 262 mil livres); índices no shader passam de 2.500 linhas e refazem todo o cache; cache de tabela por conteúdo acerta só 26%. Nenhum alivia a thread de envio.
- **O que foi implementado:** `VICTORY_DESC_VALUES=1` (pula tabelas que ninguém lê, ~2.650/frame): −0,6 ms pareado (−0,8%, ruído); rodada separada 75 ms contra 73 da referência. Abaixo do mínimo de 5%: não mesclar por desempenho. Ficam na branch os diagnósticos `VICTORY_DESC_CENSUS=1` (caro) e `VICTORY_DESC_LOAD=<ns>`.
- **Com o ADDR ligado o custo só mudou de lugar** (`make_listed` 13,9% + `mirror` 13,2%): por isso o protótipo da hipótese 1 não barateou a tradução.
- Só a cela foi testada; sem quedas em ~55 min; testes passaram com os switches desligados e ligados (nenhum cobre o caminho novo).

**O que sobra:** a thread de envio — refreshes ~19 ms em ~9–10 mil passos, write-watch ~10 ms, cópias na placa ~11–14 ms. Isso é a hipótese 2. **Regra daqui em diante:** antes de otimizar qualquer coisa fora da thread de envio, repetir o teste de carga artificial para ver se o frame responde.

## A `nvidia1/main` de 2026-11-28 medida de ponta a ponta (noite)

Fetch de 2026-11-28 à noite: `origin` (Marvisak) parada desde 26/11; `nvidia1/main` em d4b5d517, 263 commits à frente da `nv-ours` (que tem 5 que eles não têm: `fc9f6b53` memória do PC/`ram.rs` e 4 do tradutor, local-waves dos wave64 de LDS de 32 KiB). Worktree `C:\dev\VIctory-nv-up`, branch `nv-up` = `nvidia1/main` + cherry-pick local do `VICTORY_NO_WATCHDOG` (sem ele a rodada de cache frio cai no watchdog do jogo, `+0x23cf683`). Cache próprio `C:\dev\victory-cache-nv-up`. Series S + DLSS quality + FSR 3, cela.

| Rodada | Log | WARM mediana | ms/1000 draws |
|---|---|---|---|
| `nv-ours` (referência) | `...-182346.log` | 80 ms | 18 |
| `nv-up`, padrão | `victory-nvidia-20261128-205342.log` | 80 ms | 18 |
| `nv-up` + `WIDE_CHUNK=8`, `ASK_FIRST=1`, `WAIT_SPIN=200`, `PLACED_FILLS=1` | `...-210734.log` | 79 ms | 18 |

**Conclusão [V]: nenhum ganho de tempo de frame nesta máquina**, nem no padrão nem com os switches novos da thread de envio (1 ms é ruído entre rodadas). Atualizar a base não vale por desempenho; pode valer pelas correções (texturas verdes/pretas em 8 GB c9c53541, plantas roxas 0721b910, stutter da biblioteca de pipelines a162ae7f). Na `main` deles 5 linhas "shader does not translate ... no wave32 lowering for this wave64 program" (compute; draws descartados): provavelmente o que os nossos 4 commits de tradutor cobrem [não conferido hash a hash]. Sem quedas nem erro de placa em 3 rodadas (~40 min). `belobug` e `avatarmanz` não respondem mais ao fetch (pedem login).

## Hipótese 2 (thread de envio): diagnóstico e protótipo (2026-11-28/29, noite)

Worktree `C:\dev\VIctory-nv-submit`, branch `nv-submit` (sobre a `nv-up`; 2 commits locais, 331 linhas, tudo desligado por padrão: dd67c4a8 `VICTORY_SUBMIT_SWEEP`/`VICTORY_SUBMIT_LEAN`, 62d5ca87 `VICTORY_SUBMIT_OWN_CORE`). Notas do subagente: `ferramentas\submit-proto.md`; ferramentas novas `proftree.py`, `abx.py`, `cyc.py`, `ww.py`; perfil `prof-submit-1.txt`. Nada mesclado.

**Resultado [V, WARM conferido]: nenhum candidato chega a 10%.** Melhor caso: 81 → 78 ms entre rodadas separadas (−3,7%; logs `...-233012` desligado, `...-234403` ligado); pareado, `LEAN` + `OWN_CORE` média −4,6 ± 1,2 ms (−5,5%), mediana −1,7 ± 1,0 (−2,3%).

- **A thread de envio responde 1:1** (carga de +3,8 ms → +3,9 ms de frame; `GUARD_HOT` +37,5 → +36,9). É trabalho serial, não espera: placa 0,0–0,2 ms, locks ~2,5, auxiliares ~2,7.
- **A conta por frame (~72–75 ms):** refreshes 14–20; cópias na placa ~10 + envio 3; write-watch 8,6 (quase tudo dentro de `GetWriteWatch`); planejamento dos passos 6,5–9; fills 7; sweep 6 de média; bytes sob voos 4,5.
- **Tirar os guards piora:** `GUARD_HOT=200` +37 ms; com comparação (`SEND_CHANGED`) +18 ms (130–180 MB comparados por frame para 3 MB subirem). Encolher as faixas do write-watch daria ≤ ~2 ms.
- **Por que os switches do fork não ganharam:** `ASK_FIRST` só adianta 2,0 dos 7,8 ms; `WIDE_CHUNK` não ajuda porque as 4 `victory-wide` já ficam 89% ociosas e esbarram no mutex `GUARDS`; `WAIT_SPIN` ~1 ms; `PLACED_FILLS` contador 0 na cela.
- **O sweep da base nova:** a `nvidia1/main` é ~4 ms mais rápida na mediana que a `nv-ours` (74,7 contra 78,5), mas o `slot_evict` dela olha 1 milhão de slots (um lock cada) uma vez por segundo na thread de envio, 55–85 ms de uma vez, soltando 0 texturas: um frame por segundo de 110–160 ms, e a média volta a 80. Na `nv-ours` o sweep custava 0,7 ms/frame. **Os "80 ms" do `speedstat.py` são média por linha de 1 s, não mediana de frames.** O `LEAN` (olhar em pedaços nos auxiliares + espera de 2/4/8/16 s quando nada é solto) leva o frame mais longo de 142 para 103 ms.
- **`OWN_CORE`: não ligar** (mediana −2,3 ms mas tradução +33 ms e p90 +5).
- **CPU do jogo, discrepância fechada sem ETW:** `QueryThreadCycleTime` confirma o `GetThreadTimes`: o jogo gasta 3,4–3,5 núcleos, o processo 8,8 lógicos de 12; máquina saturada. O jogo espera ~32 ms por frame no present; abaixo de ~42–45 ms de thread de envio o limite passa para ele [I].
- **Não verificado:** `LEAN` andando no mundo (atraso de até 16 s do `slot_evict` sob pressão real de VRAM); imagem só em cutscene, instantes diferentes; uma falha intermitente em `watch::tests::faults_that_take_no_lock_tell_the_same` (1 em 4 rodadas completas; não conferida na base sem os commits); uma partida travou na inicialização (`...-224952`); por que a base nova acha 51,8 mil texturas "ociosas" a cada olhar.

**Balanço das hipóteses estruturais:** 1 → −8–9% (só `ADDR_CONSTANTS`, pela thread de envio); 3 descartada pelo usuário; 4 encerrada; 2 sem alvo ≥10%. O que há de concreto: `ADDR_CONSTANTS` (−7 ms, `nv-addr`, base antiga) + `LEAN` (−3 a −5 ms de média e sem soluço de 1 s, `nv-submit`, base nova) ≈ −12% se somarem [I, não medido junto, e estão em bases diferentes]. Não há ordem de grandeza nesta CPU.

## `ADDR_CONSTANTS` + `SUBMIT_LEAN` juntos na base nova (2026-11-29, madrugada)

Worktree `C:\dev\VIctory-nv-both`, branch `nv-both` = `nv-submit` (nvidia1/main d4b5d517 + `NO_WATCHDOG` + `SUBMIT_*`) + cherry-pick dos dois commits do `ADDR_CONSTANTS` da `nv-addr` (dois conflitos pequenos, em `draw.rs` e `shader_cache.rs`; a base nova já tem um `place_constant` antes do fill, mantido). Cache `C:\dev\victory-cache-nv-both`. Testes com tudo desligado: `victory-shader` 348/0, `victory-gpu` 605+1/0. Nada mesclado na `nv-ours`, nada enviado.

| Rodada (12 min, cela, Series S + DLSS quality + FSR 3) | Log | WARM mediana | ms/1000 draws | janelas de 3 min |
|---|---|---|---|---|
| `nv-both`, `ADDR_CONSTANTS=1` + `SUBMIT_LEAN=1` | `victory-nvidia-20261129-003353.log` | **70 ms** | 16 | 76 / 70 / 70 / 68 |
| aquecimento da mesma configuração (14 min) | `...-001802.log` | 70 ms | 16 | |
| `nv-submit`, tudo desligado, logo em seguida | `...-004748.log` | **76 ms** | 17 | 80 / 75 / 75 / 74 |
| mesma configuração desligada, horas antes | `...-233012.log`, `...-205342.log` | 81 / 80 ms | 18 | |

**Resultado [V]: −8% contra a referência da mesma hora (76 → 70 ms); −12–13% contra as referências de mais cedo (80–81).** A referência desligada variou 76–81 ms entre rodadas do mesmo exe na mesma noite, então o ganho honesto é "entre 8% e 12%", não um número só; duas rodadas ligadas deram 70 as duas. Passa do mínimo de merge (5%); está no limite do critério de protótipo (~10%). Sem quedas nem erro de placa em 3 rodadas (~40 min). Contadores com o ADDR ligado iguais aos da base antiga (~14,4 mil CBs por endereço, fills ~234/frame, fallback 0).

**Não verificado:** só a cela, parado; nenhuma área externa, vegetação, água ou cutscene com os dois ligados; `LEAN` sob pressão real de VRAM andando no mundo; imagem não comparada nesta combinação; a rodada desligada foi do exe da `nv-submit`, não do da `nv-both` (os caches têm chaves diferentes); a `main` deles andou mais 139 commits depois de d4b5d517 (tradutor), não incluídos; os nossos 4 commits de tradutor e o `ram.rs` não estão na `nv-both`.

**Próximo passo sugerido (decisão do usuário):** jogar com a `nv-both` e os dois switches ligados em área externa e numa cutscene com vegetação; se a imagem estiver certa, vira candidata a nova base de jogar (falta reaplicar os 5 commits nossos ou conferir se a `main` nova deles já cobre os shaders wave64).
