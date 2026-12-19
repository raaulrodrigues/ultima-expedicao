# Decisões
- 2026-12-19: análise técnica aprovada (arquitetura, pastas, visual, 9 etapas).
- 2026-12-19: versionamento com Rojo + Git, repositório privado raaulrodrigues/ultima-expedicao.
- 2026-12-19: salvamento com ProfileStore (session locking), entra na Etapa 0.
- 2026-12-19: criaturas do MVP = Rastejante e Observador; "Abismo reage" no MVP = medidor de Ruído.
- 2026-12-19: MVP para 1 a 4 jogadores (provisório, Raul não respondeu ainda).
- 2026-12-19: mundo construído por código em runtime (BaseBuilder, RoomBuilder greybox) em vez de salas-modelo no Studio, para versionar tudo no Git.
- 2026-12-19: criaturas cinemáticas (partes ancoradas + PivotTo), navegação pelo grafo de salas (centro → porta → centro), decisão a 10 Hz e movimento por frame.
- 2026-12-19: Observador invulnerável enquanto observado; depois de 4 s observado recua para a sala mais distante. Rastejante foge de grupos (2+) e da lanterna.
- 2026-12-19: medidor de Ruído global da expedição: 60 = Rastejante extra (cooldown 20 s), 100 = desabamento na sala da fonte; o tempo eleva o piso até 55.
