# Hipótese 2, "tirar trabalho da thread de envio" (2026-11-28, noite)

Worktree `C:\dev\VIctory-nv-submit`, branch `nv-submit` (a partir de `nv-up` 20d668fd = `nvidia1/main` d4b5d517 + `VICTORY_NO_WATCHDOG`).
Cache `C:\dev\victory-cache-nv-submit` (cópia de `...-nv-up`; nada em `victory-shader` mudou, as chaves são as mesmas).
Notas correntes do subagente; o resumo fica no fim. [M] = medido, [I] = inferência.

## Ferramentas novas (em `ferramentas\`)

- `proftree.py`: árvore de chamadas do `VICTORY_PROFILE` a partir de uma função, com o módulo do topo da pilha por nó
  (`--root "Host::submit" --depth 7 --min 0.5`). Usa o `Symbols` do `prof.py`.
- `abx.py <log> [min_draws]`: fases do `VICTORY_AB` com a conta da thread de envio por fase (mediana das linhas por segundo dentro de cada fase)
  e a diferença pareada de cada número contra a fase "nenhuma" da mesma volta.
- `prof-submit-1.txt`: perfil de 120 s na cela (380–500 s), exe `C:\dev\VIctory-nv-up\target\diag\victory.exe`, log `victory-nvidia-20261128-214139.log`.

## Fase 1: diário

### Perfil da thread de envio (`prof-submit-1.txt`, 11.232 amostras em 120 s, frame ~76 ms de média) [M]

- A thread nunca fica ociosa: 100% das amostras dentro de `Lane::serve` → `go`; só 0,2% na espera por trabalho. CPU da thread: 91,9 s em 120 s (76,6%);
  o resto (~23%, ~17 ms/frame) é bloqueio dentro do próprio trabalho (helpers, locks, kernel).
- Topo da pilha: 40,3% rodando código nosso; 39,1% em `ntdll` (syscalls e esperas); 11,0% dentro do driver da NVIDIA; 3,8% `win32u` (kernel gráfico); 3,2% memcpy; 1,8% `d3d12core`.
- Árvore (em % das amostras; ×0,76 = ms por frame):

| Onde (função, arquivo:linha na `nv-submit`) | % | ms/frame | O que é o topo |
|---|---|---|---|
| refreshes de cópias: `Batch::refresh_front` + `flush` (`host.rs:9301`, `:9469`) → `shadow::wide_each_from` | 18,8 | 14,3 | `update_free` 7,5 (dos quais 3,1 esperando o mutex `GUARDS`, `watch.rs:1976`); `nothing_new` 3,0; texturas 2,6; **espera pelos helpers 3,6** |
| write watch: `watch::ask_once` + `ask_rest` (`watch.rs:631`, `:750`) | 12,3 | 9,3 | 10,8 dentro de `GetWriteWatch` (`kernel_written`, `watch.rs:342`): kernel |
| **`host::sweep` (`host.rs:461`) → `resource::let_go_idle` → `slot_evict` → `descriptor::evictable_slots`** | 9,0 | 6,8 | CPU nossa (7,4); 5,6 em `evictable_slots` (um lock por slot, 1 milhão de slots) |
| passos feitos na placa: `card_steps::take_steps` + `cut_for` | 6,5 | 4,9 | CPU nossa + driver (gravar a lista) |
| `Vec::retain` com `nothing_new`/`merge_under_writes` (refreshes "sabidamente iguais" e bytes sob voos) | 3,9 | 3,0 | CPU nossa |
| `Host::submit`, corpo (inlines): `ExecuteCommandLists` e o que foi embutido | 21 | 16 | driver 6,2; `win32u` 2,4; código nosso 4,3 |
| cópias na placa: `send::take`, `card_dirty`, `Own::record`, `Close`, `Reset` | ~6 | ~4,5 | driver ~2,5 |
| present (`present_planes`) | 3,7 | 2,8 | |
| `Lane::unfold`/`take_along` (tirar da fila, juntar partes) | 3,0 | 2,3 | |
| alocador (`copystat::realloc`/`alloc`, o alocador contado do build diag) | 4,8 | 3,6 | heap do Windows; parte é custo só do build diag |
| `std::thread::available_parallelism` (chamado a cada `shadow::wide`, `shadow.rs:1769`) | 1,0 | 0,8 | syscall à toa |

