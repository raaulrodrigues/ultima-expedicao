# Arquitetura (proposta, não aprovada ainda)
- Mesmo place para Base (superfície) e Abismo (gerado em Y ≈ -2000) no MVP; separar em Lobby + Expedição depois.
- Services: Data, Expedition, Generation, Inventory, Mining, Combat, Creature, Noise, Relic, Extraction, Upgrade.
- Controllers: Input, Camera, Tool, Inventory, Hud, Mining, Combat, Noise, Extraction.
- Salas-modelo em ServerStorage/Rooms/FlorestaMineral, Attachments `Door`, tags `Crystal`, `CreatureSpawn`, `RelicSpawn`.
- Perfil: { version, crystals{common,rare}, upgrades{backpack,pickaxe,health}, relicsDiscovered, stats }.
- Só a carga extraída é salva; morte perde a mochila.
