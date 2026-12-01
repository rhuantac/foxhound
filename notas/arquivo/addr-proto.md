# Protótipo "endereço como identidade" só para constantes (2026-11-28, noite)

Worktree `C:\dev\VIctory-nv-addr`, branch `nv-addr` (a partir de `nv-ours` a4e9893e). Switch `VICTORY_ADDR_CONSTANTS=1` (desligado por padrão).
Cache com o switch ligado: `C:\dev\victory-cache-nv-addr`.

## Fase 1 (leitura)

- Não existe mecanismo pronto atrás de switch. O mais próximo: `SLOT_MEMORY` (memória por endereço, diretório por página de 64 KiB; só o construtor de BVH usa),
  `USER_VIEW_ADDRESS` (endereço de view de tabela como dword de user data) e `VICTORY_PORT_CONSTANTS` (descartado pelo usuário).
- O "espelho" já existe: o anel de constantes fica dentro do heap de 174 MB do jogo, que já tem cópia na placa (`Shadow`, "host copy of 0x2c7f0000+0xae00000" no log),
  atualizada por passos `Refresh` por submissão. Os fills "feitos na placa" (`card_steps.rs`, ~3.700-4.300 por frame) já leem as constantes dessa cópia.
- Ordem: hoje o fill também só copia na submissão (`HostList::defer_constants`, `Step::Fill`), não na gravação do draw. Ler da cópia depois do `Refresh` da mesma submissão
  dá a mesma coisa que o fill de hoje (mesmo instante de leitura).
- Tabela com CBV é refeita inteira (texturas e buffers junto) em slots dinâmicos: `draw.rs` `State::tables` (4492-4752). Sem o CBV a tabela segue o caminho direto
  (`table_entry` -> `HostHeap::mirror` no próprio slot do jogo).
- Atenção: a thread de envio é o caminho crítico (ocupada ~93%), não as 8 `victory-list` (50% ociosas). O ganho de frame tem que vir do que os fills custam na thread de envio
  ("planning steps done on the card" 9,4 ms, "copies and fills" 6,1 ms por frame), não dos 76% de `bind`.

## Desenho

- Tradutor: leitura de CBV de tabela vira `rawBufferLoad` num root SRV próprio `t<128+i>` (i = índice da entrada em `used`); o host liga o endereço da cópia na placa
  (`shadow.gpu(endereço)`) direto como root SRV. Nenhum dword novo de user data. CBV que continua lido por descritor marca a tabela com `USER_TABLE_CBV`.
- Host: grupo cuja tabela não tem CBV lido por descritor não é refeito. Por CBV: cópia existente (`shadow::peek`) + `Refresh` em blocos de 64 KiB; senão fill em scratch
  (`fill_scratch`) e o root SRV aponta para o scratch.

## Diário

- 17:20 Implementado (sem commit ainda): `victory-shader` (`shader.rs` `SLOT_TABLE_CBV`=128, `USER_TABLE_CBV`=0x108, `addr_constants()`; `lower.rs` `table_cbv_by_address`, marca em `handle`),
  `victory-gpu` (`draw.rs` `State::table_constants`, `TablePlan::new`, mod `addr` com contadores e linha por segundo; `pipeline/host.rs` root SRV de verdade; `shader_cache.rs` chave).
  Compilou de primeira. `VICTORY_NO_WATCHDOG` copiado da `nv-diag` (commit 9867a02c).
- Chave do cache: a chave inclui o hash dos fontes do tradutor (`VICTORY_TRANSLATOR`), então QUALQUER mudança em `victory-shader/src` troca todas as chaves, mesmo com o switch desligado.
  "Chave idêntica à base com o switch desligado" é impossível; o DXIL gerado com o switch desligado é que fica igual. Para não encher `C:\dev\victory-cache-nv` de entradas duplicadas,
  a rodada desligada usa `C:\dev\VIctory-nv-addr\target\cache-off` (cópia de `images` e `pipelines` da base, 767 MB; `shaders` retraduz).
