# Hipótese 4, "descritores como valores" (2026-11-28, noite)

Worktree `C:\dev\VIctory-nv-desc`, branch `nv-desc` (a partir de `nv-addr` b68ecc6d). Switch previsto `VICTORY_DESC_VALUES=1` (desligado por padrão).
Notas correntes do subagente; o resumo fica no fim.

## Fase 1 (leitura), fatos do código (`C:\dev\VIctory-nv-addr`, `crates\victory-gpu\src`)

- O heap de views do jogo tem **1.245.184** slots (log `183831`, linha 506: "host view heap capped at 1000000 ... count=1245184").
  Na NVIDIA o heap do host tem 1.000.000: `descriptor\host.rs:1875` `PORTABLE_VIEWS`, `:1959` `DYNAMIC = 1 << 18` (262.144 slots dinâmicos),
  `:2024-2031`: `count = null - extra = 999.999 - 262.144 = 737.855` slots do jogo espelhados. **507.329 slots do jogo ficam além do espelho.**
- "Past the host heap" é decidido em `draw.rs:119-132` (`TableGroup::needs_snapshot`: a última entrada da tabela cai em índice >= `host.count()`),
  chamado de `State::tables` `draw.rs:4600-4607`; contado em `:4653-4662` (`TABLE_PAST_HEAP` = refeita e sem CBV lido por descritor).
- O shader já recebe a posição da tabela como valor: `State::bind` `draw.rs:2031-2037` passa como user data o deslocamento em bytes da tabela
  (`user_value` `:1632-1635`, ou o da tabela refeita `first * 32`), e o shader traduzido faz `createHandleFromHeap(deslocamento/32 + k)` com clamp no slot nulo
  (`victory-shader\src\emit\lower.rs:8635-8671` `heap_index`, `shader.rs:507-556` `heap_handle_at`). Ou seja: "índice passado como constante de root" **já existe**;
  remapear uma tabela não exige mexer em shader.
- Tabela refeita (`draw.rs:4663-4897`): chave por lista `(endereço da tabela, n, hash dos registros)` (`:4707-4715`, `fresh_tables` `:565`, limpa em `tables_done` `:612`);
  se a lista já fez, só refaz o `readable` (`:4718-4767`); senão pega `n` slots dinâmicos (`host.dynamic` `:4769`, mutex `next` `host.rs:2270`)
  e para cada slot `make_listed` (`:4805-4807`, `descriptor\host.rs:3537-3582`): view criada uma vez por (thread, gravação, registro) num heap de CPU (`make_twinned` `:3560`)
  e copiada (`copy_from` `:3571`), depois `keep` (`:3579`, `:3637-3655`) que troca o recurso segurado pelo slot e aposenta o antigo (`host::retire_resource` `host.rs:493`, um mutex global).
- Caminho direto (`table_entry` `draw.rs:4557-4577` -> `HostHeap::mirror` `descriptor\host.rs:3950-4108`): se o slot do host já foi feito desse registro (`quick` `:3973-3979`), não faz nada.

## Censo 1 (medido): `VICTORY_DESC_CENSUS=1`, log `victory-nvidia-20261128-191502.log`, ADDR ligado, cela, fim da rodada

Contadores novos na `nv-desc` (`draw.rs` mod `desc`, linhas `victory_gpu::draw::desc` do log). O censo tem um mutex global e custa caro (24% do tempo das `victory-list`): rodada só de contagem, não de tempo.

- **Quem são as tabelas além do heap:** slots do jogo 737.857..1.245.182, espalhadas por igual em todos os blocos de 65.536 slots de 720.896 até o fim (600 a 1.100 tabelas por frame em cada bloco).
  É o anel de tabelas por draw do próprio jogo, que ocupa toda a parte alta do heap. ~23 mil slots distintos do jogo por frame, ~39 mil slots ligados por frame.
- **Tamanho:** 1 slot: ~1.770/frame; 2-4: ~1.700; 5-8: ~2.150; 9-16: ~1.400; 17-32: ~150; >32: 2.
- **Tipos de view (slots das ~4.850 tabelas feitas por frame, ~25 mil slots):** 57% buffer colocado na memória (`View::Placed`), 23% constant buffer (lido por endereço: o slot vira nulo),
  9% UAV, 8% textura, 2,5% SRV de buffer com objeto. 80% das tabelas são de draws, 20% de compute. 1.230 shaders diferentes; o maior tem ~280 tabelas/frame (não há um passe dominante).
