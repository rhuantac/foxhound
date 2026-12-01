# Se o VIctory fosse reescrito do zero: o que mudar na arquitetura (2026-11-26)

Análise de opinião, não um plano aprovado. Base lida: este `ESTADO.md`, `docs/architecture.md` e os comentários de abertura dos módulos centrais do `fork-ours` (`C:\dev\VIctory-forkport`): `victory-gpu/src/{shadow,watch,inplace,host}.rs`, `victory-gpu/src/descriptor/host.rs`, `victory-shader/src/emit/mod.rs`. Não foi lido o código inteiro.

Tamanho na época: `victory-gpu` com 68,5 mil linhas no fork contra 15,7 mil no upstream; `victory-shader` com 45 mil contra 26 mil; 302 variáveis `VICTORY_*` no fork contra 43 no upstream.

## O que manter

- Código x86-64 do jogo rodando nativo no processo, com as importações ligadas às nossas implementações (HLE). Sem emulação de CPU: a melhor decisão do projeto.
- Cache endereçado por conteúdo para shaders e dados convertidos.
- Tradução de shaders a partir dos bytes passados na criação do pipeline.
- Estruturação que remove o EXEC; relatório de falhas (`crashes.log`, `module+rva`); offline por desenho; testes que não precisam dos arquivos do jogo.

## O que mudar, do maior impacto para o menor

### 1. A memória do jogo é a memória da placa desde o primeiro dia

- **Hoje:** cada buffer tem uma cópia no host (`Shadow`). O que o jogo escreveu é descoberto por write-watch ou por guardas de `VirtualProtect` com tratador de exceção, e o que a GPU escreveu volta por cópia. Custo medido: ~65 ms de rastreio por frame, mais o sync do heap de descritores e as threads de gravação presas no mutex de `HostHeap::mirror`.
- **No desenho novo:**
  - o pool do jogo é feito de seções `SEC_COMMIT`, abertas com `OpenExistingHeapFromFileMapping`. O `inplace.rs` já registra que o bloqueio é o `SEC_RESERVE` usado pelo `xmem`;
  - buffers, constantes e argumentos indiretos são lidos ali mesmo, sem cópia;
  - só texturas (que precisam de detiling) e os recursos mais usados vão para a VRAM, por um gerenciador de residência com prioridade e despejo. A regra atual, "recusar quando cheio", foi a causa do albedo preto.
- **Sinal de que veio tarde:** a troca da seção única de 6,1 GiB por seções de 2 MiB (`perf-pool`).

### 2. Descritores lidos pelo shader, em vez de um heap espelhado slot a slot

- **Hoje:** o jogo escreve descritores RDNA crus (32 bytes) na memória, e `descriptor/host.rs` mantém um heap do host na mesma ordem, refeito quando um slot muda.
- **No desenho novo**, com a memória do item 1 visível para a GPU:
  - o descritor de **buffer** (base, stride, número de registros) é decodificado no próprio shader traduzido, sem view no host;
  - só descritores de **imagem** ganham view, num cache indexado pelo conteúdo do descritor (hash → view), não pela posição do slot.
- Isso elimina a maior parte do trabalho de sincronização, em vez de deixá-lo mais barato.

### 3. Vulkan como backend, não D3D12 (o ponto mais discutível)

- O difícil não é traduzir a API, é o modelo de memória e de descritores, e nisso o Vulkan está mais perto do hardware:
  - `VK_EXT_external_memory_host` importa a memória do jogo direto;
  - `buffer_device_address` dá ponteiros de 64 bits no shader, um para um com os endereços de GPU do console;
  - `VK_EXT_descriptor_buffer` é quase o modelo RDNA;
  - `subgroup_size_control` cobre o wave64;
  - SPIR-V tem `spirv-val` e `spirv-opt`. Hoje o projeto mantém o próprio escritor de bitcode LLVM para DXIL (`emit/lower.rs` com 12 mil linhas, `emit/bitcode/opt.rs`).
