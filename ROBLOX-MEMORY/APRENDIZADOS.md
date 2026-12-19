# Aprendizados
- Roblox Studio tem servidor MCP oficial embutido (Assistant → Manage MCP Servers). Ferramentas: execute_luau, multi_edit, script_read, start_stop_play, get_console_output, screen_capture, character_navigation, insert_asset, generate_mesh etc. Toda chamada exige studio_id.
- Teleporte entre places não funciona em playtest do Studio.
- DataStore no Studio exige experiência publicada + "Enable Studio Access to API Services".
- O MCP do Studio leva ~15 s para registrar a janela depois que o servidor inicia; consultar cedo demais devolve lista vazia.
- No PC do Raul, o MCP funciona pelo Claude Code (`claude mcp add --scope user ...`); o app Claude desktop não carregou o servidor.
- Luau: uma linha começando com `(` depois de outra instrução é lida como chamada da linha anterior. Use variável local antes de `(x :: T):Metodo()`.