- **Achado novo: o sweep.** `sweep()` roda uma vez por segundo (`host.rs:461`), e com a placa acima da linha (7.394 MB em uso de 7.108 de orçamento, sempre nesta máquina)
  o `slot_evict` (`resource.rs:2928`, pilha de memória, `VICTORY_SLOT_EVICT=1` no launcher) olha **todos os slots de descritor** (`HostHeap::slots_showing`, um mutex por slot)
  para achar texturas ociosas. São ~70–90 ms de uma vez só, na thread de envio: **um frame por segundo sai com 110–160 ms** (`frame_times`: mediana 70–71 ms, o mais longo 110–162)
  e a média sobe ~6–7 ms. Nas linhas do log da cela nada é solto ("13653 let go" parado): o olhar é em vão.
  O "80 ms" das notas é a **média** por linha de 1 s (`speedstat.py`); a **mediana** dos frames é ~70–75 ms.
- **As 4 `victory-wide` (helpers) ficam 89% ociosas** (`Condvar::wait`); do que fazem, metade é `update_free` e 2,5% é espera pelo mesmo mutex `GUARDS`.
  A thread de envio faz ela mesma a maior parte dos refreshes.

### Conta da thread de envio pelas linhas do log (mediana das fases sem nada ligado, log `victory-nvidia-20261128-215446.log`) [M]

72,2 ms nas submissões por frame (28 submissões, 16 enviadas à frente): planejamento dos passos na placa 8,5; registros dos heaps + sweep 5,5; write watch 8,6;
bytes do jogo sob voos 4,6; passos das listas 32,3 (refreshes 20,4 em 41 flushes de 9.032, 7.977 "sabidamente iguais"; cópias e fills 6,6); cópias na placa 9,6; envio 3,0; depois do envio 0,7.
Espera pela placa: 0,0–0,2 ms. Espera pelo lock de submissão: 0,1. O jogo espera 32,6 ms por frame nos presents (fila cheia).
A placa fica sem nada nosso na fila 34,7 ms por frame, 33,8 deles com a thread de envio trabalhando.

### Sensibilidade 1: `VICTORY_GUARD_HOT=200` em A/B (exe da `nv-up`, log `victory-nvidia-20261128-215446.log`, 17 voltas de 20 s) [M]

`GUARD_HOT` (do fork, desligado por padrão) deixa aberto, sem guard, o bloco que o jogo escreve de novo e de novo; o bloco passa a contar como escrito a cada pergunta.
- **Piorou muito: +36,9 ms de frame (mediana pareada), ×1,49 por 1.000 draws.** Thread de envio +37,5 ms (refreshes +23,1, cópias na placa +13,0, fills +8,0);
  "mudando proteções" caiu só 6,9 ms (todas as threads).
- **Serve de teste de sensibilidade: +37,5 ms na thread de envio = +36,9 ms de frame (mediana), +38,6 (média). Resposta 1:1.**
- Conclusão: tirar os guards "deixando aberto e copiando sempre" é pior que o guard. Só valeria com comparação barata no lugar da cópia (não existe pronta).

### `GetWriteWatch`: o custo vai com a faixa ou com as páginas achadas? (microbenchmark `ww.py`, processo de uma thread só) [M]

174 MB, reset ligado: 304 µs com 0 páginas escritas, 367 µs com 1.000; 100 MB: 176 → 222 µs; 16 MB: 37 → 72 µs. Ou seja ~1,7 µs por MB perguntado e, sem outras threads, ~0,05 µs por página achada.
No jogo: 215 perguntas sobre 1.400 MB e ~2.000 páginas achadas por frame em 7,8 ms. Pela faixa seriam ~2,4 ms; os outros ~5,4 ms (~2,7 µs por página) são o reset das páginas escritas
num processo de 160 threads (invalidar a TLB nos outros núcleos) [I]. Encolher as faixas perguntadas daria no máximo ~2 ms; o resto só some deixando de usar o write watch nas páginas quentes,
e a sensibilidade 1 mostra que "contar como escrito sempre" sai muito mais caro.

### O outro lado: a CPU do jogo (discrepância aberta das notas) [M]

