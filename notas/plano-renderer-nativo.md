# Plano: renderer nativo por engenharia reversa

Criado em 2026-12-01. Versão viva (com diagrama, editável e comentável): [Renderer nativo do VIctory por engenharia reversa](https://claude.ai/artifact/6D8BKKuMvVdmVkXTcntfvD). Este arquivo é a cópia de trabalho para agentes; se divergir, o mais novo vale e o outro é atualizado.

## Objetivo

Trocar, aos poucos, o rastreio genérico de memória do VIctory por conhecimento de como o motor do jogo usa a GPU, até chegar a um renderer nativo em D3D12. Meta: o frame da cela cair de ~70–75 ms (mediana na base antiga `nv-ours`) para perto da estimativa de ~45–50 ms de `arquitetura.md`, que ainda não foi medida.

**Por que isso ataca o gargalo.** Na 3060 Ti o limite é a thread de envio, não a GPU: a placa fica ~64% ocupada e parada ~39 ms por frame esperando por ela (linha "the card's clock per frame" do log `victory-nvidia-20261129-202413.log`, fim de uma sessão de ~100 min; na cela, MELHORIAS › Onde o frame vai dá 54%). O custo dessa thread é vigiar a memória unificada sem saber quem escreve o quê:

- refreshes: 14–20 ms
- cópias: ~13 ms
- write-watch: ~8,6 ms
- planejamento e fills: ~15 ms
- sincronização do heap de descritores: 47–55 ms (logs antigos, com DRED)

Quem conhece a semântica ("só a GPU escreve aqui", "a CPU preenche isto uma vez por frame", "esta textura nunca muda") não precisa vigiar: copia só o que sabe que mudou, quando mudou. É assim que um port feito pelo próprio estúdio funciona.

Traduzir shaders mais cedo (AOT) não resolve: o `victory warm` já faz isso e o frame não muda.

## Escopo

O alvo é a fronteira entre o motor e a GPU, não o jogo inteiro. A lógica de jogo, IA, física e scripts já rodam nativas no PC e ficam como estão.

- **Dentro:** a camada de plataforma gráfica do motor (o equivalente ao `grcore` do RAGE): criação de buffers e texturas, atualização de constantes por frame, streaming, montagem de command lists. Também entram os outros sistemas que gravam direto em memória que a GPU lê: animação, partículas, veículos, UI. Estimativa: de centenas a poucos milhares de funções.
- **Fora:** descompilar o jogo inteiro (inviável e desnecessário) e reescrever shaders em massa. Os shaders continuam traduzidos AOT como hoje; só os caros ganham versão escrita à mão.
- **Rede de segurança:** o que ainda não foi entendido continua no caminho genérico do VIctory (guards, write-watch, comparações). Cada etapa tira uma fatia desse caminho sem nunca deixar o jogo sem rodar.
- **Versão:** tudo preso ao build 1.0.2.1 do jogo (`game_scarlett_master.exe`).
- **Regra nº 1 do repositório** (`docs/asset-policy.md`): o que a engenharia reversa produz entra no repositório só como offsets de funções com nomes nossos, assinaturas de bytes e descrições em palavras. Nunca pseudo-C, disassembly ou bytes do executável.

```
Lógica do jogo (nativa, não muda)
        │
Fronteira motor ↔ GPU  ← alvo da engenharia reversa
  ├─ buffers por frame (etapa 2)
  ├─ streaming (etapa 3)
  └─ command lists (etapa 4)
        │
  ┌─────┴──────────────────────┐
  o que já foi entendido       o resto (rede de segurança)
  hooks com semântica          caminho genérico de hoje
  └─────────────┬──────────────┘
           D3D12 na 3060 Ti
```

## Etapas

Cada etapa só começa quando a anterior foi medida no jogo rodando. Uma etapa sem ganho de ≥5% fica documentada e é descartada.

1. **Mapear a fronteira.** Quais funções do binário criam recursos de GPU e quais escrevem neles.
    - Ponto de partida: as alocações XMem que o VIctory já intercepta (`crates/victory-hle/src/modules/xmem.rs`), com atributos e tamanho.
    - De um log de partida: quais regiões concentram refreshes, guards e cópias. Poucas regiões grandes = alvos da etapa 2.
    - No Ghidra: subir a partir de quem chama essas alocações até as funções do motor que as preenchem.
    - Entrega: uma tabela região → função dona → quem escreve (CPU, GPU, as duas) → frequência.
2. **Buffers por frame** (constantes, skinning, partículas). Interceptar as funções que os preenchem e enviar direto, sem vigiar. Provavelmente a maior fatia dos refreshes e guards.
3. **Streaming de texturas e geometria.** Interceptar o carregamento e criar os recursos já na VRAM, sem cópia vigiada.
4. **Command lists.** Traduzir no nível das chamadas do motor, em vez dos descritores crus que o jogo grava. Alvo: a sincronização do heap de descritores (47–55 ms nos logs antigos).
5. **O que sobrar** continua no caminho genérico como rede de segurança. Com a etapa 4 completa, na prática o renderer é nativo.

## Base, medição e ferramentas

O trabalho parte do foxhound (`C:\dev\foxhound`, `main` = upstream `readmet3xt-lab/foxhound`; fork no GitHub `rhuantac/foxhound` (público, remote `origin`)), base desde 2026-12-01, perfil Series S, numa branch própria por etapa.

| O quê | Como |
| --- | --- |
| Critério | ≥5% de tempo de frame a menos em cena comparável (mesmo número de draws), repetido nas janelas de 3 min |
| Cena | A cela do início (save fixo), depois exterior e cutscene antes de mesclar |
| Rodar sem mãos | `VICTORY_KEYS` + `notas/ferramentas/run-fox.ps1 -SeriesS` (sem DLSS/FSR, `-Fps 1000`) |
| Ler o resultado | `speedstat.py` (frame, volumes de cópia, RAM/VRAM) e `fases.py` (janelas de 3 min) |
| Engenharia reversa | Ghidra (ou IDA) sobre o `game_scarlett_master.exe` 1.0.2.1, fora do repositório |
| Esperas no kernel | ETW com `wpr` como administrador, `xperf` já instalado |

Nada de compilar com o `victory.exe` rodando, e imagem conferida em captura quando um hook muda o que a GPU recebe.

## Custos e riscos

- **Preso à versão 1.0.2.1.** Uma atualização do jogo muda os endereços das funções. Mitigação: achar cada função por assinatura de bytes, não por endereço fixo.
- **Meses de engenharia reversa.** Cada função identificada precisa ser confirmada no jogo rodando, não só no Ghidra.
- **Ganho incerto até medir.** Os ~45–50 ms são estimativa. Se a etapa 2 não der ≥5%, o plano é revisto antes de seguir.
- **Erros silenciosos.** Um buffer marcado como "só GPU" que a CPU às vezes escreve dá imagem errada, não queda. Cada marcação nova roda primeiro com uma verificação (comparar com o caminho genérico) antes de ligar por padrão.
- **Base andando.** O upstream muda rápido; os hooks devem ficar em módulos próprios para o merge ser barato.

## Primeiro passo

A etapa 1 começa sem mexer no código de jogo: só medindo onde o rastreio gasta.

- [ ] Compilar o foxhound, aquecer o cache e gravar uma partida de referência na cela com o log completo
- [ ] Agrupar refreshes, guards e cópias por alocação XMem (atributos, tamanho, endereço)
- [ ] Listar as 10 regiões que mais custam e a fatia de cada uma no frame
- [ ] Abrir o `game_scarlett_master.exe` no Ghidra e achar quem aloca essas 10 regiões
- [ ] Decidir o alvo da etapa 2 a partir dessa tabela

Questão em aberto: o log atual liga cada refresh à sua alocação XMem, ou é preciso um contador novo?