- **Maior ganho, no tradutor:** hoje `victory_shader::resource` rastreia cada endereço de `s_load` até o parâmetro raiz de onde veio, uma análise estática que falha no que não consegue rastrear. Com ponteiros, o `s_load` do endereço X vira uma leitura do endereço X. Hipótese não confirmada: parte dos ~1.700 shaders de vértice e pixel ainda não traduzidos falha por isso.
- **Custo:** mesh shaders (`VK_EXT_mesh_shader`) e ray tracing existem nos dois. A semântica do D3D12.X teria de ser mapeada para Vulkan, em vez de passar quase direto para o D3D12.

### 4. Envio de comandos paralelo e com frames em voo desde o começo

- **Hoje:** o `host.rs` abre com o atalho "cada submissão é esperada, CPU e GPU nunca se sobrepõem". A thread de render é o limite (~140 ms em 29 submissões em série), e as threads de gravação do jogo gastam ~390 ms por frame dentro das nossas chamadas de lista.
- **No desenho novo:**
  - as chamadas de lista do jogo só anotam argumentos num buffer linear barato;
  - a tradução para listas do host roda em workers, uma lista do jogo por worker;
  - fences por submissão e dependências explícitas, em vez das chaves `LATE_WAIT`, `ASYNC_SUBMIT`, `RELAY` e `QUEUE2`.

### 5. Capturar e repetir frames como ciclo principal de desenvolvimento

- **Problemas registrados neste documento:** rodadas iguais variam 2×; o mundo começa num frame diferente a cada vez e leva mais de 100 s; outro agente compilando invalida as medidas; travar a GPU reseta a tela.
- **Proposta:** um formato de captura com as chamadas D3D12.X mais as páginas de memória que elas usam, durante N frames, repetido sem janela e de forma determinística, no WARP ou na placa.
- **O que isso daria:**
  - comparação de imagem contra uma referência;
  - A/B de tempo sem o ruído da CPU do jogo;
  - testes de regressão para bugs como o do albedo preto.
- O `VICTORY_CAPTURE` de hoje só salva imagens, não repete nada.

### 6. Configuração tipada e com prazo de validade

- **Hoje:** 302 variáveis de ambiente, protótipos desligados por padrão com "segurança argumentada, não provada", combinações medidas à mão.
- **Armadilhas que já aconteceram:**
  - `VICTORY_SHADER_LOOP_LIMIT` entra na chave do cache;
  - o `translate --warm` gerou chaves diferentes das do jogo (0 acertos).
- **Proposta:**
  - um registro único em que cada opção declara o valor padrão, a documentação e se entra na chave do cache;
  - o registro é impresso no log ao iniciar;
  - todo protótipo é adotado ou apagado em poucos dias.
- Separar a "automação" (`VICTORY_KEYS`, linhas de frame) da build de diagnóstico: hoje uma rodada automática só funciona com `--features diagnostics`.

### 7. Fronteiras de módulo menores e estáveis

- Arquivos enormes (`host.rs` com 10 mil linhas, `lower.rs` com 12 mil) e um singleton global `host()`.
- Com cinco ou mais forks (fxceless, Belobug, avatarmanz, coolfox, Marvisak) em que "nada aplica limpo", uma interface interna fixa ajudaria: "memória do jogo + fluxo de comandos → backend".

## Quem já segue esse caminho (conferido em 2026-11-26)

