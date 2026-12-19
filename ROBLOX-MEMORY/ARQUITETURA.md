# Arquitetura (aprovada em 2026-12-19)
- Mesmo place para Base (superfície) e Abismo (gerado em Y ≈ -2000) no MVP; separar em Lobby + Expedição depois.
- Services: Data, Expedition, Generation, Inventory, Mining, Combat, Creature, Noise, Relic, Extraction, Upgrade.
- Controllers: Input, Camera, Tool, Inventory, Hud, Mining, Combat, Noise, Extraction.
- Salas geradas por código (ServerStorage/World/RoomBuilder), tags `Crystal`, `Crystal`, `CreatureSpawn`, `RelicSpawn`.
- Perfil: { version, crystals{common,rare}, upgrades{backpack,pickaxe,health}, relicsDiscovered, stats }.
- Só a carga extraída é salva; morte perde a mochila.
- Criaturas: ServerStorage/World/Creatures (Common, Rastejante, Observador) + CreatureService; ruído em NoiseService; cliente AbyssController (medidor, avisos, ReportLook).
- ExpeditionService expõe Started(expedition) / Ended e Current().