`cyc.py` (novo): por thread, `QueryThreadCycleTime` (ciclos exatos) contra `GetThreadTimes` (por tick), 30 s na cela, log `victory-nvidia-20261128-221226.log`.
(Nesta medida o script calibrou mal o TSC, 1,87 GHz; os números abaixo estão refeitos com os 3,19 GHz do i7-8700. O script agora lê o MHz nominal do registro.)
- Processo inteiro: 8,83 núcleos lógicos ocupados de 12 pelos ciclos, 8,84 pelo `GetThreadTimes` (user 7,37 + kernel 1,47). **As duas contas batem.**
- Threads do jogo (49): 3,51 núcleos (ciclos) / 3,38 (`GetThreadTimes`); `victory-list` 2,62 / 2,67; `victory-submit` 0,70 / 0,71; `victory-wide` 0,39 / 0,42.
- **Conclusão: o `GetThreadTimes` está certo; o jogo gasta mesmo ~3,4–3,5 núcleos (~260 ms de CPU por frame de 75 ms).** Os "85% das amostras em `NtWaitForSingleObject`" do perfil não medem CPU:
  no perfil novo as threads de trabalho do jogo aparecem 92–94% na espera (chamada de `+0x221c3c2` e `+0x43c421e` da imagem) e mesmo assim somam 24% de um núcleo cada;
  uma thread acordada que ainda não ganhou núcleo aparece com o topo na espera [I]. Com 8,8 lógicos ocupados em 6 núcleos físicos, a máquina está saturada: todo núcleo físico tem dono.
- No perfil, as faltas de guard nas threads do jogo (`watch::install::on_write`: `NtQueryVirtualMemory` 1,9%, `NtProtectVirtualMemory` 0,5–0,6%, lock 0,6%) somam ~3% das amostras delas,
  ~0,4 núcleo [M por amostras]. Hoje não é o que limita (o jogo espera 32 ms por frame nos presents).
- O que limita depois da thread de envio [I]: o jogo espera ~32 ms por frame de ~75 no present porque a fila enche; o ciclo do lado dele é ~42 ms. Abaixo de ~42–45 ms de thread de envio o limite passa para o jogo
  (e para a tradução, que roda dentro desse ciclo). A placa não limita: 0,0–0,2 ms de espera por ela, ~56% ocupada.

### Sensibilidade 2: carga artificial e sweep pulado (exe da `nv-submit`, log `victory-nvidia-20261128-221226.log`, 8 voltas de 4 fases de 20 s) [M]

Diagnósticos novos (`crates/victory-gpu/src/host/submit_diag.rs`): `VICTORY_SUBMIT_LOAD=1` gira `VICTORY_SUBMIT_LOAD_US` (300) µs em cada submissão enviada à frente (+5,0 ms/frame na thread de envio);
`VICTORY_SUBMIT_NO_SWEEP=1` pula o `sweep()`; linha por segundo "submit extras per frame" e "submit sweep since the last line".

| Fase | thread de envio (soma das partes) | frame, mediana das fases | frame, média por linha de 1 s | p90 | jogo esperando no present |
|---|---|---|---|---|---|
| nenhuma | 77,8 ms | 80,5 | 85,2 | 102,0 | 31,1 ms |
| LOAD (+5,0 ms) | +3,4 | +2,45 | +4,6 | 111,7 | +4,2 |
| NO_SWEEP (−5,8 ms) | −4,5 | +0,15 | −2,7 | 90,5 | −5,6 |
| os dois | −2,6 | +0,75 | −2,3 | 97,3 | −2,3 |

- O sweep, medido por dentro: uma vez por segundo, **texturas 5–18 ms + `slot_evict` 55–85 ms** (dos quais 40–65 ms olhando os slots), 51,8 mil texturas "ociosas" procuradas, **0 soltas** (1 em toda a rodada).
- A mediana não vê o sweep (é um frame por segundo); a média vê: **−2,7 ms (−3,2%)** pulando-o, e o p90 cai de 102 para 90 ms.
  Resposta da média ao tempo tirado: ~0,5–0,7 (−2,7 de frame para −4,5 de thread). Parte do que sai volta noutros itens (refreshes +1,1, write watch +0,4 na fase sem sweep).
- A carga de +5,0 ms deu +2,45 ms (mediana) / +4,6 ms (média): resposta 0,5–0,9. Com 8 voltas o erro de cada diferença pareada é ~±1,5 ms.
- `asking_beside_planning`: do tempo do write watch (7,8 ms), só **2,0 ms** cabem ao lado do planejamento da mesma submissão.

### Por que os switches novos do fork não ganharam aqui (logs `...-205342.log` padrão e `...-210734.log` com `WIDE_CHUNK=8`, `ASK_FIRST=1`, `WAIT_SPIN=200`, `PLACED_FILLS=1`) [M, salvo onde marcado]

