# Achados de qualidade visual a portar (levantamento de 2026-11-26)

Documento de passagem para outro agente. Reúne o que foi encontrado nos outros forks e nos nossos próprios logs sobre **qualidade de imagem**, que ficou de fora da sessão de desempenho de 2026-11-26 por decisão do usuário. Nada daqui foi implementado.

Leia antes: `notas-gta6\ESTADO.md` (estado geral, receita de execução, regras combinadas). Este arquivo só acrescenta.

## 1. Contexto mínimo

- **Projeto:** VIctory, runtime em Rust que roda um jogo de Xbox Series sobre D3D12. Máquina: RTX 3060 Ti 8 GB (ondas de 32 lanes), i7-8700 (6c/12t), 32 GB de RAM.
- **Base:** branch `fork-ours`, worktree `C:\dev\VIctory-forkport`. É o exe que o usuário joga (`jogar-gta6-series-s.ps1` e `jogar-gta6.ps1`). **Não edite nem compile lá**: crie uma worktree própria (`git -C C:\dev\VIctory worktree add C:\dev\VIctory-<nome> -b <branch> fork-ours`).
- **Perfil de uso:** Series S (`--console=series-s`): o jogo renderiza 1280x720 e o FSR 3.1 da AMD amplia para 1920x1080; dois planos (mundo + interface) compostos no present. O Series X continua disponível.
- **Em paralelo há trabalho de desempenho** nos branches `perf-quick`, `perf-struct`, `perf-rec`, `perf-ibatch` (todos a partir do commit 12832a10, que acrescenta a comparação dentro da mesma rodada, ver seção 6). Eles mexem em `host.rs`, `draw.rs`, `descriptor*.rs`, `shadow.rs`, `watch.rs`, `indirect.rs`, `texture.rs` (só o hash). Espere conflitos se tocar nesses arquivos; prefira partir do `fork-ours` depois que esses branches forem consolidados, ou combine com a sessão principal.

## 2. Estado visual hoje (o que está errado)

