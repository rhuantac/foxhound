# Contexto: rodar o GTA VI (Xbox Series) no PC com o VIctory

Resumo de uma sessão anterior no Claude Code (WSL, 2026-11-23). Uso **pessoal**, com a minha própria cópia do jogo;
nada será distribuído.

## Objetivo e máquina

- Rodar o jogo o mais rápido possível, na minha máquina.
- **GPU: NVIDIA RTX 3060 Ti** (Ampere, 8 GB, waves de 32 lanes). **CPU: Intel.** Windows 10/11.
- RAM: ainda não informada (o XCL usa ~15 GB só nos menus; com 16 GB pode faltar).

## Cópia do jogo

- Pacote Xbox Series **1.0.2.1**. Executável `game_scarlett_master.exe`, SHA-256
  `e95020b2fa4a721db3df59fdecf75621730ac559d8835252f6c3b658d5a08993` (120.181.760 bytes): é o mesmo que o Leonida
  mediu (`docs/runtime_imports.md:129`).
- A cópia dos ~200 GB estava em andamento. Ao terminar, conferir contra o manifesto do Leonida
  (`game/xbox-1.0.2.1.json`, tamanho e SHA-256 de 107 arquivos; o exe não está nele, só o nome).
- A pasta do jogo precisa ficar **fora** do repositório do VIctory (a ferramenta recusa caminhos internos).

## Os três projetos comparados

| | VIctory (escolhido) | XCL | Leonida |
|---|---|---|---|
| Repo | github.com/Marvisak/VIctory | github.com/ivall/xcl | ItsNotRexed/Leonida (meu clone no WSL) |
| Licença | GPL-3.0-or-later | GPL-2.0-only | GPL-3.0-or-later |
| Stack | Rust; D3D12.X → D3D12 do PC; RDNA2 → DXIL emitido direto (sem DXC) | Rust; D3D12 do PC; RDNA2 → HLSL → DXC | C++/Python; proxy D3D12 → Vulkan; RDNA2 → SPIR-V offline |
| GTA VI hoje | Boota, menus a 30 fps, vídeo de abertura, saves, **entra no mundo** (imagem preta, 1,5-3 s/frame) | Menus a 30 fps, configurações, vídeo de abertura; minimapa recusado, gameplay não alcançado | Para no 1º `CreateDescriptorHeap` (stop 13 de `docs/retail_boot_chain.md`) |
| Wave64 em NVIDIA | **Não tem** (ver abaixo) | **Tem** (`docs/wave64-on-wave32.md`) | Tem para compute e mesh (`--wave64-emulate`) |
| CPU Intel | OK (emula clzero/monitorx/mwaitx/extrq/insertq, commit `934e67f`) | OK | Não trata |

Por que VIctory e XCL avançam mais rápido: os dois **implementam os objetos D3D12.X do console** (vtable própria,
descritores em memória com o tamanho do RDNA2: 32 B para views e 16 B para samplers, endereço de GPU = endereço de
CPU), em vez de fazer proxy sobre o device do PC por número de slot, como o Leonida.

Decisão: **seguir no VIctory**, com o XCL como plano B. A comparação dos dois na minha máquina ainda não foi feita.

## Riscos do VIctory na RTX 3060 Ti

1. **Wave64.** 23.841 dos 26.503 shaders do jogo são wave64, incluindo todos os 9.282 mesh shaders (medição do
   Leonida). Leitura do código do VIctory, sem medição: compute que depende do layout de lanes recebe `WaveSize(64)`
   (`crates/victory-shader/src/emit/lower.rs`, por volta da linha 377); a NVIDIA recusa → o pipeline falha → o
   dispatch é descartado (`crates/victory-gpu/src/pipeline.rs`, `note_drop`). Mesh, VS e PS não declaram wave size
   e rodam com 32 lanes: as operações entre lanes ficam erradas entre as duas metades. Forte suspeita de geometria
   errada ou faltando no mundo na minha placa.
2. **8 GB de VRAM** contra ~10 GiB de memória de GPU no console, mais as cópias que o VIctory mantém no host. Hipótese,
   ninguém mediu.