Thread de envio, mediana da segunda metade de cada rodada: 72,4 → 71,4 ms (write watch 8,6 → 8,6; refreshes 21,1 → 20,8; planejamento 7,6 → 7,2). Um a um:
- **`ASK_FIRST`** (a pergunta ao write watch começa ao lado do planejamento): 16 perguntas por frame começadas assim, 4,4 tiveram de perguntar mais depois; o tempo "asking the write watch" ficou igual (8,6 ms),
  porque a thread de envio espera a resposta no mesmo lugar. O contador novo `asking_beside_planning` diz o teto: só 2,0 dos 7,8 ms de pergunta cabem ao lado do planejamento da mesma submissão
  (as perguntas grandes e os planejamentos longos não caem nas mesmas submissões), e a passagem para outra thread custa a ida e a volta 16 vezes por frame [I].
- **`WIDE_CHUNK=8`** (refreshes em pedaços de 8 para os helpers): o gargalo dos refreshes não é a fila de pedaços. No perfil os 4 helpers ficam 89% ociosos, a thread de envio faz ela mesma a maior parte,
  e o que os helpers fazem esbarra no mesmo mutex `GUARDS` (3,1% das amostras da thread de envio e 2,5% das de cada helper esperando por ele). Juntar pedaços não muda quem trabalha.
- **`WAIT_SPIN=200`** (esperar acordada o fim dos helpers): a espera pelos helpers é 3,6% das amostras (~2,7 ms por frame em ~100 espalhamentos); o spin tira no máximo a latência de acordar, ~1 ms, que é o que apareceu (72,4 → 71,4).
- **`PLACED_FILLS=1`**: o contador dele ficou em 0,00 por frame nesta cena (nenhum fill atrás de cópia no lugar): não tinha o que fazer.
- **AVX2 nas comparações e `3055afdc`**: comparar/copiar não é o custo (13 MB sobem por frame; memcpy é 3,2% das amostras); o custo é descobrir (write watch 12%, locks, percorrer listas) e o que é serial.
- Em resumo: nenhum deles ataca um item que pese mais de ~2 ms na thread de envio desta máquina, e o que paraleliza tem pouco para paralelizar. A máquina tem os 6 núcleos físicos tomados
  (8,8 lógicos ocupados), então "mais threads ajudando" também disputa núcleo com a própria thread de envio [I].

## Fase 2: protótipos (todos desligados por padrão; `asked_for!`, lidos uma vez, e o `VICTORY_AB` liga e desliga em builds diag)

### O que foi implementado

1. **`VICTORY_SUBMIT_SWEEP=1`** (`host/submit_diag.rs`, `descriptor/host.rs` `HostHeap::slots_showing`, `resource.rs` `slot_evict`):
   - o olhar por todos os slots (`slots_showing`) em pedaços de 16.384 slots nos helpers (`shadow::wide_each`) e na própria thread; o resultado é ordenado por slot, igual ao de uma thread só;
   - o `slot_evict` que não soltou nada não olha de novo em seguida: espera 2, 4, 8, 16 s (`sweep_wait_ms`), e volta a 1 s assim que solta algo ou a placa cresce 64 MB (`SWEEP_GROWN`).
2. **`VICTORY_SUBMIT_LEAN=1`**: liga o 1 e conta os processadores uma vez só para os helpers (`shadow::wide_threads`, era um `available_parallelism` a cada espalhamento).
3. **`VICTORY_SUBMIT_OWN_CORE=1`** (`cores.rs` `submit_own_core`): a thread de envio sozinha num núcleo físico em qualquer processador com SMT (o fork só faz isso em Ryzen de dois CCDs com V-Cache):
   os sets padrão do processo saem dos dois lógicos do último núcleo e a thread de envio é posta no primeiro deles. Só agendamento; liga e desliga em tempo de execução.
4. Diagnósticos: `VICTORY_SUBMIT_LOAD`, `VICTORY_SUBMIT_NO_SWEEP`, linhas "submit extras per frame" e "submit sweep since the last line".

**Invariante de correção.** Nenhum dos três toca refresh, write watch, guards ou cópias: o que a placa lê é trazido em dia pelo mesmo código, na mesma ordem.
O `SUBMIT_SWEEP` só muda quem lê os slots (as mesmas leituras, cada slot sob o seu lock, com as threads de gravação escrevendo ao lado como antes) e quando o `slot_evict` roda;
soltar uma cópia continua pelo caminho de antes (slots voltam a nulo, a cópia é reconferida sob o lock, aposentada atrás das submissões). Com o back-off uma cópia ociosa pode ficar até 16 s a mais na placa; nenhuma sai que não sairia.