| Sintoma | O que se sabe |
|---|---|
| Interiores e áreas de sombra chapados ou escuros | Sombras e iluminação global por ray tracing estão **desligadas**. Um termo de luz ambiente (`VICTORY_AMBIENT`, 0.6 por padrão) fica no lugar. |
| Texturas chegam tarde; algumas nunca chegam | Relato do usuário nos dois perfis, pior ao virar a câmera. No fim de uma rodada de 13 min há ~36 mil texturas do jogo sem cópia no host. Aos 500 frames de mundo a cela tem cabelo com blocos pretos e paredes lisas; aos 800–1.200 está texturizada. |
| 6–11% dos draws descartados por frame | Linha do log: `dropped N without a host pipeline (0 being made)`. Mediana de 396 de ~3.500 (Series X, usuário jogando) e 261 de ~4.200 (Series S). Como não há pipeline em construção, são programas que o host não monta. **Não se sabe quais**, nem se o número já era assim antes de 2026-11-26. |
| Rastro (ghosting) em contornos em movimento | Efeito do FSR acumulando frames a ~7–10 fps. Diminui com fps. |
| Personagens de pele escura chapada e chão escuro no pátio | Visto em uma captura (`ferramentas\cap-ss4\frame-4886.png`). Pode ser sombra sem ray tracing ou textura faltando. Não investigado. |
| Tela branca mais adiante no prólogo (depois da fuga do banco) | Relato de terceiros (Reddit; issue #4 do Belobug numa 3060 Ti). Suspeita: exposição ou NaN no tonemap. **Nenhum fork corrigiu.** Não chegamos nesse trecho. |
| `tests/fidelityfx.rs` falha por um pixel de vez em quando | Teste do esticamento bilinear; instável, não investigado. |

O que **já está certo** (não refazer): albedo do cenário (fila de texturas por índice no heap, `fork-tex`), composição de planos (legendas, barras de cutscene, HUD e menus confirmados pelo usuário), FSR de verdade no Series S, luz ambiente fixa.

## 3. Achados no fork do Belobug (branch `belobug/a-publier`)

Remote `belobug` em `C:\dev\VIctory` (fetch em 2026-11-26). O branch padrão `a-publier` (= `rx9070xt`, cd8dfc06) **não é mais a árvore do Belobug**: é a do avatarmanz (c9c932cb) mais 3 commits de beloooo. Licença GPL-3.0, igual à nossa: código pode ser portado **com atribuição no commit** (hash e autor de origem). A `belobug/main` está parada em 4f62c2a5.

**Não mude de base para lá.** Em NVIDIA esse código vai pior que o nosso: issue #333 (RTX 3090, 32 GB) relata 366–573 ms por frame; a mesma máquina faz 92–121 ms numa árvore derivada do `cool_fox`. Um merge simulado com o `fork-ours` conflita em 30 arquivos (+64 mil/−21 mil linhas em `victory-gpu`).

Tudo abaixo é **alegação do autor ou de terceiros**, salvo onde diz "lido no código". Nada foi rodado aqui.

### 3.1 Sombras em cascata (prioridade 1)

- **Commit:** 4fd34fdd (PR #82). Traduz as sombras em cascata por tiles de forma exata em placas de 32 lanes (o nosso caso).
- **Onde:** `crates/victory-shader` (`ir.rs` aplica; só o arquivo de testes conflita).
- **Custo:** muda a saída do tradutor → **o cache de shaders precisa ser refeito** (ver seção 5).
- **Por que primeiro:** é a melhoria visual mais direta para "áreas de sombra chapadas", sem o custo do ray tracing.

### 3.2 Texturas tardias ou faltando (prioridade 2)

- **5d6bd841** (beloooo): envios de textura feitos no prelúdio da submissão. A issue #279 confirma que o pisca-pisca sumiu numa 9070 XT. 4 conflitos no nosso tree.
- **`VICTORY_SHOW_AFTER`** (3bab23c0) e **`VICTORY_KEEP_SHOWN`** (d1c412c5): um slot mantém uma textura substituta em vez de ficar preto enquanto a definitiva não chega.
- **PR #287:** uma textura recusada por falta de memória é tentada de novo depois de 500 ms, em vez de nunca. (Não foi rodada num jogo nem por eles.)
- **`VICTORY_TEXTURE_MAX`** (dentro de e9428969): teto de mip adaptativo — 1024, depois 512 a 92% de VRAM, 256 a 97% — e liberação antecipada de slots dinâmicos de descritor. Pensado para 8 GB.
- **23925a4a:** leitura de volta de textura ("os barcos flutuam").
- **Atenção ao nosso estado:** a nossa fila de texturas (`draw.rs` `heap_textures`, `resource::room()`, mips sob demanda `VICTORY_LEVELS_ON_DEMAND`, prioridade pelo que os draws pedem `VICTORY_PICKED`, `VICTORY_ROOM_RELEASE`, `VICTORY_REPLACE` desligado, escritas de slot adiadas `VICTORY_SLOT_WRITES`) é diferente da deles. Ver no `ESTADO.md` as seções "Cenário com albedo preto" e "Correção do albedo preto". No Series S há um ajuste de orçamento em uso nos scripts (`VICTORY_CARD_ROOM_FOR_TARGETS_MB=1400`, `VICTORY_CARD_ROOM_FOR_BUFFERS=0`, `VICTORY_TEXTURE_ROOM_PERCENT=94`) porque a conta de espaço reserva ~2,2 GB para alvos que o 720p não cria; isso deveria virar padrão do perfil no código.
- **O que os nossos logs dizem sobre a demora:** a fila não está engasgada (0–44 slots pendentes em regime no Series S). Milhares de slots ficam "esperando a memória do jogo" por minutos depois do início do mundo; é o carregamento do próprio jogo, que anda no ritmo dos frames. A correção das travadas de mapeamento (seções de 2 MiB, 2026-11-26) e a leitura de disco 5× mais rápida já estão no `fork-ours`; **reavalie o sintoma antes de portar**, ele pode ter mudado.

### 3.3 Draws descartados / shaders que não traduzem (prioridade 3)

- **Merge 190a6869:** eles alegam que todo shader usado agora traduz. Em `crates/victory-shader` → **refaz o cache**. Vem com um armazenamento de shaders versionado (1162d38f).
- **Ressalva:** em NVIDIA as issues #160 e #125 deles ainda mostram pipelines de malha recusados.
- **Primeiro passo nosso, antes de portar qualquer coisa:** descobrir **quais** programas são descartados aqui (ver 4.1). Pode ser que sejam passes de ray tracing desligados de propósito, sem falta visível.
- **Relacionado, do `cool_fox`** (remote `coolfox`, GPL-3.0): 8cc31ab3 em `pipeline/make.rs` deixa de fora ~1.000 pipelines de resolução de ray tracing e de ativação de raios quando não há BVH (`VICTORY_RT_RESOLVE`, `VICTORY_ACTIVATE_RAYS`). Se os nossos descartes forem esses, não há o que consertar. O mesmo commit e f4b48ad7 têm correções no tradutor (guarda de Wave32, `restored_lanes`, alargamento de laço do driver) que mudam a saída dos shaders e conflitam com o nosso trabalho de wave64 em `lower.rs`/`mod.rs`.

### 3.4 Luz ambiente (prioridade 4)

- **`VICTORY_AMBIENT_SETTLE`** (b4ba4bbb, 9576c45f): a estimativa de luz se ajusta por tempo de relógio, com salto na troca de ambiente.
- **`VICTORY_AMBIENT_AIR`** (7da523a9).
- Os dois refinam uma estimativa adaptativa que nós **deixamos sem mesclar** no branch `fork-ambient` (`C:\dev\VIctory-ambient`). Hoje usamos o valor fixo (`VICTORY_AMBIENT=on`, 0.6; o usuário ajusta à mão: 0.07 noite, 0.3 entardecer, 1.4 meio-dia). Só faz sentido se a estimativa adaptativa for retomada.
- **Outro agente trabalha em iluminação** em `C:\dev\VIctory-amb` (não é desta sessão). Confira com o usuário antes de mexer nesse assunto, para não duplicar.

### 3.5 Resolução, upscaling e cabelo

- **`VICTORY_OUTPUT` e `VICTORY_RENDER_SCALE`** (e151e71f, arquivo novo `resolution.rs`; 2 conflitos triviais em `run.rs`/`lib.rs`). `VICTORY_OUTPUT=1920x1080` no Series X: alegam −16 ms de placa; a interface sai com o dobro do tamanho (issue #313).
- **`VICTORY_UPSCALER=6`** tira o cabelo pontilhado no Series S (issue #279). Vale conferir contra o nosso módulo de FidelityFX (`crates/victory-hle/src/modules/fidelityfx.rs`), que eles **não têm**.
- **FSR 4.1.2 em 4K** (cd8dfc06): só AMD (issue #323). Não serve.
- **`VICTORY_FRAME_INTERVAL_MS`** (49cb83b4): ritmo de apresentação.

### 3.6 Ray tracing (não recomendado nesta placa)

- **`VICTORY_BVH_BUILDER=1`** (`-RayTracing` no lançador deles): dá luz indireta em interiores.
- **Custo relatado:** +40 ms de placa (7900 XTX); 50 → 103 ms (issue #269, 9070 XT); 19,8 → 15,6 fps (#313).
- **Problemas relatados:** manchas e borrões brancos (#313); falta de memória depois de ~26 min numa placa de **16 GB** (comentários da #269); estruturas sobrepostas ainda em aberto (`docs/fork-ray-tracing.md` deles).
- **Trabalho de wave32 que permite o construtor traduzir em NVIDIA:** 431cab5d, 06fe22a7 (PR #66), PR #142 (368293ec e outros), PR #4 (25025d2f). **Tudo em `victory-shader`.**
- **Nosso histórico:** quedas de GPU (TDR) quando a travessia de BVH lia a memória do jogo pela PCIe; os 64 shaders de BVH ficavam numa lista de pulos (`C:\dev\pix\skip-all.txt`, base antiga `test-main`). No fork atual o RT já vem desligado.
- **Conclusão do levantamento:** não é realista em 8 GB. Registrar e não gastar tempo, salvo pedido do usuário.

### 3.7 Tela branca no prólogo

Não há correção de exposição, tonemap ou NaN em nenhum fork levantado (fxceless, belobug/avatarmanz, cool_fox, upstream). Fica como investigação própria quando o usuário chegar nesse trecho.

## 4. Investigações nossas que não dependem de porte

### 4.1 Quais draws são descartados

- Linha: `dropped N without a host pipeline (M being made)` no log periódico de `victory_gpu::host`.
- Procurar por que um pipeline não é montado: avisos `a pipeline creation method that is not implemented` (slot=0x218 aparecia no Series S antes do módulo de FidelityFX), programas de compute recusados (eram 8 na NVIDIA depois do porte do wave64), pipelines de malha recusados.
- Há diagnóstico por comando: `VICTORY_GPU_TIMING=1` + DRED (`speedrun.ps1 -Dred`) lista os comandos por pipeline; e `VICTORY_LIST_SLOTS`, `VICTORY_CARD_ACCOUNTING=1`.
- Comparar com o exe antigo (`C:\dev\VIctory-forkport\target\diag\victory-antes-perf.exe`, tag `fork-ours-antes-perf`) para saber se o número mudou com o trabalho de 2026-11-26.
- **Regra:** hashes de shader do jogo podem aparecer nos logs locais, mas **não vão para repositório, issue, PR nem documento versionado**.

### 4.2 Texturas: medir antes e depois

- Capturas em frames fixos depois do início do mundo: `VICTORY_CAPTURE=<pasta>`, `VICTORY_CAPTURE_WORLD=1`, `VICTORY_CAPTURE_WORLD_ALSO=300,500,800,1200,2000`. Referências existentes: `ferramentas\cap-ss3` (orçamento padrão), `cap-ss4` (orçamento ajustado), `cap-fsr1` (FSR), `cap-bind`. A cela do presídio aos 500 frames é o ponto de comparação.
- Contadores: `memory of textures:` (texturas sem cópia, cópias vivas, soltas, refeitas, passes sem espaço), `waiting for their memory, N uploaded in part`, `textures picked by index`.
- O frame em que o mundo começa varia de rodada para rodada; nunca compare por número de frame absoluto.

## 5. Custo de mexer no tradutor de shaders

Itens 3.1, 3.3 e 3.6 mudam `crates/victory-shader`. Consequências:

- O cache em `C:\dev\victory-cache-fork` (`VICTORY_CACHE_DIR`) é invalidado. A primeira rodada retraduz em execução: ~950 ms por frame e mundo escuro por alguns minutos.
- A receita de aquecimento offline (`victory.exe translate ...\shaders.rpf --warm all --jobs 10`, com `VICTORY_HOST_WAVE=32` e `VICTORY_VIEW_LIMIT=1000000`) **não deu acertos** da última vez (0 hits; parece gerar chaves diferentes das do jogo). Não conte com ela sem conferir.
- **Não** usar `VICTORY_SHADER_LOOP_LIMIT`: faz parte da chave do cache.
- Junte todas as mudanças de tradutor numa única reconstrução e use um **diretório de cache separado** para o experimento, para não estragar o do usuário.
- O nosso trabalho de wave64 em GPU de 32 lanes (commits dfded6b, 23c1f39, merge c649d4f) está em `emit/mod.rs` e `lower.rs`; é onde os portes vão conflitar.

## 6. Como medir e validar

- **Rodada automática:** `ferramentas\speedrun.ps1 -Name <nome> -Minutes 12 -Exe <exe> -ExtraArgs "--console=series-s" -Extra "A=1;B=2"`. Aperta Enter pelos menus (`VICTORY_KEYS`), espera a máquina ficar quieta (sem `cargo`/`rustc`), grava `<nome>.log` e `<nome>.busy` se houve trabalho de fora. Os switches de base estão em qualquer chamada recente no histórico; os mesmos do `jogar-gta6-series-s.ps1`.
- **Nunca rode duas instâncias do jogo.** Antes de compilar ou testar, confira `Get-Process victory`; se existir, espere.
- **Comparação dentro da mesma rodada** (a partir do commit 12832a10): `victory_core::ab::Switch` — `static S: Switch = Switch::new("VICTORY_X", true); S.on()`. Com `VICTORY_X=ab` o switch liga em turnos pares de 20 s e desliga nos ímpares, e o log imprime `trial of VICTORY_X ...` com frames e ms de cada lado. Rodadas iguais variam até 2× entre si; só essa comparação vale para tempo. **Cuidado:** os dois lados podem pegar cenas diferentes (número de draws); normalize.
- **Para imagem**, a comparação é por captura no mesmo ponto do jogo, e o usuário é quem valida jogando. HUD, menus, áudio e rastro do FSR só ele consegue julgar.
- **Testes:** `cargo test --profile diag -p victory-gpu --features diagnostics -- --test-threads=1` e `-p victory-hle`. Instáveis conhecidos: `indirect::warp_budget_saturates...`, `inplace::warp_a_title_buffer_in_place...`, `frame::tests::waits_end_on_ticks...`, `tests/fidelityfx.rs` (um pixel).

## 7. Ordem sugerida

1. Descobrir quais draws são descartados (4.1). Barato, e decide se 3.3 vale a pena.
2. Reavaliar o sintoma de texturas no `fork-ours` atual com capturas (4.2); depois portar 5d6bd841, a textura substituta (`SHOW_AFTER`/`KEEP_SHOWN`), a nova tentativa após falta de memória e o teto de mip adaptativo (3.2). Tornar o orçamento do Series S padrão do perfil.
3. Sombras em cascata (3.1), junto com o que mais mexer no tradutor (3.3), numa única reconstrução do cache.
4. `VICTORY_UPSCALER=6` para o cabelo no Series S e `VICTORY_OUTPUT` para o Series X (3.5).
5. Luz ambiente adaptativa (3.4), só depois de alinhar com o agente de iluminação.
6. Ray tracing (3.6): não, salvo pedido explícito.

## 7a. Resultados da sessão visual (2026-11-26, noite) — worktree `C:\dev\VIctory-vis`, branch `fork-vis` (= `fork-ours` 9e35fba7, sem commits)

- **Draws descartados (4.1): resolvido, sem porte.** O diagnóstico por motivo já existe nos builds `diag` (linhas `dropped X/frame without a host pipeline: <motivo>`). Em todos os logs de 2026-11-26 (Series S e X, antes e depois do trabalho de desempenho) quase tudo (~400–500 por frame) é "a stage of the ray-tracing structure builder, which is off": o BVH desligado de propósito. Portar 190a6869 não traria nada visível. O número caiu com o trabalho de desempenho (antes 570–1.400), não subiu.
- **Sobra UM programa de compute, 1 dispatch por frame, que não traduz.** É o prefiltro de mip da cadeia de "transmissão alfa" (refração borrada através de vidro e translúcidos: resolve de profundidade → tiles → dilate → **prefiltro (descartado)** → blur gaussiano X/Y em mips → denoise → resolve temporal → pixel shader nas malhas translúcidas, escrevendo no alvo HDR). Sem ele, o blur lê uma textura 640x360 que ninguém escreveu no frame: o vidro mostra memória velha ou não inicializada. Se houver NaN ali, o resolve temporal o mantém; mais provável dar manchas em vidro e água que a tela branca inteira.
  - **Causa (lido no código, não rodado):** o erro do log diz "code at 0x0", mas o 0x0 é falso (vem de `host_waves`, `emit\mod.rs` ~637, que repassa o motivo do `console_flow`). O programa é wave64; em placa de 32 lanes vai para o console flow, que falha em 0x4d0 (`C:\dev\rt-scan\wave64\final.err`): um `image_sample_l` cujo sampler é montado com constantes dentro de um bloco `s_and_saveexec` / `s_cbranch_execz`; na aresta que pula o bloco os mesmos SGPRs guardam máscaras. A prova por lane (`only_edge`, `resource.rs` ~1216) aceita isso; a estrutura wide do console flow não.
  - **Correção proposta (~20–40 linhas + teste):** em `console_flow`, se `resource::track` falhar por descritor com a estrutura wide e não houver waterfall, refazer com a estrutura por lane (descritores são SGPR, uniformes na wave). Alternativa: ensinar `only_edge` o padrão saveexec + execz. Pode parar depois em outra coisa (LDS, barreiras): conferir com `VICTORY_HOST_WAVE=32 VICTORY_HOST_MAX_WAVE=32 VICTORY_WAVE_WHY=1 victory.exe translate --list <dxbc do dump em C:\dev\rt-scan\dump>` antes de rodar. Em AMD (waves de 64) ele já traduz, o que explica o "todo shader traduz" do Belobug. Muda o tradutor → cache novo (seção 5); juntar com as sombras em cascata (3.1).
- **Texturas (4.2), rodada `vis1`** (Series S, 13 min, switches do `jogar-gta6-series-s.ps1`, capturas a cada 32 frames de mundo; `ferramentas\vis1.log`, `ferramentas\cap-vis1`; mundo no frame 2122): **melhorou muito.** Aos 300 frames de mundo a cela já tem parede de bloco, cartazes, fotos e bilhetes texturizados (antes: paredes lisas aos 500). O pátio já aparece texturizado no 6º frame de mundo. A rodada automática não move a câmera (fica na janela da cela), então "faltam ao virar a câmera" só o usuário julga.
- **Defeitos que não são textura tardia (vistos no `vis1`, não investigados):**
  - **Pescoço e nuca pretos** na personagem da cela, do início ao fim da rodada (4.160 frames de mundo). Bate com a "pele escura chapada" da `cap-ss4\frame-4886`. Suspeitas: passe de pele (subsurface) ou sombra; não é o programa descartado acima (aquele é da transmissão alfa).
  - **Olhos brancos e brilhantes** nos closes da Lucia na cutscene inicial (pele do rosto normal).
  - **Frames quase brancos** (2152 e 2154, com legenda) entre tomadas da cutscene; o 2282 é a vinheta "PROLOGUE" sobre um branco, que parece proposital. Não se sabe se o 2152/2154 é defeito.

### 7b. Tradutor: vidro + sombras (2026-11-27, madrugada) — `fork-vis` 9409315f + 3c2860e4, sem push, NÃO mesclado no `fork-ours`

- **Commits:** 9409315f porta as sombras em cascata (Belobug 4fd34fdd ← fxceless #1002; dois testes de pares estacionados e um de dispatch contado em threads ficaram de fora, cobrem código que não temos). 3c2860e4: `flow_resources` em `emit\mod.rs` — o console flow refaz o rastreio de descritores pelos caminhos por lane quando o wave-wide perde um descritor (sem waterfall).
- **Verificado:** `translate --list` de todo o `shaders.rpf` (ondas de 32) antes e depois: a única mudança é o prefiltro, que passa a emitir (compute 2.674 → 2.675) e valida no dxil.dll. Testes do `victory-shader` e clippy limpos. As sombras não mudam a contagem (trocam forma aproximada por exata); o efeito só se vê na imagem.
- **Rodada `vis2`** (Series S, 18 min, exe `C:\dev\VIctory-vis\target\diag\victory.exe`, cache novo `C:\dev\victory-cache-vis`; `ferramentas\vis2.log`, `cap-vis2`; `speedrun.ps1` ganhou `-CacheDir`): sem perda de dispositivo; o prefiltro sumiu dos descartes; com cache frio ~630 ms/frame e mundo escuro nos primeiros ~500 frames de mundo, depois 126–150 ms com o cache quente.
- **Imagem:** o vidro da janela da cela aparece (canelado, com o pátio distorcido atrás; antes não havia vidro). O usuário viu jogando e aprovou ("vidro e translúcido melhorou bem"). O cabelo da Lucia passou de um bloco loiro-alaranjado para castanho escuro em mechas (mais próximo do personagem).
- **Defeito novo/visível:** a parte da cabeça que na `vis1` saía preta (nuca, orelha, lado do rosto) agora mostra o vidro refratado no lugar da pele; sobra um pedaço escuro solto (orelha?) e manchas escuras no cabelo. Hipótese: a pele/cabelo dessa região não está no depth que a cadeia de transmissão usa (ou o passe do vidro não respeita a ordem), e o vidro desenha por cima. A "pele escura chapada" e o "pescoço preto" provavelmente são o mesmo defeito, agora com outra cara.
- **Investigação (2026-11-27, manhã, só leitura dos caps):**
  - **Confirmado:** o defeito segue o contorno do VIDRO na tela, não o da pele. Nas duas rodadas, a cabeça e o cabelo são cortados por uma reta vertical na borda esquerda do vidro. Na `vis1` o preto também fica todo dentro da área do vidro. A camisa, também dentro da área do vidro, sai intacta.
  - Nenhum draw de pele ou cabelo lê a textura de transmissão. O único leitor é o `PS_AlphaTransmission` do vidro (2 draws mesh). Ele desenha no HDR depois da iluminação e do SSS, testado contra um depth próprio que o `PS_AlphaTransmissionDepthResolve` escreve a partir do R32F do pré-passe alfa.
  - O vidro passa no teste de depth sobre a cabeça e a cobre. Na `vis1` a transmissão estava vazia, por isso o preto; na `vis2` aparece o fundo filtrado.
  - A personagem usa os mesmos shaders nas duas rodadas: G-buffer de ped, iluminação SKIN/HAIR/EYE, `PS_SSSResolve`, cabelo por `PS_HairStrandVBuffer` + resolve em compute.
  - **Candidatos:**
    1. a base opaca do R32F: nenhum op registrado a escreve antes do pré-passe. Pode ser alias de memória do depth principal no console, que o host não sincroniza;
    2. o export de SV_Depth do DepthResolve;
    3. o estado de depth/blend do pipeline mesh do vidro, que não aparecia nos ops porque `pipeline\host.rs` gravava `state` vazio para pipelines mesh. Isso já foi corrigido na `fork-vis`, sem commit e sem compilar.
  - **Limite dos caps:** o frame do jogo cruza o present. O passe alfa da cela cai no arquivo do frame seguinte, que não foi capturado. Só o `vis2\frame-2815` (fade preto) tem a cadeia inteira.
  - **Cabelo solto/castanho:** provavelmente não vem do prefiltro. A `vis2` rodou com cache frio e descartou milhares de draws "being made" nos primeiros frames (7.632 no 2517). Em 3251–3315 o cabelo "explode", e a partir daí fica solto. A `vis1` tinha cache quente e manteve o rabo de cavalo.
  - **Próxima rodada (máquina livre, cache `victory-cache-vis` já quente):**
    1. capturar dois frames SEGUIDOS na cela com `VICTORY_CAPTURE_WORLD_ALSO=2000,2001` + `VICTORY_DUMP_TARGETS=1`, para ver o estado do vidro, o R32F e o depth do DepthResolve;
    2. repetir com `VICTORY_SKIP_PIPELINES=<hash do PS do vidro>`: se a cabeça volta, está fechado que é o vidro;
    3. com o cache quente, ver se o rabo de cavalo volta.

## 8. Regras do projeto (resumo; a lista completa está no `ESTADO.md`)

- Responder ao usuário em português do Brasil.
- Nunca postar no GitHub sem aprovação explícita; `gh` só para leitura.
- Nenhum dado do jogo, disassembly, captura, hash de shader ou offset de imagem em repositórios, issues ou PRs. Ao portar de outro fork, não copie esses dados dos comentários e mensagens de commit de lá; descreva o comportamento com as suas palavras.
- Commits no estilo do repositório (`git log --oneline -15`), terminando com a linha de coautoria que a sessão indicar; ao portar, cite hash e autor de origem.
- Não fazer push. Não mexer em `C:\dev\VIctory-forkport` nem nos scripts de jogar sem combinar.
- O XCL (`C:\dev\xcl`) é GPL-2.0-only: nada do VIctory vai para lá e vice-versa.

## 7c. Auditoria de 2026-11-27 (tarde): plano em lotes (só leitura; nada implementado)

Base lida: `fork-ours` f490923a. Três auditorias (texturas, iluminação, vidro). Evidência marcada como lida no código salvo onde diz hipótese.

**Lote A — sem tradutor (cache vale), uma build:**
1. Samplers estáticos velhos ao carregar pipeline da biblioteca: mesmo defeito do nvidia1 7fa0e958 (`pipeline/library.rs:518` sem guarda; raízes em `pipeline/host.rs:555`). ~50 linhas. Custo: esses pipelines recompilam por rodada. Teto do driver: 2.032 samplers estáticos distintos.
2. Reflexos que erram viram céu (olhos azul-brancos brilhando, brilho em pisos, provável parte dos brancos): RT segue rodando com BVH vazia; `CS_RayMiss` escreve céu 10–30× a sala. Portar o gancho do nvidia1 (2db59d48 + 9b91d278/f89b79db/9f6fb779) escrevendo a mesma constante do ambient; alternativa mínima: hold do Belobug 44dcd437. 150–250 linhas.
3. Orçamento do Series S como padrão do perfil: `resource.rs:1554` (targets 3072→1400), `resource.rs:1593` (90→94), `shadow.rs:208` (buffers off). ~15 linhas.
4. Textura recusada nunca é tentada de novo (`resource.rs:1359`): nova tentativa após 500 ms em E_OUTOFMEMORY. ~25 linhas (latente: zero falhas nos logs).
5. Diagnósticos: view sRGB sobre textura UNORM trocada em `fits` (`descriptor/host.rs:4142`, log do nvidia1 cb191f38); samplers fora da faixa/comparação implícita (`sampler.rs:46-70`); vidro: `note_op` em clears (`list.rs:1257-1347`) e em `CopyMemoryToMemoryX` (`list.rs:1352-1368`), log de duas texturas escritas no mesmo endereço (`TARGETS_AT`, `resource.rs:2604`).
6. Env: scripts usam `VICTORY_AMBIENT=on` (0,6); o usuário preferiu 0,3 na cela ao entardecer. Testar `VICTORY_AMBIENT_SHADE=0` (o jogo já tem AO de cones).

**Lote B — muda o tradutor, uma reconstrução de cache:** mesclar `fork-vis` (vidro + cascatas) no `fork-ours` atual; um slot de sampler por modo (comparação contamina o sample normal, `emit/lower.rs:6786`; upstream 2286e03 / nvidia1 26a801e2); `VICTORY_NAN_SCRUB` do nvidia1 77e13a97 (limpar NaN **e** ±Inf, atrás de switch) para a tela branca.

**Lote C — depois de provar:** vidro sobre a cabeça = falta a base opaca do depth do DepthResolve (reverse-Z; o resolve descarta R32F==0 e exporta cru; nenhum op do host escreve esse depth nem o R32F antes do pré-passe; suspeita: `CopyMemoryToMemoryX` feito como memcpy na CPU ou alias de duas texturas escritas). Rodada `vis3` com os diagnósticos do lote A, capturas 2000,2001 + `VICTORY_DUMP_TARGETS=1`; `speedrun.ps1` não repassa `VICTORY_SKIP_PIPELINES` (`run-auto.ps1:26` apaga quando `-SkipFile ''`). Correção: `CopyResource` entre texturas do host em vez de memcpy, ou cópia do alias ao ligar o DSV. Também: slot sem cópia recebe o mip tail em vez de view nula (preto / normal torto), ~150 linhas.

**Descartado:** RT completo e "só sombra do sol" (BVH inteira, 8 GB); `VICTORY_UPSCALER=6` (vai contra o console e exige offsets da imagem do jogo no código); `VICTORY_TEXTURE_MAX` como padrão (tira nitidez sem pressão); `SHOW_AFTER` (coberto por `VICTORY_SLOT_WRITES`); 5d6bd841 por último (ganho pequeno, ~300 linhas, conflitos).

A mudança não commitada em `C:\dev\VIctory-vis\crates\victory-gpu\src\pipeline\host.rs` (gravar `state` em pipelines mesh) está correta; sugestão: usar o resumo curto (`brief`) das linhas 794-820 nos dois ramos.

### 7d. Lotes A+B implementados e rodados (2026-11-27, noite) — branch `vis-ab` em `C:\dev\VIctory-visa`, sem push, NÃO mesclado no `fork-ours`

- **Branches:** `vis-a` (6 commits em victory-gpu: 05d0d716 samplers estáticos fora da biblioteca `VICTORY_LIBRARY_SKIP_SAMPLERS`; d380da45 + 143988a9 reflexos que erram recebem a luz ambiente `VICTORY_REFLECT_MISS`, desligado por padrão, gancho também no ExecuteIndirect; 1c984378 orçamento do Series S no código `VICTORY_SERIES_S_BUDGET`; 6af3f675 nova tentativa de textura `VICTORY_TEXTURE_RETRY`; 61643b0f diagnósticos; dda3f591 estado dos pipelines mesh nos ops). `vis-b` = `fork-ours` + merge `fork-vis` + 64ec9620 (slot de sampler por modo; não muda nenhum shader do pacote) + e1094c5d (`VICTORY_NAN_SCRUB=1`, desligado; muda 9.907 PS e 1.653 CS, todos validam; entra na chave do cache sozinho pelo build.rs). `vis-ab` = os dois + 143988a9. Exe `C:\dev\VIctory-visa\target\diag\victory.exe`; cache `C:\dev\victory-cache-visab` (quente). Script: `C:\dev\VIctory\jogar-gta6-series-s-visual.ps1` (`-NanScrub` opcional).
- **Rodadas** `vab1` (cache frio, REFLECT_MISS=ab sem casar), `vab2` (cache quente, REFLECT_MISS=1), `vab3` (igual + dumps): sem perda de dispositivo.
- **Provado em captura:**
  - olhos nos closes normais com REFLECT_MISS=1 (`cap-vab3\frame-2388` contra `cap-vis1\frame-2186`, azul-brancos);
  - cabeça, nuca e rabo de cavalo inteiros e o vidro atrás da personagem em `vab2`/`vab3`; sombra dela na parede (cascatas).
- **"Vidro sobre a cabeça" NÃO era do vidro:** na `vab1` a pele da cabeça faltava no G-buffer e no depth (brincos e prendedor soltos no ar; presos do pátio provavelmente também). A cadeia do vidro está certa (depth do resolve limpo para 1,0; vidro testa EQUAL). A cadeia da cabeça: rede neural facial → `ped_standard_head_cs` (blendshapes, buffers alternados) → skinning com blendshape → buffers pré-skinados. **Quebra só com cache frio no início do mundo** (vab1 quebrada a rodada toda; vab2 quebrada por ~400 frames e depois certa; vab3 certa; dumps não são a causa). Hipótese: computes da cabeça pulados enquanto o pipeline está "being made" deixam estado com histórico (A/B) inválido. Testes prontos se precisar: `speedrun.ps1 -SkipFile <arquivo>` (parâmetro novo) com os três head_cs; `VICTORY_CARD_BUFFERS_MIN_MB=2` sem WC_NO_BACK. Mitigação: sempre jogar com o cache quente; `VICTORY_PIPELINE_WAIT_MS` maior na primeira rodada.
- **Custo da guarda de samplers:** 1.355 pipelines feitos a cada rodada (`made_for_samplers`), começados durante o carregamento; o mundo não atrasou. Tempo de frame não medido em A/B.
- **Não validado:** `VICTORY_NAN_SCRUB` (tela branca fica depois da fuga do banco); diagnósticos sRGB/sampler deram 0 casos; LOD bias dos samplers todo em 0 (o upscale do Series S não pede viés negativo por sampler).

### 7e. Sessão jogada pelo usuário e correções seguintes (2026-11-27, noite) — tudo no `vis-ab` (899358a7), sem push

- **Relatos do usuário jogando** (todos também no build antigo): rosto de personagem inteiro preto ou vermelho em cutscene; rostos com pontinhos coloridos; armários da cela com cor base preta para sempre; chão/paredes da área comum piscando com manchas pontilhadas; pele acinzentada; névoa clara em interiores; na loja do assalto, moletom estourado de brilho e disco preto no peito do atendente (NaN/Inf: testar `-NanScrub`). Cutscenes a 0–2 fps nas trocas de cena = streaming (texturas ~265 ms + disco), não pipelines.
- **Commits novos:** 1b81ba06 `VICTORY_CAPTURE_TRIGGER` (captura sob demanda: criar o arquivo; script `-Captura`); bf2e5f5b `VICTORY_AMBIENT_AIR` (limita o volume de luz espalhada do ar a k×ambient + lâmpadas; casou na `vab4`: 80x46x68; padrão desligado, script liga); 65e6834f `VICTORY_TEXTURE_TAIL` (ligado) e `VICTORY_TEXTURE_NEUTRAL` (desligado; script `-Neutro`); 89960565 `VICTORY_HOSTED_WHEN_FULL`.
- **Causa provável dos rostos/armários pretos ou vermelhos (só leitura, ~90% no mecanismo):** o jogo mapeia a página da textura ANTES de o DirectStorage escrever os bytes (por outra view da mesma memória física); fazemos o upload com zeros/bytes velhos e, por padrão (`VICTORY_PAGE_WRITES` = bit 1), o slot não volta para a fila quando os bytes chegam. A checagem por fingerprint só lê 3×16 KiB e só até o frame ~576 (`RECHECK_FRAMES`, draw.rs ~963); parciais nunca. Log: "27531 uploaded before the write (left as they were)". Teste sem build: `VICTORY_PAGE_WRITES=1` (bits 1+2), ligado no script (`-SemPageWrites` tira); o código avisa que o bit 2 já inundou a fila numa forma antiga.
- **Script:** `jogar-gta6-series-s-visual.ps1 [-NanScrub] [-Captura] [-SemAr] [-SemPageWrites] [-Neutro]`.
- **Teste do profiler** `stacks_that_mean_nothing...` cai com violação de acesso na suíte em série (instável conhecido); o resto passa.

### 7f. Três defeitos capturados com o gatilho (2026-11-27, 23h30–23h45; `cap-jogo`, `jogo-visual2.log`) — só análise, nada implementado

1. **Rosto em pontinhos / vermelho / preto e braços pretos (frames 3414–3421, 3444–3455):** a pele dos peds é gerada na GPU (`PS_BakeDecorations` 2048² → dilate → `CS_CompressBC3Mip0` nível a nível → `CopyTextureRegion` para a textura BC3 sRGB final, 1024² 11 níveis cabeça / 512² 10 corpo). **Corrida nossa:** um `texture upload ... from staging` gravado numa lista ANTES de o bake ser gravado em outra, mas executado DEPOIS na mesma submissão, sobrescreve os níveis com bytes da memória do jogo (zeros = preto; restos = pontinhos/vermelho). A guarda `host_written` de `upload()` (`texture.rs:752-760`) é avaliada na gravação. Visto em `frame-3454-ops.txt` (script `scratchpad\clob.py`). Confiança ~90% no mecanismo, ~70% de que é a causa dos rostos. **Correção proposta:** decidir na submissão com `SetPredication` + palavra escrita por `defer_host` (`!host_wrote(key)`), em `upload()` ~807–897; contador `SKIPPED_AFTER_CARD`; teste unitário com duas listas executadas [B, A].
2. **Armários pretos (3792–3799):** o preto nasce no albedo do G-buffer (RT0=0 e RT2=0; normal e material com detalhe, então o draw roda). Números e riscos entram depois por draws com blend. Slot não identificado: as capturas não registram os slots que os draws de mundo pegam por índice. Hipóteses: textura de cor nula/zerada fora do alcance de TAIL/NEUTRAL (array/cubo) ~55%; cor da tinta por instância zerada (WC_NO_BACK) ~25%; camada com máscara nula ~15%. Também pode ser o mesmo tipo de corrida do item 1, se a textura do armário for escrita pela GPU. **Testes sem build:** `-Neutro`; `VICTORY_LIST_SLOTS=<prefixos dos PS_DeferredTextured* do frame>` com `-Captura`; `-Seguro`.
3. **Chão/paredes com manchas brancas pontilhadas que piscam (4363–4370):** cadeia de reflexos da camada opaca. Primeiro target com o defeito: saída do `CS_SpatialFilter` (1280x720 R11G11B10). Causa provável da piscada: o gancho `VICTORY_REFLECT_MISS` pula ~40% dos quadros (`filled=40 again_in_frame=29` em 10 s), porque `first_in_frame` (`ambient.rs:236-249`) usa `frame::current()`, que não avança em fps baixo; no quadro pulado os raios que erram ficam com o céu e o temporal espalha pontos brancos. **Correção:** switch `VICTORY_REFLECT_MISS_EVERY` (agir em todo `CS_RayMiss` de camada 0) ou usar `queue::presented()`. Cabelo acinzentado: provável camada alpha dos reflexos (probe do céu; `RayMiss` alpha sem preenchimento), confiança baixa.

### 7g. Depois das correções de corrida e de reflexos (2026-11-27/28) — `vis-ab` 2232acd5 (+ 0ab07cb2 `VICTORY_REFLECT_MISS_EVERY`, ligado; 08143714 `VICTORY_UPLOAD_AT_SUBMIT`, ligado)

- **vab7:** gancho de reflexos `again_in_frame=0`; 33–39 uploads descartados a cada 10 s pela predicação. Garçonete certa no plano "leche caliente" (antes pontinhos), mas rosto vermelho num plano seguinte.
- **vab8** (capturas com ops/dumps a cada 10 frames na cutscene do restaurante, `cap-vab8`): nenhum clobber restante (clob.py). Ainda há pele preta intermitente (braços da garçonete em 2293, rosto da Lucia em 2303). **Causa provável nova (~75%): o próprio bake sai preto** — os cinco alvos 2048² do `PS_BakeDecorations` estão zerados nos dois bakes capturados (2129 corpo, 2303 cabeça) enquanto o stencil de cobertura de UV sai certo. Hipótese (~55%): as texturas-fonte do bake (por índice, números no buffer pequeno de 912 B do PS) não estão prontas/velhas na hora; o pré-passe `early_textures` (draw.rs ~2765) só serve slots vencidos (`due_with`, descriptor/host.rs ~686), e `note_picks` modo 1 não lê esse buffer. Ressalva: dumps são do fim do frame; alvos transitórios podem ter sido reaproveitados. **Teste sem build:** `VICTORY_PICKED=all` + `VICTORY_BAKE_TEXTURES_MS=5000`, capturar a mesma cena. **Correção proposta:** no bake, ler os slots do buffer pequeno e torná-los devidos já (inclusive recheck/mirror_later) + log do estado deles.
- **Armários:** na rodada vab8 o 16L apareceu com a tinta azul certa e 17L/18L pretos (mesma malha): textura por instância/variação; mesmo tipo de causa possível. Captura com `-Slots` pendente.
- **vab9 (`VICTORY_PICKED=all` + `VICTORY_BAKE_TEXTURES_MS=5000`): negativo.** Garçonete com rosto vermelho em 2475/2485 e certo em 2495, no MESMO plano (o vermelho dura ~20 frames e some sozinho). Os alvos 2048² do bake saem zerados nos dumps em TODOS os frames, inclusive quando a pele está certa: os dumps desses alvos não servem como prova (alvo transitório/reaproveitado), então a hipótese "bake sai preto" perde força. Leitura nova: o vermelho/preto é transitório na troca de plano — a textura BC3 de destino é lida pelos draws antes de o bake+cópia daquele plano chegarem a ela. Próximo passo: diagnóstico em código (por textura de destino de bake: frame/ordem de execução da 1ª cópia do bake × 1º draw que a lê; conteúdo do nível 0 lido de volta logo antes do 1º draw).
