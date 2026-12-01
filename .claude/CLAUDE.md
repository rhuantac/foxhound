# Instruções para agentes neste repositório

Responda ao usuário em português do Brasil.

## Antes de tudo

Leia [notas/README.md](../notas/README.md): é o índice de tudo (estado, plano, achados, receitas, código arquivado). Em seguida [notas/estado.md](../notas/estado.md) e, para a direção atual, [notas/plano-renderer-nativo.md](../notas/plano-renderer-nativo.md).

## O que é este repositório

- `C:\dev\foxhound` = clone de `readmet3xt-lab/foxhound` (GPL-3.0), **a base desde 2026-12-01**. A `main` é o upstream **mais** `notas/` e `.claude/`; nada além disso é nosso. Fork no GitHub: `rhuantac/foxhound` (público, remote `origin`, criado em 2026-12-01).
- Remotes: `origin` (rhuantac/foxhound), `upstream` (readmet3xt-lab/foxhound), `arquivo` (o repositório antigo `C:\dev\VIctory`, com as branches antigas `nv-ours`, `nv-both`, `fork-ours`...; ver [notas/codigo-arquivado.md](../notas/codigo-arquivado.md)), `nvidia` (`rhuantac/VIctory-NVIDIA`, o fork abandonado em 2026-12-01, guardado como referência).
- O nosso código vai em módulos próprios e em branches próprias (um tema por branch), para que os merges do upstream continuem baratos. Não espalhe mudanças por arquivos grandes do upstream quando um módulo novo resolver.

## Regras de trabalho (preferências permanentes do usuário)

1. **Nunca rode `cargo build`, `cargo test` ou `cargo clippy` com o `victory.exe` aberto.** Confira antes com `Get-Process victory`; outro agente pode estar medindo. Nunca duas instâncias do jogo ao mesmo tempo.
2. **Delegue** investigações e protótipos a subagentes, cada um numa worktree `C:\dev\foxhound-<tema>` (com cache próprio `C:\dev\victory-cache-<tema>` se mexer no tradutor). A sessão principal gerencia, junta, mede e decide.
3. **Rodadas sem ninguém no controle** com `VICTORY_KEYS` (build diag). Comandos em [notas/receitas.md](../notas/receitas.md).
4. **Critério de merge: ≥5% de tempo de frame a menos** em cena comparável (mesmo número de draws), repetido nas fases do A/B ou nas janelas de 3 min. Sem isso: documente em [notas/achados/desempenho.md](../notas/achados/desempenho.md) e descarte o código.
5. **Antes de investir um dia ou mais numa direção,** rode os forks ativos de ponta a ponta na mesma cena e compare **volumes** (bytes copiados, reenvios de textura, memória), não só ms. Lição de 2026-11-27: dias perdidos otimizando uma base que reenviava 9,6–16,5 GB/min de textura contra 256 MB/min de outro fork ([notas/achados/forks.md](../notas/achados/forks.md)).
6. **Quando uma thread bloquear no kernel, peça cedo ao usuário um rastreio ETW**: ele roda `wpr` como administrador; o `xperf` está instalado.
7. **Sempre que um resultado chegar,** atualize [notas/estado.md](../notas/estado.md) (incluindo o Histórico) e o arquivo de [notas/achados/](../notas/achados/) correspondente. Os arquivos de `notas/arquivo/` são originais: não edite.
8. Antes de otimizar algo fora da thread de envio, prove com um teste de carga que o frame responde a isso (ver desempenho.md › Lições).
9. Nunca poste no GitHub, faça push, abra PR ou feche issue sem aprovação explícita do usuário, para cada ação (vale também para contribuir com o upstream).
10. **Sem DLSS e sem FSR por enquanto** (decisão do usuário, 2026-12-01): rodadas, medições e inferências com `-Dlss off` e sem geração de frames; não baixe os SDKs da NVIDIA/AMD nem o MFG Unlocker. Número antigo medido com DLSS/FSR só se compara dizendo que não é a mesma condição.
11. **Análise do Ghidra e rodadas de medição nunca ao mesmo tempo**: a análise ocupa a CPU por horas e distorce o frame (Ghidra em `C:\dev\ferramentas-re`, projeto `C:\dev\ghidra-gta6`; receitas.md § 11).

## Política de assets (regra nº 1)

[docs/asset-policy.md](../docs/asset-policy.md), aplicada por `cargo xtask policy` e pelo hook `.githooks/pre-commit` (só roda se `core.hooksPath` apontar para `.githooks`; em 2026-12-01 não aponta neste clone): **nada do jogo entra no repositório**, nunca.

- Para a engenharia reversa do plano: só **offsets de funções sob nomes nossos**, **assinaturas de bytes** e **descrições em palavras**. Nunca pseudo-C, disassembly, código descompilado, dumps de shader, capturas de tela, texturas ou trechos do executável.
- Projetos do Ghidra (ou IDA), caches, capturas, logs e replays ficam **fora** do repositório.
- Logs locais citam hashes de shader: não copie para notas, commits, issues ou PRs.
- Arquivos versionados: só texto (`.md`, `.txt`, `.py`, `.ps1`, `.cs`, entre outros permitidos pela política), menos de 1 MB, sem sequências hex/base64 com mais de 512 caracteres.
- Licenças: o VIctory e o foxhound são GPL-3.0; o XCL é GPL-2.0-only. Não copie código entre o XCL e eles.
