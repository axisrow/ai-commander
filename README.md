# AI Commander Mode 0.1

**0.1 — a raw prototype.** It plays; its edges are rough (the limits are listed below).

A Lua mod for Supreme Commander: Forged Alliance: **an AI plays your army, and you are its commander.** You point at
areas to attack or to defend, the AI builds, expands and attacks the enemy as it does for an AI army, and any unit you
order directly carries out your order, not the AI's.

The behaviour reference is the author's own **General of Dune** (Dune II - The Maker): the AI plays the side and the
human gives target-level orders with a key and a click.

The mod is a plain FA mod — `mod_info.lua`, hooks and Lua — and changes no line of any engine's. It was written and
tried on [FA Remastered](https://github.com/invictus-1/FA-Remastered) on a Mac; in FAF itself it has not been tried.

## What it does

1. **An AI plays for you, as soon as the mod is switched on.** AI: Adaptive is started on every human army of the
   game from the first moment; nothing has to be set for it. The lobby's option *AI Commander: the AI playing for the
   players* names another of the game's own AIs (Easy, Normal, Rush, Turtle, Tech, Random) or Off, which turns all of
   it off.
2. **Two orders.** **Ctrl-G** (Cmd-G on a Mac) starts *attack an area*, **Ctrl+J** (Cmd+J) *defend an area*. In a mode
   a left click on the ground marks an area and ends the mode; with Shift held the mode stays on for the next area.
   A right click, a changed selection, the key again or Esc end the mode without a mark.
   An area shows three things: the game's own marker of such a ping in its middle (the crosshair an attack leaves),
   which stays as long as the area does; a red or a blue ring of the area's radius; and the word ATTACK or DEFEND.
   *Clear attack* and *Clear defend* take the areas of a kind back, markers and all; their units stop where they
   stand and are the AI's again. The panel with a button for each mode, the two *Clear* buttons and the counts sits
   under the game's buttons at the top centre.
3. **The AI attacks the enemy as before and keeps your areas.** Each area is kept by up to N land combat units of your
   army: they go there and patrol it, and the fallen are replaced. The units standing idle are taken first, then those
   the AI had already given work: the player's areas come first. The lobby's options name the radius of an area and
   the units in it.
4. **Your orders come first.** A unit you order directly, whichever way you give the order (a right click, a command
   mode, a build queue), is yours until it has stood idle for two seconds. Meanwhile the AI's orders to it are refused
   (an order to units of which some are yours goes to the others), and it leaves any area it was kept in. The orders of
   yours that the game carries out by its own callbacks (a rebuild of a wreck, a ferry route, the clearing of the
   selected units' commands, and others) pass as yours, lock or no lock.

Options → Keys binds the two actions to other keys (`ai_commander_attack`, `ai_commander_defend`).

## How to load it

The mods manager lists a mod only when the program has mounted its folder. This repository is such a folder: it holds
the mod in `ai-commander/`.

**FA Remastered:** the program takes the repository as its mods folder,

    --mods-folder <this repository>

On a Mac the launcher passes its arguments on to the program, so the game is started as
`<launcher> --mods-folder <this repository>`. Then the mod is switched on in the lobby (Mod manager, among the game
options) and its option is set there. Started from Steam or Finder without that argument, the program mounts only the
mods it names itself, and this one is not listed. Once the mod is on in the manager, the AI plays and the keys work;
the lobby's option is needed only to name another AI or to turn it off.

**FAF:** copy `ai-commander/` into the game's mods folder and switch the mod on in the lobby. Not tried.

## How it is made

| File | Part |
|---|---|
| `ai-commander/mod_info.lua` | the mod's name and description |
| `ai-commander/hook/lua/ui/lobby/lobbyOptions.lua` | the lobby's three options of the mod |
| `ai-commander/hook/lua/simInit.lua` | starts the chosen AI on a human army's brain |
| `ai-commander/lua/state.lua` | the simulation: the locks, the areas and their units, the wrappers around the AI's orders |
| `ai-commander/hook/lua/SimCallbacks.lua` | what the interface sends: the player's orders, the areas and their clearing |
| `ai-commander/hook/lua/SimSync.lua` | what the interface is shown, carried by every beat |
| `ai-commander/hook/lua/ui/game/commandmode.lua` | the engine's report of every order the player issues |
| `ai-commander/lua/areas.lua` | the interface: the two order modes |
| `ai-commander/lua/panel.lua`, `ai-commander/hook/lua/ui/game/gamemain.lua` | the interface: the rings on the ground and the panel with its buttons and counts |
| `ai-commander/hook/lua/keymap/keyactions.lua`, `keymapper.lua` | the two keys, each where it is free |

In short:

- **The AI on a human army.** When a brain is created, the game gives an AI army's brain the class of its AI and the
  engine starts it. The mod's hook does the same for a human army's brain once the game's own code has run, and sets
  the flag by which the game loads an AI's builders and base templates (the game sets it only when it has seen an AI
  brain itself).
- **The player's orders.** The engine reports every order the player issues to the interface, whichever way it was
  given. The mod's hook tells the simulation the units, and the simulation holds them.
- **The locks.** The mod replaces the engine's order functions of the simulation and the orders a platoon and a brain
  give. An order of the simulation to a list with held units goes to the others alone; one with none left is refused,
  and a refusal answers `nil`. The lists of a brain are not touched: the game's own victory condition reads them too.
- **The areas.** A thread of the simulation sees to them twice a second.

## What was read on the way (builds of FA Remastered, 2026-12-20 and 2026-12-21)

- The game loads an AI's builders and base templates only when it has seen an AI brain at the end of its own
  `OnCreateArmyBrain`; a brain switched after that sets the flag itself.
- The lobby sends an option of a mod to the game only when the host has set it (it fills in defaults for the map's
  options alone): an option that did not come is the mod's default, decided in the simulation.
- With one team alone the lobby puts the victory condition aside (`sandbox`): a game of one army never runs the victory
  condition a player gets against an opponent. The order check seats an opponent in the lobby for that.
- The game's victory condition (`demoralization` by default: an army whose Commander is gone is defeated) looks every
  half a second into the brain's `GetListOfUnits`. A filter that hid the locked units there from the AI hid the
  Commander the player had just ordered too, and the army was declared defeated at once, with every unit alive (the
  fourth play in a window ended that way at 2:20).
- `type()` answers `cfunction` for the engine's functions.
- `GetCurrentCommandSource()` keeps the last source that sent commands; it does not say who is calling.
- The engine's order functions append to what a unit has. A place is a table of three; a patrol is one call per point
  of its way.
- A brain's `GetListOfUnits` names every unit of the army in the category, unfinished and dead ones too, whatever is
  asked of it.
- The game's class system copies a method into every class: a method replaced on a base class is not the one an object
  finds.
- `Sync` is a message of one beat: the game empties it after each one.
- A control's place in the interface is its place on the screen: a parent's edge is not added (the game's own
  `LayoutHelpers` count a child's place out from its parent's). A panel's buttons set "from the panel's edge" came to
  lie at the screen's corner, under the panel of resources.
- The game's "control cluster" (`GetControlCluster()`) is the row of controls at the **bottom** of the screen, not the
  round buttons at the top centre: a panel hung under it lay off the screen. The panel is counted from the game's
  screen group (`GetGameParent()`, which fills the screen), and the check asserts that it is whole on the screen.
- Of the controls at a point the deepest one takes the click: the view of the world is deeper than a control made
  without a depth, and it took every click meant for such buttons.
- The engine has no circle to draw on the ground: a ring is the game's own ring of a ping, stretched to the ellipse the
  area makes on the screen. The game's own pings end after six seconds; a ping's marker (the crosshair) lives as long
  as the thread that pulses it is told to.
- The engine's Lua has no remainder operator.
- A patrol never ends of itself, and the AI takes back only units standing idle: units let go from a taken-back area
  with their patrol kept walking round it for good. They are stopped where they stand now.
- The order modes are made on the game's ping mode, and the engine ends that at a right click and at a changed
  selection as at a click (never cancelled; the game's own ping pings then too). The mod marks an area only when a
  world view has just heard a left press. A mouse event of this engine has no `ButtonName`: the buttons are
  `event.Modifiers.Left`, `.Right` and `.Middle`.
- The engine's order functions answer the command they made, and the game's scripts use the answer
  (`table.insert(commands, IssueFormAggressiveMove(units, ...))` in `IssueMoveAlongRoute`). An order refused with no
  answer at all killed the thread of an AI platoon in the player's sixth play in a window (2026-12-21, once in 17
  minutes): a refusal answers `nil` now, and an order to units of which some are held goes to the others.
- The game carries some orders of the player's out by its own callbacks, which order the units through the
  simulation's order functions: `Rebuild`, `PersistFerry`, `ClearCommands`, `ValidateAssist`, `AttackMove` and
  `SelectHighestEngineerAndAssist` in `SimCallbacks.lua`. The mod's wrappers would have refused them for a held unit
  (a rebuild would have been left behind a dummy repair order). The mod's hook of that file lets these six pass,
  along with `CopyOrders`, `DistributeOrders` and `LoadIntoTransports` when present in FAF.
- In this engine an attack-move by the Attack order and a click on the ground is an order of the engine itself (the
  queue says `Attack`); Alt and a right click is an `AggressiveMove`. Neither goes through the simulation's Lua.

## The check

Three files in `tests/`, each run without a window on a program of FA Remastered that sees the mod's folder (the
command line is at the top of each file), each with its control (`/ai off`). The order check seats an opponent AI in
the lobby: with one team alone the lobby puts the victory condition aside, and it is the game's real one that must go
on seeing a Commander the player has ordered.