3. **Entrar no mundo com a GPU real pode travar o driver** (aviso do README). Para explorar o mundo: build `diag` com
   `VICTORY_D3D12_WARP=1`.
4. Correção útil já no upstream: `3827767` (limite de 1.000.000 de descritores da NVIDIA; testado numa RTX 3080).

Como resolver o wave64 se precisar: as referências são `docs/wave64-on-wave32.md` do XCL (duas metades de 32 que
trocam dados por groupshared nos pontos de ballot/readlane/bpermute) e o `--wave64-emulate` do Leonida
(`docs/design.md`, linha "Wave64 emulation"; `tools/wave64_emulate_opt.py`: rodadas com barreira por segmento).
Estimativa grosseira: compute-only mínimo em 1-2 semanas; com mesh e otimizações, várias semanas. O XCL é
GPL-2.0-only: para uso pessoal tudo bem, mas código dele não pode entrar em contribuição ao VIctory, só as ideias e
os fatos medidos.

## Fatos úteis já levantados (no VIctory, citando o código)

- `CreateDescriptorHeap` do GTA VI recebe a descrição seguida de `{address, size}` com memória do próprio jogo; o
  heap tem que começar nesse endereço, e o jogo confere (`crates/victory-gpu/src/descriptor.rs`, teste
  `placed_heaps_start_at_the_title_memory`).
- Slots do device do console: `crates/victory-gpu/src/device.rs`, tabela `FUNCTIONS` (48 queue, 73 command list,
  76 CommittedResourceX, 78-81 frame pacing, 133 create_at_address, ...). Criar o device como `ID3D12Device11` muda
  o layout das lists e queues (+2 métodos cada).
- `xmem`: limite de endereço de 40 bits por padrão (o construtor de BVH recusa acima), `__XMemAllocationHooks__`,
  números de página em frames de 4 KiB (`crates/victory-hle/src/modules/xmem.rs`).

## Onde parei (estado do setup no Windows)

Feito:
- VIctory clonado em `C:\dev\VIctory`.
- VS 2022 Build Tools (C++ e Windows SDK) e rustup instalados; toolchain 1.98.1 fixada pelo `rust-toolchain.toml`.
- `cargo test --workspace` passou.
- Builds prontos: `target\release\victory.exe` e `target\diag\victory.exe` (diagnostics).

Não feito:
- Ferramentas de debug do DirectX (opcional, só para `VICTORY_D3D12_DEBUG=1`; como admin:
  `dism /online /add-capability /capabilityname:Tools.Graphics.DirectX~~~~0.0.1.0`).

## Próximos passos

1. (Feito: builds release e diag.) Depois de cada `git pull`, recompilar os dois.
2. Com o exe copiado:
   `target\release\victory.exe census <pasta>\game_scarlett_master.exe --missing`
   (mostra os imports sem implementação; não executa nada do jogo).
3. Com a cópia completa: verificar contra o manifesto e configurar `victory.toml` (`game_dir`).
   `cargo run -p victory -- config` para conferir os caminhos.
4. Primeira execução, só até os menus:
   `target\release\victory.exe run <pasta>\game_scarlett_master.exe --execute`
   O fps aparece na barra de título. Sem controle, o teclado vira pad: Enter = A, Backspace = B, Esc = Menu,
   WASD = analógico, setas = D-pad. Crashes vão para `%LOCALAPPDATA%\victory\data\crashes.log`.
5. Explorar o mundo só com o build `diag`, `VICTORY_D3D12_WARP=1` e `VICTORY_LOG=victory_gpu=debug`, contando os
   draws e dispatches descartados e o motivo de cada descarte. Isso mede o tamanho real do problema de wave64.
6. Plano B: compilar o XCL (`cargo build --release --workspace`; precisa do DXC 1.8+ em `XCL_DXC_DIR` e de
   `System32\xgameruntime.dll`) e comparar os dois até o menu (fps, onde para, `report.json` do XCL).

## Regras para o assistente

- Responder em português do Brasil.
- Nunca colocar dados do jogo (exe, shaders, texturas, logs que os citem) dentro de repositórios ou em issues e PRs.
- Ler o código antes de afirmar algo e citar arquivo e linha; deixar claro o que é hipótese e o que foi medido.