### A/B 3: `OWN_CORE` e `LEAN` (log `victory-nvidia-20261128-222906.log`, 9 voltas de 4 fases de 20 s) [M]

| Fase | sweep na thread | thread de envio | frame, mediana | frame, média por linha de 1 s | p90 | tradução (todas as threads) |
|---|---|---|---|---|---|---|
| nenhuma | 6,2 ms | 75,3 ms | 78,1 | 85,7 | 106,5 | 424 ms |
| OWN_CORE | 6,3 | −2,7 | −2,5 | −2,8 | 107,3 | +37 |
| LEAN | 1,0 | −3,1 | +1,2 | −5,7 | 95,7 | +8 |
| os dois | 1,2 | −5,6 | +0,2 | −1,4 | 102,5 | +49 |

- `LEAN`: o sweep na thread de envio cai de 6,2 para 1,0 ms por frame; a média cai 5,7 ms (−6,6%) e o p90 11 ms; a mediana não muda (+1,2, ruído). Na rodada anterior, pular o sweep inteiro deu −2,7 ms de média.
- `OWN_CORE`: −2,5 ms de mediana e −2,8 de média sozinho (−3%); a tradução fica 9–12% mais cara (as outras threads perdem 2 lógicos de 12). **Junto com o `LEAN` os dois não somam** (média −1,4, mediana +0,2):
  com 9 voltas o erro de cada diferença é ~±2 ms; nenhum dos dois efeitos está firme acima disso.
- Nenhuma queda, nenhum device removed.

### Incidente: partida travada na inicialização (log `victory-nvidia-20261128-224952.log`) [M]

Rodada 4 (`VICTORY_SEND_CHANGED=1`, `VICTORY_GUARD_HOT=200` em A/B): o processo parou 6 s depois de abrir, logo depois da linha "D3D12.X device", sem mais nenhuma linha de log,
janela sem responder, ~0,09 núcleo de CPU, 43 threads. Morto à mão depois de 3,5 min. É o ponto da queda de inicialização conhecida da base (`ESTADO.md`: 2 de 3 partidas, logo após o device D3D12);
nada do protótipo roda antes da primeira submissão e os dois switches da rodada são lidos na primeira falta/refresh [I: não há pilha]. Uma nova tentativa com a mesma configuração.

## Tabela da fase 1 (custo na thread de envio, resposta, desenho)

ms/frame: das linhas do log (mediana das fases "nenhuma", ~75–78 ms de thread por frame de ~78 ms de mediana / ~85 de média). Entre parênteses, pelo perfil.

| Custo | ms/frame na thread | Resposta do frame | Desenho possível | Linhas | Risco |
|---|---|---|---|---|---|
| Refreshes (`shadow::wide`, `update_free`, `nothing_new`) | 20–23 (14) | +23 ms de refresh com `GUARD_HOT` entraram 1:1 no frame [M]; tirar não foi medido | comparação barata por bloco no lugar do guard nos blocos quentes; memo de "nada novo" por pergunta | 600–1.200 | alto: é o caminho que decide o que a placa lê |
| Write watch (`ask_once`, `GetWriteWatch`) | 8–9 (9,3) | `ASK_FIRST` ≈ 0 [M]; teto de pôr ao lado do planejamento 2,0 ms [M] | perguntar numa thread adiantada, por submissão ainda na fila | 500–900 | médio/alto: a ordem das perguntas é o que garante "nada velho" |
| Planejamento dos passos na placa + fills (`card_steps`, `Batch::fill`) | 6,5–9 + 7 | −7 ms de frame já medidos com `VICTORY_ADDR_CONSTANTS` (protótipo anterior, outra base) [M] | já existe na `nv-addr`; portar para esta base | ~360 | médio; refaz o cache de shaders |
| Cópias na placa + envio (driver, `ExecuteCommandLists`, `Close`) | 10 + 3 (driver ~9) | não medido | uma thread só para mandar as listas, em ordem | 800+ (≈40 pontos de chamada) | alto: ordem na fila da placa |
| **Sweep (`slot_evict` olhando 1 milhão de slots, 1×/s)** | 6 de média (0 na mediana; um frame de +60–90 ms por segundo) | média −2,7 (pulando) e −5,7 (`LEAN`); mediana 0 [M] | **`VICTORY_SUBMIT_SWEEP`/`LEAN` (feito)** | 150 | baixo |
| Bytes do jogo sob voos (`merge_under_writes`) | 4,4–5 | não medido | — | — | — |
| Espera pelos helpers / núcleo dividido | 2,7 / ? | `WAIT_SPIN` ~1 ms [M]; núcleo próprio −2,5 ± 2 [M] | **`VICTORY_SUBMIT_OWN_CORE` (feito)** | 65 | baixo (só agendamento) |
| Espera pela placa, pelo lock de submissão, pelos voos | 0,0–0,2 cada | — | nada a tirar | — | — |

