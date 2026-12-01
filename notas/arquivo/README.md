# Arquivo (originais de 2026-12-01)

Cópias **literais** das notas do repositório antigo (`C:\dev\VIctory\notas-gta6`), como estavam em 2026-12-01. Os documentos organizados de `notas/` citam estes arquivos como fonte (`ARQUIVO › seção`). **Não edite nada aqui**: correções e novidades vão para os documentos organizados ([../README.md](../README.md)).

| Arquivo | Período | Conteúdo |
|---|---|---|
| `ESTADO-2026-12-01.md` | 2026-11-23 a 2026-12-01 | Estado completo antigo; a caixa "Situação atual" tem a base nvidia1 e as leituras de 2026-12-01. Fonte principal. |
| `MELHORIAS-NV.md` | 2026-11-28/29 | Levantamento e resultados na base `nv-ours`, hipóteses estruturais 1–4, `nv-both`. |
| `ACHADOS-VISUAIS.md` | 2026-11-26 a 28 | Defeitos de imagem na base `fork-ours` (seções 7a–7g). |
| `ARQUITETURA.md` | 2026-11-26/27 | Opinião "o que mudar num projeto do zero"; decisão de esperar o XCL. |
| `victory-contexto.md` | 2026-11-23 | Contexto inicial: máquina, jogo, VIctory × XCL × Leonida. |
| `addr-proto.md`, `desc-proto.md`, `submit-proto.md` | 2026-11-28/29 | Diários dos subagentes das hipóteses 1, 4 e 2. |
| `replay-base.txt`, `replay-pace.txt`, `replay-pace-awake.txt` | 2026-11-28 | Saída do `victory.exe replay` de um frame da cela. |

Avisos:

- Caminhos citados aqui (`C:\dev\VIctory-nv`, `C:\dev\VIctory-<nome>`, caches `C:\dev\victory-cache-*`, `C:\dev\xcl*`, logs `*.log`, `.etl`, `.csv`) em geral **não existem mais**; ver o mapa em [../README.md](../README.md) › Convenções.
- O texto antigo chama de "nvidia1" o remote do fork `trustno1-coder/VIctory-NVIDIA`, que neste repositório é o `upstream`.
- Alguns trechos (por exemplo os `replay-*.txt` e citações de logs) têm hashes de shader e offsets da imagem do jogo, que vieram de logs locais. Não copie esses dados para os documentos organizados nem para commits, issues ou PRs.
- Únicas alterações feitas nas cópias (2026-12-01): o caminho da pasta do dump do jogo virou `$env:GTA6_DUMP` (o repositório é público), três `\v` corrompidos em caminhos `C:\dev\victory-cache-*` e um `target\release` partido em duas linhas no `ESTADO-2026-12-01.md` foram restaurados.