- Cuidados no caminho direto: tabela com views escolhidas por constante de root (`indexed`) continua refeita; slots sem nome (arrays) de buffer são espelhados como a tabela refeita fazia.
- 17:33 Aquecimento 1 (commit 091fc7b4, log `victory-nvidia-20261128-173257.log`, cache novo): no mundo, com pipelines ainda sendo feitos (3,4 fps): 10.4-12.4 mil CBs por endereço por frame,
  1.0-2.3 mil caíram no fill (sem cópia do host), tabelas: ~10-12,7 mil nos slots do jogo, ~180-210 refeitas por CBV lido por descritor, **5,6-6,6 mil refeitas por estarem além do heap do host**
  (limite de 1.000.000 views da NVIDIA); 3,9-4,6 mil tabelas novas e 150-290 fills por frame. "planning steps done on the card" 9,4 -> 0,2 ms.
  **A placa travou aos 3,3 min de mundo**: `relay: fence ... did not reach 32581; device removed ... (0x887A0006)`, a thread de envio preparando uma submissão havia 6,3 s.
  Sintoma antes: "putting the title's bytes under flights' writes" foi de 0,7 para **126 ms** por frame, e "1.00 submissions refused and waited" por frame (fills de fallback).
  Causa provável (inferência): o refresh arredondado para 64 KiB passava por cima do que shaders em voo escrevem ao lado das constantes.
- 17:50 Correção (commit seguinte): refresh só dos bytes do CB; `find_any` no lugar de `peek` (janela de memória solta em vez de fill); offset calculado limitado a 64 KiB no shader.
  Uma única nova tentativa; se travar de novo, parar.
- 17:44 Aquecimento 2 (commit b68ecc6d, log `victory-nvidia-20261128-174403.log`): 12 min sem travar. Por frame: ~14,1 mil CBs por endereço, 0 no fallback, 0 submissões recusadas,
  "under flights' writes" 1,9 ms. Tabelas: ~11,7 mil nos slots do jogo, ~205 refeitas por CBV lido por descritor, ~6,8 mil refeitas além do heap do host; 4,8 mil tabelas novas, 291 fills.
  Depois dos pipelines prontos: mediana 72 ms, 16 ms por 1.000 draws (speedstat WARM, 84 linhas).