Nenhum candidato único passa de ~10% com custo de protótipo: os ~75 ms são oito itens de 3 a 10 ms (20 no caso dos refreshes), todos já trabalhados pelo fork.

### Sensibilidade 3: guards fora com comparação no lugar da cópia (`VICTORY_SEND_CHANGED=1` fixo, `VICTORY_GUARD_HOT=200` em A/B; log `victory-nvidia-20261128-225431.log`, 12–13 voltas) [M]

É a forma pronta mais próxima de "tirar os guards do caminho de escrita e achar o que mudou comparando": o bloco quente fica aberto e o refresh compara o que leu com o lado da CPU, dword a dword, e só marca o que difere.
- Com o `SEND_CHANGED` sozinho (fases "nenhuma" desta rodada): 84,8 ms de mediana e 90,8 de média, contra 78–80 e ~85 das outras rodadas de hoje (entre rodadas, sem par); thread de envio 83,8 ms;
  cópias na placa 16,5 ms (eram ~10), refreshes 26,1 (eram 20–23). **130–180 MB comparados por frame para 3 MB subirem, em ~100 mil pedaços.**
- `GUARD_HOT` por cima: **+18,1 ms de frame** (refreshes +21,9, fills +9,3; "mudando proteções" −15,2 ms somando todas as threads). Thread de envio +20,7 → frame +18,1/+18,4: de novo ~1:1 para cima.
- **Conclusão: nesta máquina, descobrir comparando custa mais do que o write watch e os guards custam.** A hipótese 2 na forma "sem guards, com comparação/hash por bloco" não tem alvo aqui com o que existe:
  o que os guards custam à thread de envio é ~4–6 ms por frame (mutex `GUARDS` 2,4 + proteger 1,3 + parte da espera pelos helpers) [M pelo perfil, soma I], e as duas tentativas de removê-los custaram +18 e +37 ms.

### As mesmas rodadas pelo efeito de cada switch com todas as fases da volta (`abx.py` novo: média das fases com o switch menos a das fases sem, por volta; média ± erro padrão) [M]

Rodada 2 (`...-221226.log`, 8 voltas completas):

| Switch | thread de envio (soma das partes) | frame, média da fase | frame, mediana da fase | p90 |
|---|---|---|---|---|
| `SUBMIT_LOAD` (+5,0 ms pedidos) | +3,8 ± 1,1 | +3,9 ± 1,5 | +3,2 ± 1,2 | +6,6 ± 2,5 |
| `SUBMIT_NO_SWEEP` (sweep −6,6) | −4,8 ± 1,5 | −4,7 ± 1,9 | −0,3 ± 1,5 | −15,3 ± 4,2 |

Lido assim, **a resposta é ~1:1 nos dois sentidos**: o que entra ou sai da soma das partes da thread de envio entra ou sai da média do frame (+3,8 → +3,9; −4,8 → −4,7).
O sweep não mexe na mediana (é um frame por segundo) e tira ~15 ms do p90.

Rodada 3 (`...-222906.log`, 9 voltas completas): `LEAN` sweep −5,25 ± 0,17 ms, thread de envio −2,6 ± 1,1, mediana +1,6 ± 1,1, média da fase −5,1 ± 6,3 (voltas com frames longos soltos: erro grande);
`OWN_CORE` thread de envio −1,4 ± 1,1, mediana −1,0 ± 0,9, tradução +41,6 ± 5,8 ms. **O `OWN_CORE` não se distingue de zero.**

### A/B 5 (final, pareado): `OWN_CORE` e `LEAN` de novo (log `victory-nvidia-20261128-231320.log`, commits dd67c4a8 + 62d5ca87, 9 voltas completas de 4 fases de 20 s) [M]

Fases "nenhuma": mediana 75,0 ms, p90 97,2, 16,82 ms por 1.000 draws.