- **O conteúdo dos slots muda:** dos slots ligados, 44% têm o mesmo registro da última vez que foram ligados, 56% outro. O anel anda.
- **Caminho direto (tabelas abaixo de 737.855) também refaz:** ~94 mil slots espelhados para draws por frame, dos quais **~19-20 mil são feitos de novo** (o registro mudou). Com o ADDR desligado o `mirror` era 2,7% do tempo das listas.

## Perfil com o ADDR ligado (medido; `VICTORY_PROFILE=420,540,5`, mesmo log; arquivo no scratchpad da sessão, não guardado)

Descontado o censo (24,4% do tempo ocupado), em % do tempo ocupado das `victory-list` (entre parênteses o perfil `prof-list-1.txt`, ADDR desligado):
`make_listed` 13,9% (28,4%); `HostHeap::mirror` 13,2% (2,7%); `draw::readable` 23% (20,2%); `make_twinned` 12,3% (14,4%), dos quais `buffer_srv` 9,9%;
`HostHeap::keep` 6,2% (8,3%), quase tudo o mutex de `retire_resource`; `HostHeap::dynamic` 2,8% (3,5%).
**Fazer views = `make_listed` + `mirror` = 27% com o ADDR ligado contra 31% desligado: o custo só mudou de lugar** (da tabela refeita para o espelho do slot do jogo). É por isso que a tradução não barateou no protótipo anterior.
(O exe foi recompilado depois; o perfil não pode mais ser lido com os símbolos do exe atual.)

## Censo 2 (medido): log `victory-nvidia-20261128-193007.log`, ADDR ligado, cela, por frame

- **Tabelas além do heap feitas por frame: ~4,7-5,4 mil** (mais ~2,4 mil que a lista já tinha feito). Causas das "tabelas novas", em ordem:
  1. ~3,7-4,4 mil: tabela além do heap com alguma view lida, cujo (endereço, conteúdo) a lista ainda não tinha;
  2. **~900-1.040: tabela além do heap só com constant buffers** (lidos por endereço: nada lê os descritores; a tabela é feita de views nulas à toa);
  3. ~50-85: tabela com CBV lido por descritor (shader que não aceita leitura por endereço, ou views escolhidas por constante de root).
- **O conteúdo das tabelas quase não se repete** (sem contar os constant buffers, que mudam de endereço todo frame): das ~3,7 mil com views lidas,
  22% já tinham sido feitas no mesmo frame (outra lista ou outro endereço), 4% nos dois frames anteriores, 23% há mais tempo (até 600 frames), **51% nunca**.
  Um cache de tabela inteira por conteúdo acerta 26% (49% guardando 600 frames).
- **Os registros (views) se repetem muito:** dos ~19 mil registros não-constantes dessas tabelas, 74% já vistos no mesmo frame, 9% nos dois anteriores, 10% há mais tempo, 7% nunca.
  Nos slots do jogo refeitos pelo caminho direto (~17 mil/frame): 73% / 9% / 10% / 7%.
- **Views criadas por frame hoje: ~15,5 mil por gravação de lista (`make_listed`, mais ~12 mil reaproveitadas dentro da gravação) + ~17 mil pelo espelho (`mirror`) = ~32 mil**, para ~2,5-3 mil registros realmente novos por frame.
- O índice de view dentro do descritor do console não é um número pequeno (maior visto: 4.282.953.104): não serve direto de índice num heap do host.

## Desenhos comparados (fase 1, item 4)

