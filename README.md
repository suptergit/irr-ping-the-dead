# IRR Ping the Dead

*One key shows the kills you have not looted yet.*

A mod for **Incursion: Red River**. Bodies are easy to lose, in the dark or in the rice fields of Delta. Press a key and the loot icons of your own kills light up in red, also through walls. After a few seconds they fade.

![A ping: the red loot icon on a body in the grass](docs/images/ping.jpg)

## What it does

- **Your own kills only:** bodies of enemies somebody else killed stay unmarked.
- **Not opened yet:** once you have opened a body, it is no longer shown, even if you left something in it. Five kills, one looted: the key shows four.
- **Recent kills:** after five minutes a body is no longer shown. You can change this time; it stands still while the game is paused.
- **The game's own icon:** the magnifying glass in its ring, in red. The farther away, the paler the red. You can loot as usual during a ping.
- **Quiet otherwise:** nothing is shown until you press the key. It does nothing in the inventory, the pause menu and other menus.

Texts are English, or German if the game runs in German.

## How to use it

Press **+ on the number pad** during a raid.

- **Change the key:** Settings → KEYBINDINGS, row **Ping the Dead** at the very end. It works like every other key of the game, which also stores it and warns you if the key is taken. RESET on that page sets it back, together with all other keys.

  ![The key in Settings → KEYBINDINGS](docs/images/settings-keybindings.jpg)
- **Change the times:** Settings → GAMEPLAY, section **Ping the Dead**, above the language settings.

![The two sliders in Settings → GAMEPLAY](docs/images/settings-gameplay.jpg)

| Setting | Range | Default |
|---|---|---|
| Ping duration | 1 to 5 seconds | 3 seconds |
| Time limit after the kill | 1 to 10 minutes | 5 minutes |

## Requirements

- Incursion: Red River
- [UE4SS 4.0.0](https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/v4.0.0)

Tested on Linux with Steam Proton. Windows installation is documented but untested.

## Installation

There are two ZIPs, on the [Releases](../../releases/latest) page and on [Nexus Mods](https://www.nexusmods.com/incursionredriver/mods/553):

- **…-without-UE4SS.zip**: only the mod. Take this one if UE4SS 4.0.0 is already installed, for example for another mod.
- **…-with-UE4SS.zip**: the mod and UE4SS 4.0.0. Take this one if you have no UE4SS yet.

1. Close the game.
2. In Steam, right-click **Incursion Red River → Manage → Browse local files**. This opens the folder **PROJECT QUARANTINE**.
3. Open the ZIP and copy its **Test_C** folder into **PROJECT QUARANTINE**. Merge the folders, so there is only one Test_C. You then have `Test_C/Binaries/Win64/ue4ss/Mods/PingTheDead/Scripts/main.lua`.
4. **Linux with Steam Proton only:** in Steam, open **Properties → General → Launch Options** and enter `WINEDLLOVERRIDES="dwmapi=n,b" %command%`. If you already use this override, keep it.
5. Start the game.

**Update:** copy the new ZIP the same way. Your settings stay.

**Switch off:** delete `PingTheDead/enabled.txt`. **Remove:** delete the folder `Test_C/Binaries/Win64/ue4ss/Mods/PingTheDead`. Other mods may still need UE4SS.

If nothing shows, look for `[PingTheDead] Version … loaded` in `Test_C/Binaries/Win64/ue4ss/UE4SS.log`.

## Known limits

- Co-op is untested.
- Enemies that bleed to death later may not count as your kills. This is untested.
- The key does nothing in the first 20 seconds of a raid, while the map is still loading.
- There is no default button for gamepads, and choosing one is untested.

## Your data

Everything stays on your computer, the mod sends nothing anywhere. The two times are in `settings.ini` in the mod's folder; the key is stored by the game with its other keys.

## Development

[docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) describes how the mod works, its modules and the test.

## License

GNU General Public License version 3 or later ([LICENSE](LICENSE)): the mod and every changed version of it stay open. The developers of Incursion: Red River may use any part of it in the game without these conditions ([LICENSE-EXCEPTION.md](LICENSE-EXCEPTION.md)).