| Switch (efeito com todas as fases da volta, média ± erro padrão) | sweep | thread de envio | frame, mediana | frame, média | p90 | tradução |
|---|---|---|---|---|---|---|
| `VICTORY_SUBMIT_LEAN` | −4,57 ± 0,12 | −2,35 ± 0,85 | +0,5 ± 0,9 | **−2,9 ± 1,2** | −7,9 ± 3,2 | +4 ± 6 |
| `VICTORY_SUBMIT_OWN_CORE` | — | −3,7 ± 0,6 | **−2,3 ± 0,3** | −1,8 ± 0,5 | +5,1 ± 1,7 | +33 ± 4 |

Os dois ligados contra nenhum, na mesma volta (9 voltas): mediana −1,7 ± 1,0 ms (**−2,3%**), média −4,6 ± 1,2 ms (**−5,5%** de ~83).
Juntando as 18 voltas das duas rodadas (`abx.py <log3> <log5>`): `OWN_CORE` mediana −1,6 ± 0,5; `LEAN` média −4,0 ± 3,1 (a rodada 3 tem voltas com frames longos soltos), mediana +1,1 ± 0,7, sweep −4,9 ± 0,1.

- **`LEAN`**: tira o sweep da thread de envio (6,2 → ~1,3 ms por frame de média; o que sobra é o laço das texturas do `let_go_idle`, 5–18 ms uma vez por segundo, que não foi tocado).
  Vale **−3 a −5 ms na média (−3,5 a −5,5%)**, nada na mediana, e −8 a −15 ms no p90 (some o frame de 110–160 ms uma vez por segundo).
- **`OWN_CORE`**: **−2 ms na mediana (−2,5 a −3%)**, ao custo de +8–10% de CPU na tradução e de um p90 +5 ms pior nesta rodada.
- Critério do pedido: ≥ ~10% para valer, ≥ 5% para mesclar. **Nenhum dos dois chega a 10%; os dois juntos ficam em −5,5% na média e −2,3% na mediana.**

### Achado: a `nvidia1/main` nova É mais rápida na mediana; o sweep novo come o ganho na média [M]

Mesma cena, 2ª metade de cada rodada (linhas `frame_times` e a linha de frame por segundo):

| Rodada | mediana dos frames | frame mais longo de cada segundo (mediana) | ms/frame das linhas de 1 s (média; é o que o `speedstat.py` lê) | registros dos heaps + sweep |
|---|---|---|---|---|
| `nv-ours`, `...-182346.log` | 78,5 ms | 95 ms | 80,9 | 0,7 ms/frame |
| `nv-up` padrão, `...-205342.log` | 74,7 | 137 | 80,1 | 5,5 |
| `nv-up` + os 4 switches, `...-210734.log` | 74,2 | 138 | 78,7 | 5,5 |

- A base nova ganhou ~4 ms na mediana (−5%) contra a `nv-ours`, e perdeu ~5 ms de média para o `slot_evict` que agora olha todos os slots a cada segundo
  (na `nv-ours` o sweep custava 0,7 ms por frame e o frame mais longo de cada segundo era 95 ms, não 137). **Por isso "80 = 80" na comparação de ponta a ponta.**
- Por que na base nova há 51,8 mil texturas "ociosas" a cada olhar (quase todas as 50 mil que existem) e na antiga não: não investigado. O `LEAN` contorna o custo sem responder isso.

### Rodadas separadas (mesmo exe, commits dd67c4a8 + 62d5ca87, `VICTORY_CAPTURE` simples, 12 min cada) [M]

| Rodada | Log | `speedstat.py` WARM | janelas de 3 min (ms; ms/1.000 draws) | mediana dos frames | frame mais longo de cada segundo | sweep | thread de envio |
|---|---|---|---|---|---|---|---|
| desligado | `victory-nvidia-20261128-233012.log` | **81 ms, 18 por 1.000 draws** (123 linhas) | 83/79/80/83; 18,8/18,2/17,8/18,4 | 76,5 | 141,6 ms | 5,8 ms/frame | 73,2 ms |
| `LEAN=1` + `OWN_CORE=1` | `victory-nvidia-20261128-234403.log` | **78 ms, 18 por 1.000 draws** (124 linhas) | 80/77/78/81; 18,1/17,4/17,4/17,8 | 77,3 | 102,7 ms | 0,9 ms/frame | 69,4 ms |

