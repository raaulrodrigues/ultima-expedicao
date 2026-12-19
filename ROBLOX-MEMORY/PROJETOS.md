# Projetos
## Última Expedição (iniciado 2026-12-19)
- Análise técnica aprovada em 2026-12-19.
- Place em uso: "Local de eichirooo_oda: 12192026_1" (placeId 82303981862531).
- Etapa 0 (Fundação) CONCLUÍDA e testada: boot, DataStore, rate limit (100 pedidos → 5 aceitos), persistência.
- Etapa 1 (Base, movimentação, lanterna, elevador) CONCLUÍDA e testada: andar 16 / correr 25, lanterna no servidor, elevador gera mapa e leva ao Abismo (Y -2000).
- Etapa 2 (geração procedural) CONCLUÍDA e testada: spec com 50 seeds ok; no Studio 5.835 raycasts sem buracos; volta pelo console e nova seed a cada descida.
- Etapa 3 (mineração e mochila) CONCLUÍDA e testada: picareta validada no servidor, mochila 10/10 recusa, recusas por distância/sem picareta/rápido demais.
- Etapa 4 (combate e vida) CONCLUÍDA e testada: pregos 18/tiro, recarga 1,6 s, picareta 15, segurança ok (arma errada, spam, 30 studs), sem regen, morte perde a carga.
- Etapa 5 (criaturas + ruído) CONCLUÍDA e testada: Rastejante persegue e foge da lanterna, Observador congela/invulnerável e recua, ruído 60 = extra, 100 = desabamento (bug de dano múltiplo corrigido em 7392848).
- Etapas 6, 7 e 8 CONCLUÍDAS e testadas solo em 2026-12-19 (loja, extração, relíquias, armazém, relíquia some ao morrer). Teste com 2 jogadores pendente (só manual: Test > Clients and Servers).
- Arte fase A aplicada e com prints em docs/screenshots/arte-a; refinando base (relevo por mapa de altura, acampamento) e cristais.
- Conteúdo da mina (pedido do Raul, 2026-12-19): elevador com viagem animada (67bdffe); mapa maior 24–34 salas (dc956b7); recursos v2 Ferro Abissal/Âmbar (dc956b7); temas de sala, veios, baús/cofres/kits/diários e mais criaturas (commit seguinte). Criaturas texturizadas trocadas no place (cdc74ba). Falta teste no Studio desse pacote.
