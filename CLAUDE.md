# Última Expedição — instruções permanentes

Jogo Roblox original: roguelike cooperativo de extração subterrânea (1 a 4 jogadores) no Abismo.
Documento mestre: https://claude.ai/artifact/KPYqhbDTYg8vRcDaiM92Aq

## Regras
- Conversar em português brasileiro; nomes técnicos e de instâncias em inglês, textos do jogo em português.
- Servidor-autoritativo: cliente envia intenções, servidor valida e decide.
- Um boot por lado (ServerMain / ClientMain); sistemas em ModuleScripts (Services / Controllers).
- `--!strict`; balanceamento em ReplicatedStorage/Shared/Config.
- Remotes criados pelo servidor a partir de Shared/Net, com validação de tipos, rate limit e checagem de estado.
- Nada de mudanças grandes sem aprovação do Raul. Não inventar testes.
- Antes de cada tarefa, ler ROBLOX-MEMORY/. Não misturar com outros projetos. Nunca salvar credenciais.

## Repositório e fluxo
- GitHub: raaulrodrigues/ultima-expedicao (privado). Código em `src/`, sincronizado com o Studio pelo Rojo 7.8.1 (`default.project.json`).
- O mundo (Base, salas-modelo, iluminação) fica no place salvo na nuvem, não no Git.
- Antes de commitar: `rojo sourcemap` + `luau-lsp analyze` sem erros.
- Terceiros em `src/server/Packages` (ProfileStore, Apache 2.0).