- **−3 ms (−3,7%) na linha WARM**; por 1.000 draws −3,7/−4,4/−2,2/−3,3% nas quatro janelas. A mediana dos frames não mudou (76,5 → 77,3); o frame mais longo de cada segundo caiu de 142 para 103 ms.
- Referência do pedido (`...-205342.log`): 80 ms, 18 por 1.000 draws. A rodada desligada deu 81/18: o exe com os switches desligados é a base.
- Sem queda, sem device removed, sem "did not reach" nas 8 rodadas que chegaram ao mundo (~100 min). RAM livre do PC chegou a 118–200 MB nas duas.
- Imagem: `C:\dev\victory-cache-nv-submit\cap-off\frame-8192.png` e `...\cap-on\frame-8192.png` caem na mesma cutscene do bar, em planos diferentes (segundos de diferença: os menus não gastam o mesmo número de frames).
  As duas estão íntegras a olho (personagens, roupa, luzes, legenda), mas **não são o mesmo instante**: não há par comparável pixel a pixel, e nenhuma captura da cela (o frame 16384 não chega em 12 min).

### Testes (commits dd67c4a8 + 62d5ca87; `cargo test --locked -p victory-gpu --features diagnostics`) [M]

- Desligado, 1ª vez: 604 passaram, **1 falhou** (`watch::tests::faults_that_take_no_lock_tell_the_same`, `watch.rs:4449`), 43 ignorados, 200 s com a compilação.
  O teste é dos guards (nada que o protótipo toca), passou 6 de 6 sozinho, com os 40 de `watch::tests`, e em mais duas rodadas completas: 605 passaram, 0 falharam, 43 ignorados (17 s). Instável na suíte em paralelo [I: não conferido na base sem os commits].
- Com `VICTORY_SUBMIT_LEAN=1` e `VICTORY_SUBMIT_OWN_CORE=1` no ambiente: 605 passaram, 0 falharam.
- Teste novo: `host::submit_diag::tests::the_slots_eviction_waits_longer_after_each_look_that_lets_nothing_go`. Nenhum teste cobre o olhar dos slots em paralelo nem o núcleo próprio: só foram exercitados no jogo.
- `victory-shader` não foi tocado (cache de shaders intacto, mesmas chaves).

## Resumo

- **A conta dos ~75 ms da thread de envio fecha sem nenhuma espera grande**: a thread nunca fica ociosa, espera pela placa 0,0–0,2 ms, pelo lock de submissão 0,1, pelos helpers ~2,7, pelo mutex dos guards ~2,4;
  o resto é trabalho serial em oito itens de 3 a 10 ms (refreshes 14–20). O frame responde ~1:1 ao que entra ou sai dela (+3,8 → +3,9; −4,8 → −4,7; +20,7 → +18,4; +37,5 → +36,9).
- **A hipótese 2 na forma pedida (tirar os guards, descobrir comparando) não tem alvo nesta máquina**: as duas formas prontas custaram +18 e +37 ms de frame; os guards custam ~4–6 ms à thread de envio.
- **O que apareceu e não se esperava: o sweep.** A base nova olha 1 milhão de slots uma vez por segundo na thread de envio (um frame de 110–160 ms por segundo), e é isso que anula na média os ~4 ms que ela ganhou na mediana.
- **Protótipos** (331 linhas, 2 commits locais na `nv-submit`, desligados por padrão): `VICTORY_SUBMIT_LEAN=1` −3 a −5 ms na média (−3,5 a −5,5%), 0 na mediana, p90 −8 a −15 ms;
  `VICTORY_SUBMIT_OWN_CORE=1` −2 ms na mediana (−2,5 a −3%), com a tradução 8–10% mais cara; juntos −5,5% (média) / −2,3% (mediana) pareado, −3,7% entre rodadas separadas.
  **Abaixo dos 10%; no limite dos 5% só na média pareada.**
- Não verificado: qualquer cena além da cela e da cutscene do bar; o atraso de até 16 s do `slot_evict` com o jogador andando (VRAM sob pressão de verdade); sessões longas;
  por que a base nova acha 51,8 mil texturas ociosas a cada olhar; o `OWN_CORE` em outros processadores; par de imagens no mesmo instante.
- Estado: branch `nv-submit` = `nv-up` 20d668fd + dd67c4a8 + 62d5ca87, worktree `C:\dev\VIctory-nv-submit`, exe diag em `target\diag`, cache `C:\dev\victory-cache-nv-submit` (capturas em `cap-off`, `cap-on`). Nada enviado ao GitHub.
