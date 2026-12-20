# AI Commander Mode

A Lua mod for Supreme Commander: Forged Alliance: the player points at the ground, the Commander goes there. The
behaviour reference is the author's own **General of Dune** (Dune II - The Maker): the AI plays the side and the human
gives target-level orders with a key and a click. This is the first slice of it: one order, the Commander alone.

The mod is a plain FA mod — `mod_info.lua`, hooks and Lua — and uses nothing of any engine's. It was written and tried
on [FA Remastered](https://github.com/invictus-1/FA-Remastered) on a Mac; in FAF itself it has not been tried.

## What it does

- **Ctrl-G** turns the order mode on. A line at the top of the screen says so.
- **One left click on the ground** orders the Commander of the player's army to that point. Nothing is selected for it:
  the order is given by the mod, not by the player's selection. The game's own attack ping marks the point.
- The mode stays on for the next order. **Ctrl-G or Esc** ends it, as does anything else that ends a command mode (a
  change of the selection).
- It does not: hold a zone (a drag), take other units along, attack a target picked by the click, or play the side by
  itself.

## How it is made

| File | Part |
|---|---|
| `ai-commander/mod_info.lua` | a mod of the simulation and the interface (`ui_only = false`), switched on in the mods manager |
| `ai-commander/hook/lua/keymap/keyactions.lua` | the key action `ai_commander_order` |
| `ai-commander/hook/lua/keymap/keymapper.lua` | Ctrl-G in every key map where that key is free |
| `ai-commander/lua/order.lua` | the interface: the order mode (the game's `ping` command mode), the line on the screen, the order sent by `SimCallback` |
| `ai-commander/hook/lua/SimCallbacks.lua` | the simulation: `AICommanderOrder` moves the Commander of the army that asked by `IssueMove` |

Switched off in the mods manager, no file of it is read and the game is the game without it.

The name of the mod's folder, `ai-commander`, is written in its code: wherever the mod is put, the folder keeps that
name.

## How to load it

The mods manager lists a mod only when the program has mounted its folder. This repository is such a folder: it holds
the mod in `ai-commander/`.

**FA Remastered:** the program takes the repository as its mods folder,

    --mods-folder <this repository>

On a Mac the launcher passes its arguments on to the program, so the game is started as
`<launcher> --mods-folder <this repository>`. Then the mod is switched on in the lobby (Mod manager, among the game
options). Started from Steam or Finder without that argument, the program mounts only the mods it names itself, and
this one is not listed.

**FAF:** copy `ai-commander/` into the game's mods folder and switch the mod on in the lobby. Not tried.

## The key

G alone is the game's **Spread Attack** in its three key maps (default, hotbuild, alternative) and is left to it.
Ctrl-G is free in all three and is the mod's key. Options → Keys binds the action `ai_commander_order` to any other.
On a Mac **Cmd-G is the same key**: FA Remastered takes the Command key as the game's Ctrl, and the physical Ctrl stays
Ctrl too.

## Saves and replays

The mod is a mod of the simulation, so a game played with it names it in its save and its replay. A save made with the
mod on loads with the mod switched off in the manager: the Commander is where it was saved, and the loaded game has the
mod on, as the saved session had it.

## The check

`tests/ai_commander.lua` runs on a program of FA Remastered that sees the mod's folder, without a window. The key and
the click are the engine's own input events; the skirmish is launched from the lobby as a player launches one. From the
source tree of a build of FA Remastered (`ui/build_ui.py`):

    moho64ui --init <init.lua> --own ui/data --mods-folder <this repository> --prefs <a copy> --stage frontend
             --size 1920x1080 --quiet --no-world --lua <this repository>/tests/ai_commander.lua
             --game-lua <this repository>/tests/ai_commander.lua --lua-again --frames 60000 --log out.log -- /mode on

(run it again with `/mode off`).

- **on** (30 checks): the mod found, switched on, launched; its hooks read in the game (`keymapper.lua`,
  `keyactions.lua`, `SimCallbacks.lua`); the key turns the mode on and the line has its words; the click queues one
  move order to the clicked point within a second with nothing selected; the Commander stands within 3 units of it; the
  key ends the mode and a click after that orders nothing; the game saved with the mod on, the mod switched off, that
  save loaded: the Commander where it was saved.
- **off** (12 checks): with the folder on disk and the mod off, no hook is read, the key and the click do nothing.
- With `-- /picture 1` and `--screenshot <file>` the program ends with the mode on and the picture shows the line.

Read on 2026-12-20 on a Mac, on a build of FA Remastered: each `TEST done: 0 failed`. The same day the order was played
in the game's window: Ctrl-G, one click, the Commander walked.

## License

MIT, see `LICENSE`.