| Desenho | O que elimina | Custo / linhas | Refaz cache de shaders | Veredito pelos números |
|---|---|---|---|---|
| (a) remapear os slots além do limite para dentro do heap do host | o rótulo "além do heap"; a tabela passaria ao caminho direto | ~300-500 linhas; precisa de slots: o anel do jogo usa os 507 mil slots altos (23-27 mil distintos por frame, andando), o host só tem 262 mil sobrando | não | **não se sustenta**: não cabe 1:1, e mesmo cabendo o caminho direto refaz o slot quando o registro muda (56% dos slots a cada uso; medido: o ADDR passou 5,3 mil tabelas para o caminho direto e o custo foi junto para o `mirror`, 2,7% -> 13,2%). Com LRU vira o (c) |
| (b) índices no shader | — | o deslocamento da tabela já é constante de root e o shader já indexa o heap (`createHandleFromHeap`). A versão completa (um slot do host por view do console, tabela slot->view lida pelo shader) muda todos os shaders, > 2.500 linhas, e o índice de view do console não é denso | sim (todos) | já existe na forma barata; a forma completa está fora do limite |
| (c) cache de tabela por conteúdo (entre listas e frames) | `dynamic` + `make_listed` + `keep` das tabelas que repetem | ~300-400 linhas; slots dinâmicos presos por vários frames, LRU, validade das views de textura | não | **acerto de 26%** (49% guardando 600 frames): não remove a maior parte |
| (c') deixar em paz a tabela que nada lê (só constant buffers, com o ADDR) | ~1.000 tabelas novas e ~1.560 "além do heap" por frame | 25 linhas | não | implementado: é o `VICTORY_DESC_VALUES=1` de hoje |
| (d) cache de view por registro, persistente ("o descritor como valor": a view do host feita uma vez por registro e copiada) | ~90% das ~32 mil criações de view por frame (`make_twinned`, ~12% do tempo das listas) | ~200-300 linhas; validade (cópia do host de um buffer pode ser largada depois de 10 s sem uso; texturas trocam de nível) | não | não remove tabelas refeitas; tira ~10% do tempo das `victory-list` e nada da thread de envio |

**Nenhum desenho remove a maior parte das 6,8 mil tabelas refeitas com menos de ~2.500 linhas.** Pela regra do pedido, a hipótese para na fase 1.
E nenhum deles alivia a thread de envio: tudo o que a tabela refeita custa (alocar slots, criar/copiar views, aposentar recursos) roda nas `victory-list`.
Na thread de envio o que os draws deixam são os passos de refresh dos buffers (`readable`, ~9-10 mil por frame, ~19 ms), que existem com tabela refeita ou não.

## Quanto o tempo de frame depende da CPU das `victory-list` (medido, A/B dentro da mesma rodada)

Log `victory-nvidia-20261128-194123.log`, commit 9ae30059, ADDR ligado, `VICTORY_AB=20,VICTORY_DESC_LOAD,VICTORY_DESC_VALUES` (fases de 20 s, 9 voltas no mundo, `ab.py <log> 2000`).
`VICTORY_DESC_LOAD` é só medida: gira ~2,2 us a cada view criada (~29 mil por frame), isto é, **+64-70 ms de CPU das `victory-list` por frame**.

| Fase | frame, mediana | ms/1000 draws | tradução (todas as threads) | thread de envio trabalhou | tabelas novas | além do heap | deixadas em paz |
|---|---|---|---|---|---|---|---|
| nenhuma | 72,3 ms | 16,06 | 420 ms | 70,7 ms | 4.762 | 6.815 | 0 |
| LOAD | 72,9 ms | 16,29 | 473 ms | 70,7 ms | 4.689 | 6.729 | 0 |
| VALUES | 70,7 ms | 15,91 | 410 ms | 69,7 ms | 3.713 | 5.255 | 2.652 |
| LOAD + VALUES | 73,2 ms | 16,15 | 466 ms | 71,1 ms | 3.806 | 5.338 | 2.667 |

Pareado dentro da mesma volta (mediana de 9): LOAD **+1,0 ms** (x1,020 por 1.000 draws); VALUES **-0,6 ms** (x0,995); os dois +0,8 ms.
- **+53 ms de tradução (+13%) custaram +1,0 ms de frame (+1,4%) e 0 ms na thread de envio.** Sensibilidade: ~0,02 ms de frame por ms de CPU das listas.
- Inferência: tirar TODA a criação de views (`make_listed` + `mirror`, ~27% de ~280-310 ms = ~75-85 ms por frame) daria ~1,5 ms (~2%), no melhor caso. Abaixo do mínimo de 5%.
- `VICTORY_DESC_VALUES=1` (medido): tabelas além do heap 6.815 -> 5.255 (-23%), tabelas novas 4.762 -> 3.713 (-22%), tradução -10 ms (-2,4%), frame -0,6 ms (-0,8%, no limite do ruído; 7 de 8 voltas negativas).
  Nenhum device removed, nenhum "did not reach" na rodada.

## Rodada cronometrada separada (medido): os dois ligados, sem A/B

Log `victory-nvidia-20261128-195637.log` (commit 9ae30059, `VICTORY_ADDR_CONSTANTS=1`, `VICTORY_DESC_VALUES=1`, `VICTORY_CAPTURE` simples, cache `C:\dev\victory-cache-nv-addr`,
que continua servindo: nada em `victory-shader` mudou, as chaves são as mesmas). 13 min sem queda, sem device removed, sem "refused".
- `speedstat.py` WARM: **mediana 75 ms, 17 ms por 1.000 draws** (137 linhas; janelas de 3 min 75/74/75/74 ms, 16,6/16,9/16,6/16,7).
  Referência só com o ADDR (`183831`): 73 ms, 16 (janelas 75/72/72/75; 17,6/16,4/15,8/16,7). **+2 ms (+2,7%), ou seja, pior**, mas dentro da variação entre rodadas
  (as fases "nenhuma" do A/B de hoje, mesmo exe, deram 72,3). Entre rodadas separadas não dá para ver efeitos de ~1 ms; o número que vale é o pareado do A/B: -0,6 ms.
- Por frame: 3.416 tabelas novas (referência 4.690), 5.008 além do heap (6.780), 2.664 deixadas em paz, 11.677 nos slots do jogo.
- Imagem: `C:\dev\victory-cache-nv-desc\cap-on\frame-8192.png` contra `C:\dev\victory-cache-nv-addr\cap-off\frame-8192.png` (base, tudo desligado): mesma cena da cela,
  a olho iguais (parede, vidro, pátio, cartazes, luz; só a pose da personagem difere). Um par de frames, meia resolução, só a cela.

## Onde está o custo por tabela refeita (fase 1, item 3; perfil `prof-list-1.txt`, ADDR desligado, % do tempo ocupado das `victory-list`, ~314 ms por frame)

- `make_listed` 28,4% (~89 ms por frame, ~11,7 us por tabela nova): criar a view `make_twinned` 13,7% (`buffer_srv` 9,8%: 5,9% dentro do driver/D3D12 em `CreateShaderResourceView`, 2,4% `shadow::lookup`);
  aposentar `HostHeap::keep` 6,5% (`retire_resource` 7,2% ao todo, 5,9% esperando o mutex `RETIRED`); próprio + hash + `clone` + `view_at` + limpar o mapa ~6,9%; a cópia do descritor < 1%.
- `HostHeap::dynamic` (alocar os slots) 2,8-3,5%, dos quais 2,2% esperando o mutex `next`.
- `constant_at` 2,1% (some com o ADDR).
- `draw::readable` 20,2% não é custo de tabela refeita: é por view lida, com tabela refeita ou direta (`buffer_copy` 5,3%, `texture::alias` 3,9%, `texture_at` 2,5%).
- Ordem: criação de view (~14%) > aposentadoria (~7%, quase só mutex) > alocação de slots (~3%, quase só mutex) > lookup (2,4% dentro da criação) > cópia (<1%).

## Resumo

- **A hipótese 4 não se sustenta como ganho de tempo de frame nesta máquina.** Parada na fase 1 pela regra do pedido (nenhum desenho remove a maior parte das tabelas refeitas com < 2.500 linhas),
  e, mais importante, pela medida: +53 ms de CPU nas `victory-list` custam +1,0 ms de frame e nada na thread de envio. O teto de qualquer desenho desta família é ~2%.
- O que ficou: `VICTORY_DESC_VALUES=1` (25 linhas úteis; desligado por padrão) deixa em paz as tabelas só de constant buffers: -23% de tabelas além do heap, -22% de tabelas novas,
  -2,4% de tradução, -0,6 ms de frame (-0,8%, pareado; ruído). Abaixo do mínimo de 5%: **não mesclar por desempenho.** É inofensivo e pode ir junto se o ADDR for mesclado.
- Diagnósticos que ficam na branch: `VICTORY_DESC_CENSUS=1` (censo; caro, não usar em rodada de tempo) e `VICTORY_DESC_LOAD=<ns>` / A/B (carga artificial nas `victory-list`).
- Estado: branch `nv-desc` = `nv-addr` + 9ae30059, worktree `C:\dev\VIctory-nv-desc`, exe diag em `target\diag`. Capturas em `C:\dev\victory-cache-nv-desc\cap-on`. Nada enviado ao GitHub.
- Para onde olhar: o caminho crítico é a thread de envio (~70 ms): refreshes ~19 ms em ~9-10 mil passos (90% "não copiam nada"), write watch ~10 ms, cópias na memória da placa ~11-14 ms,
  bytes do jogo sob as escritas em voo ~7-9 ms. É a hipótese 2 (guards/descoberta), não a 4.

## Testes (commit 9ae30059, limite de 20 min cada, nenhum estourou)

- Switch desligado: `cargo test --locked -p victory-shader` 295 passaram, 0 falharam, 5 ignorados (325 s); `cargo test --locked -p victory-gpu --features diagnostics` 513 + 1 passaram, 0 falharam, 37 ignorados.
- Com `VICTORY_ADDR_CONSTANTS=1` e `VICTORY_DESC_VALUES=1` no ambiente: `victory-gpu` 513 + 1 passaram, 0 falharam. Nenhum teste cobre tabela só de constant buffers: o caminho novo só foi exercitado no jogo.
