# DexecHub

Script hub universal e multi-jogo para Roblox com interface flutuante estilo ImGui monocromática.

## Executar

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/unreleaseddots/dexechub/main/loader.lua"))()
```

## Atalhos
- **`RightShift`**: Abrir / esconder o menu
- **Botão `Dexec`** (canto inferior esquerdo): Abrir / esconder com o mouse (arrastável)
- **Segurar no título de qualquer card**: Mover o card livremente pela tela

## Recursos
- **Auto-Detect de Jogos**: Carrega módulos dedicados da pasta `games/` por `PlaceId` em background sem travar a injeção.
- **Player**: `Character` (Ghost Mode, Anti-Fling, Btools, Sit, Fast Reset), `Movement` (Speed, JumpPower, Fly, Noclip, Infinite Jump), `Teleport & Server` (Player TP, Click TP, Rejoin, Server Hop, Auto-Reconnect), `World & Visuals` (Fullbright, No Fog/Shadows) e `Troll & Terminal`.
- **Combat & ESP**: Aimbot (FOV, Smoothness, Sticky Aim, Visible/Wall Check, Team Check), Hitbox Expander, Triggerbot e ESP completo (Box, Name, Distance, Health Bar, Skeleton R15/R6, Tool/Weapon, Tracers).
- **Dev & Tools**: Dex Explorer ++, Cobalt Spy, SaveInstance (sem `README` / cabeçalhos), Console & Logs.
- **Settings**: Temas, Keybind customizável (salvos automaticamente em `DexecHub_Config.json`), Security/Anti-Kick, Anti-Staff, GPU Saver e `Unload Hub`.
