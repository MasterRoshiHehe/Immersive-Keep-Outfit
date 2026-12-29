# Immersive Keep Outfit

Load a save in the story mode of **Leonida** and she wears what she wore when you made it. The same goes for Jason.

> **This is vibecoded.** All of the code was written by Claude (Anthropic's AI). MasterRoshiHehe decided what it should do
> and tried it in the game. No human has reviewed it line by line.

> **Not affiliated with the rightful copyright owners.** Unofficial, free fan project. The names and content of Leonida belong
> to their owners, who reserve all rights to them. No game files are included. Offline story mode only.

## What it does

- The story save itself remembers the clothes. An older save brings back the clothes of **that** save, not the newest ones.
- After loading it waits until the game and other mods are done dressing her (8 seconds or more), then puts the saved clothes on if she
  wears something else.
- What she wears in free play is also what she comes back to after a mission.
- Only clothes and accessories. Body, face and hair are never touched.

There is nothing to set up. It starts with the first save you make after installing it.

## You need

| What | Version |
|---|---|
| Leonida, Xbox Series version, running on PC through a runtime | **1.0.2.1** |
| [VISE](https://github.com/letilav0/VISE) | played on **1.2.1** |

## Install

1. Close the game and back up your save.
2. Download the zip from this page's **Releases** and copy its `scripts` folder into your VISE folder (the folder with `vise_core.dll` in it).

To remove it, delete `scripts\keep_outfit.luau`. Your saves keep working.

## Good to know

- **State:** putting the saved outfit back after a load works in game. Coming back to it after a mission is not confirmed yet.
- A save made without clothes on (in the shower, for example) keeps the last dressed look. She only stays undressed after a mission if
  you chose that in a menu of [Open RaceMenu Port](https://github.com/MasterRoshiHehe/Open-RaceMenu-Port).
- If you open such a menu right after loading, the mod steps aside: you are choosing for yourself.
- It writes what it does to `vise.log`, on lines with `keep_outfit:`.

## Credits

- **letilav0**: [VISE](https://github.com/letilav0/VISE), which can store a mod's own data in the story save.
- **MasterRoshiHehe**: idea, decisions and playtesting. **Claude**: code and text.

## Licence

MIT, see [LICENSE](LICENSE). It covers this script, not the game.
