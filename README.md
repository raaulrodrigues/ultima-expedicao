# Última Expedição

Roguelike cooperativo de extração subterrânea para Roblox (1 a 4 jogadores).
Documento de visão e arquitetura: https://claude.ai/artifact/KPYqhbDTYg8vRcDaiM92Aq

## Como funciona o repositório

O **código** vive aqui e é sincronizado com o Roblox Studio pelo [Rojo](https://rojo.space).
O **mundo** (base, salas-modelo, iluminação) vive no place salvo na nuvem.

| Pasta | Vai para |
| --- | --- |
| `src/shared` | `ReplicatedStorage.Shared` (Config, Types, Net, Util) |
| `src/client/Controllers` | `ReplicatedStorage.Client.Controllers` |
| `src/client/ClientMain.client.luau` | `StarterPlayer.StarterPlayerScripts.ClientMain` |
| `src/server/ServerMain.server.luau` | `ServerScriptService.ServerMain` |
| `src/server/Services` | `ServerStorage.Services` |
| `src/server/Packages` | `ServerStorage.Packages` (bibliotecas de terceiros) |

## Rodando

1. Instale o [Rokit](https://github.com/rojo-rbx/rokit) e rode `rokit install` nesta pasta.
2. `rojo plugin install` (uma vez) e reabra o Studio.
3. `rojo serve` e, no Studio, clique em **Connect** no plugin do Rojo.

## Etapa 0: como testar

1. Publique a experiência e ligue **Game Settings → Security → Enable Studio Access to API Services**.
2. Dê **Play**. O Output deve mostrar `[Server] ... módulos iniciados` e `[DataService] DataStore com acesso`.
3. Aperte **K** algumas vezes: o painel de debug conta os cristais.
4. Pare, dê Play de novo: os cristais continuam lá (salvamento funcionando).
5. Aperte **J**: 100 pedidos de uma vez. Só cerca de 5 passam; o resto aparece como `[Net] Recusado ... limite de chamadas`.

## Terceiros

- [ProfileStore](https://github.com/MadStudioRoblox/ProfileStore) por loleris, licença Apache 2.0 (`licenses/ProfileStore-LICENSE.txt`).