- **Forks do VIctory** (fxceless, Belobug, avatarmanz, coolfox): mesma base do Marvisak, com cópias, rastreio de escrita e heap espelhado. fxceless, avatarmanz e coolfox trazem `inplace.rs` (`OpenExistingHeapFrom*`), mas como acréscimo opcional ao modelo de cópias, não como base. Nenhum tem backend Vulkan.
- **XCL** (`ivall/xcl`, `C:\dev\xcl`): projeto separado, escrito do zero, e o mais próximo desta proposta. Conferido só pelo README, pelo `docs/specs/2026-11-20-xcl-design.md` e pelos comentários de abertura dos módulos, sem medir nada:
  - **memória única:** `gpu/uma.rs` abre a memória gráfica do jogo como heap D3D12 com `OpenExistingHeapFromAddress`, em até 4 janelas de 4 GiB;
  - **endereços no shader:** o shader traduzido lê buffers pelo endereço do console (`mem`, `mem1`…), e `desc.rs` decodifica T#/V#/S# como funções puras, para um cache indexado pelas palavras cruas;
  - **listas no formato do console:** `hle/d3d12x/console_list.rs` deixa o jogo escrever os registros de comando na própria lista e os traduz no `close` (compute, opcional com `XCL_CONSOLE_LISTS=1`);
  - **código do próprio jogo:** usa o construtor de BVH e o FSR 4 que vêm com o jogo, e afirma traduzir 100% de um pacote de shaders do varejo, via HLSL → DXC.
  - **Diferenças em relação a esta proposta:** continua em D3D12 e HLSL, e mostra que dá para ter acesso por endereço sem Vulkan, o que enfraquece o item 3. `uma.rs` ainda usa `MEM_WRITE_WATCH`. A captura e repetição (item 5) não foi vista. O jogo de varejo mais novo da tabela ainda não chega ao gameplay.
  - **Licença:** XCL é GPL-2.0-only e VIctory é GPL-3.0. Não portar código de lá para cá; só ideias, ou código que o próprio usuário escreveu.

## Migrar para o XCL? Decisão de 2026-11-27: esperar

- **Decisão do usuário:** não migrar agora; esperar o XCL amadurecer e voltar à ideia no futuro. A medição lado a lado foi preparada e não chegou a rodar.
- **Por que esperar:** no papel o teto do XCL é maior, mas os dois projetos convergem para o mesmo híbrido (sem cópia por padrão, cópia na VRAM para o que é mais usado: `XCL_UMA_SHADOW`, `XCL_WATCH_HOT`). Nesta máquina o limite é o hardware (6 núcleos saturados, ~230–260 ms de CPU por frame só nas threads do jogo, 8 GB de VRAM). E o GTA VI no XCL ainda sai cinza e não fica estável, enquanto o `fork-ours` é jogável.
- **Critério para migrar:** nesta máquina e na mesma cena, o XCL mostrar o mundo com a imagem completa, ficar estável por ~15 min e ter fps igual ou melhor que o nosso.
- **O que levar se migrar** (só como ideias ou commits do próprio usuário, por causa da licença): relógio de cutscene contra o estouro do pool INSTANCE_LIST, fila de texturas e conta de VRAM, seções pequenas contra o lock de seção do kernel, corte do cache do driver NVIDIA, `INDIRECT_BATCH`.
- **Para retomar a medição:**
  - worktree `C:\dev\xcl-nvidia` no branch `pr-2057` (PR #2057 do `xcl-dev/xcl`, "integration/nvidia-world", 4df1e6e3), ainda não compilada; trocar por um commit mais novo do XCL quando voltar;
  - script `ferramentas\medir-xcl.ps1 -Name <nome>`: as chaves do autor do PR, A a cada 5 s, `XCL_RUN_SECONDS`, `.busy` se houver trabalho de fora, linhas "frames presented" do `xcl.log`;
  - antes da primeira rodada, montar os pipelines de compute: `xcl shaders <shaders.rpf> --precompile --only cs --pipelines`, com as mesmas chaves do jogo;
  - o nosso lado, na mesma sessão: `ferramentas\speedrun.ps1` (o Series X com o código atual nunca foi medido).

## Em resumo

O projeto acertou na CPU e na abordagem por HLE. Errou ao tratar a GPU do console como uma GPU de PC com memória separada. Quase todo o trabalho de desempenho deste `ESTADO.md` (rastreio, sincronização de heap, cópias, VRAM cheia) é custo dessa escolha.

As "quatro reformas" do estudo de arquitetura (memória de seção usada no lugar, tabela de descritores por id de view, cache de bind, fusão de submissões) vão na mesma direção. Num projeto do zero, elas seriam a base e não uma reforma, junto com os itens 3 e 5.