| File | With the AI (Rush) | Control |
|---|---|---|
| `ai_plays.lua` | 3 checks: the player's army is played by the chosen AI; in 130 s an order came to the Commander and a building was made that nobody gave by hand | 4 |
| `player_order_wins.lua` | 8: the player's order reaches the Commander, the army is not declared defeated while it carries the order, nothing replaces it while it walks, it stands where it was sent, and the AI takes it back once it has stood idle | 8 |
| `areas.lua` | 43: two attack areas and one defend area marked by keys and clicks (Shift held for the second), each with its marker kept; the order mode ends with the click, and a right click or a changed selection ends it without a mark; the panel under the game's top buttons and centred on them; tanks sent to each area and reaching them; a direct order to one of them kept, an attack-move after it reaching the same tank, and the game's own clearing of the selected units' commands passing the lock; the attack areas taken back by the panel's own button, clicked as a player clicks it, and their tanks stopped; the game saved and loaded with the AI, the defend area, its marker and its ring | 4 |

The two files that take the AI as `/ai <key>` are run a third way, `/ai default`: the lobby's option is left as it
is, as a player leaves it who has set nothing, and Adaptive is to play by itself (3 and 43 more checks).

Read on 2026-12-21 on a Mac, on a build of FA Remastered (`c1fd39f3136b`): each of the eight runs `TEST done: 0
failed`, 116 checks in all. They run without a window. The program can take its own picture of the moment the areas
stand, without a window too: `--screenshot <file>` with `-- /ai rush /picture 1`. Seen that way on 2026-12-20 at 1920
by 1080 and at 1512 by 949 (the player's window): the panel under the round buttons at the top centre, its four
buttons clear of the panel of resources and of the score, and the rings and the markers of the three areas. What the
engine does not draw without a window is the world itself.

## Known limits of this version

- Only the game's own AIs play for the players. M28 does not, and FA Remastered's own AI does not: the engine loads its
  scripts only when an army of the game already plays it.
- With the option on, the AI plays for every human army of the game.
- A unit the AI had taken into one of its groups before you ordered it keeps its place in that group: the group's
  orders go to its other units, but the AI still counts it there.
- Areas are kept by land combat units only; navy and aircraft later.
- The radius of an area is the lobby's; a drag for one's own radius later.
- The game's ping flashes at each mark and is seen by allies, as any ping.

## License

MIT, see `LICENSE`.
