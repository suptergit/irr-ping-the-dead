# Development

The mod is Lua for UE4SS 4.0.0, in `Test_C/Binaries/Win64/ue4ss/Mods/PingTheDead/Scripts/`. It adds no files to the game's own.

| Module | Purpose |
|---|---|
| `main.lua` | finds the bodies on a key press, notes which were opened, runs the frame loop |
| `overlay.lua` | the red icons |
| `input.lua` | the key, as an input action of the game |
| `menu.lua` | the row on KEYBINDINGS and the section on GAMEPLAY |
| `settings.lua` | the two times, stored in `settings.ini` |

Test, with stand-ins for the game's objects: `lua5.4 tools/ping-test.lua`

## How it works

- **Bodies** are looked up on the key press only: every `SimpleGameplayAttribute_Health` with `bIsDead` whose `DeathData.DamageInstigator` is the player. `DamageTime` uses the clock of `GetTimeSeconds`.
- **Opened bodies** are noted in a hook on `InteractionManager:FinishInteractionWithTarget`, by address and name.
- **Icons:** every body has a holder for the game's loot marker (`BP_InteractionTarget.WidgetComponent`, screen space) at any distance. Far away our own icon goes in there. Within a few metres the game uses it for its own marker; that one is coloured instead and restored after the ping.
- **Key:** an `InputAction` with `PlayerMappableKeySettings` in an `InputMappingContext` of its own, added again for every player controller. The game stores, shows and resets the key. If the game does not take the action, "+" on the number pad works as a fixed UE4SS key.
- **Settings:** the rows are the game's own `WB_SingleSettingBar_C`. `On_WidgetConstructed` makes it build its button or slider.

## Rules learned from crashes and tests

`pcall` does not catch access violations.

- Run Lua on the game thread only.
- Keep no game objects between frames. Keep paths, addresses and numbers, and look the object up again.
- Never take the game's marker out of its holder: looting cannot be started without it.
- Read `widget.Slot` before `RemoveChild`. Afterwards it is empty, and passing on its `Padding` crashes UE4SS.
- Do not write `KeyBindings` as a Lua table: UE4SS 4.0.0 may crash on structs that contain arrays. Copy the list of another row, then replace its fields.
- Other mods add sections to GAMEPLAY right after `ToggleStaminaAndHealth`. Ours goes in front of the next spacer, so the order does not depend on which mod comes first.