- 17:58 Rodada cronometrada ligada em andamento (capturas em `C:\dev\VIctory-nv-addr\target\cap-on`).
- 17:57 Rodada ligada com `VICTORY_CAPTURE*` (log `victory-nvidia-20261128-175751.log`): janelas de 3 min 84/77/78/77 ms, 18,9/17,6/17,1/16,9 ms por 1.000 draws.
  As capturas NÃO saíram (a pasta não existia: "frame not saved ... os error 3"). O aquecimento 2, sem as opções de captura, tinha dado 73/72/72 ms (16,8/16,3/16,0).
  Diferença de 5-6 ms entre duas rodadas ligadas: ou as opções de captura custam, ou é variação entre rodadas. Decisão: cronometrar ligado e desligado SEM captura, e capturar em rodadas curtas à parte.
  Base para comparar (log `134111`, antes da #822): 84/79/81/80/80 ms, 19,2/18,1/18,0/17,9/17,7.
  Thread de envio (mediana das últimas 40 linhas): "planning steps done on the card" 1,4 ms (base 9,4); "copies in the card's memory" 11,9-12,9 (base 10,7);
  "under flights' writes" 8,3-8,8 (base 7,5); trabalhou 70,4 (aquecimento 2) e 73,4 ms (cronometrada) contra 74,9 da base.
- 18:12 Três partidas caíram em 3-13 s: `Error: refusing to use ...\target\cache-off\images... it is inside the VIctory source tree`. Cache de jogo não pode ficar dentro da worktree.
  A rodada desligada passou a usar `C:\dev\victory-cache-nv-addr\off` (só `pipelines` copiado da base). Capturas em `C:\dev\victory-cache-nv-addr\cap-on` e `cap-off`.
- `VICTORY_CAPTURE_WORLD` salva um frame a cada 8 no mundo (`capture.rs` `wanted`): a rodada `175751` (77-78 ms) estava pagando isso; não vale como tempo. Capturas daqui em diante só com `VICTORY_CAPTURE` (frames potência de dois).
- 18:14 Aquecimento desligado (log `victory-nvidia-20261128-181452.log`). 18:23 rodada cronometrada desligada em andamento.
- 18:23 **Rodada cronometrada DESLIGADA** (meu exe, log `victory-nvidia-20261128-182346.log`, cache `...-nv-addr\off`, `VICTORY_CAPTURE` simples): janelas de 3 min
  80/78/81/80/81 ms, 18,1/17,8/17,8/17,7/18,4 ms por 1.000 draws. Igual à base (`134111`: 84/79/81/80/80).
  Contadores desligado, por frame: 7.650 tabelas novas, 9.850 fills; tabelas ligadas: 7.140 nos slots do jogo, 11.590 refeitas por CBV, 720 refeitas além do heap do host.
  Thread de envio (mediana da 2ª metade): trabalhou 77,5 ms; planning 9,0; passos das listas 31,7 (refreshes 19,8 em 8.865 passos; copies and fills 6,3); cópias na placa 12,2; write watch 9,2;
  3.702 fills feitos na placa. Tradução (todas as threads) 428 ms.
- Ligado, mesmo cálculo no aquecimento 2 (`174403`, sem captura): thread de envio 69,1 ms; planning 1,3; passos das listas 29,0 (refreshes 18,5 em 8.863 passos; copies and fills 3,7);
  cópias na placa 12,6; 72 fills na placa. Tradução 415 ms (só -3%).
- 18:38 Rodada cronometrada LIGADA sem captura de mundo em andamento.
- 18:38 **Rodada cronometrada LIGADA** (log `victory-nvidia-20261128-183831.log`, cache `C:\dev\victory-cache-nv-addr`, `VICTORY_CAPTURE` simples): janelas de 3 min
  75/72/72/75 ms, 17,6/16,4/15,8/16,7 ms por 1.000 draws. Contra a desligada `182346` (80/78/81/80; 18,1/17,8/17,8/17,7): janelas 2-4 -7,7% / -11,1% / -6,3% em ms,
  -7,9% / -11,2% / -5,6% por 1.000 draws; mediana da rodada 73 contra 80 ms (**-8,8%**). O aquecimento 2 (também ligado, sem captura) deu 73/72/72.
  Por frame: 14.390 CBs por endereço, 0 no fallback; 4.690 tabelas novas (desligado 7.650), 227 fills (desligado 9.850); tabelas: 12.420 nos slots do jogo, 211 por CBV lido por descritor, 6.780 além do heap do host.
  Thread de envio: 70,5 ms (desligado 77,5); planning 1,2 (9,0); passos das listas 30,1 (31,7); refreshes 19,3 em 9.010 passos (19,8 em 8.865); copies and fills 4,2 (6,3); 72 fills na placa (3.702).
  Tradução, todas as threads: 428 ms, igual à desligada (428). O ganho veio da thread de envio, não do `bind`.
  Nenhum "root signature refused"/"host pipeline refused", nenhuma queda, nenhum device removed nas 3 rodadas com a correção (12 + 13 + 13 min).
- Imagem: `cap-off\frame-8192.png` e `cap-on\frame-16384.png` são a mesma cena da cela (números de frame diferentes porque os menus rodam mais frames com o switch ligado);
  a olho, iguais (personagem, vidro, luz, cartazes; só a animação difere). Um único par de frames a meia resolução, cena parada: não cobre exterior, vegetação, água nem cutscenes.
- 18:52 Testes (switch desligado, limite de 20 min cada, nenhum estourou): `cargo test --locked -p victory-shader` 295 passaram, 0 falharam, 5 ignorados (324 s);
  `cargo test --locked -p victory-gpu --features diagnostics` 513 + 1 passaram, 0 falharam, 37 ignorados. Nenhum teste cobre CBV de tabela: o caminho novo só foi exercitado no jogo.

## Resumo

- Ganho medido: ~-8 a -9% de tempo de frame na cena da cela (73 contra 80 ms de mediana; janelas -6 a -11%). Abaixo do critério de ~10%, acima do ruído de 5%.
- De onde vem: thread de envio (-7 ms: o planejamento dos fills feitos na placa some). A tradução (`bind`) NÃO ficou mais barata (428 ms nas duas).
- Limites do protótipo nesta placa: 6,8 mil das 19,4 mil tabelas por frame continuam refeitas porque ficam além do heap do host (1.000.000 de views na NVIDIA).
- Risco: a primeira versão travou a placa (refresh em blocos de 64 KiB); a corrigida rodou 38 min sem erro, só na cena da cela.
- Estado: branch `nv-addr` (9867a02c, 091fc7b4, b68ecc6d), exe diag em `C:\dev\VIctory-nv-addr\target\diag`, caches em `C:\dev\victory-cache-nv-addr` (ligado) e `...\off` (desligado), capturas em `...\cap-on` e `...\cap-off`.
