# 🎅 Christmas Rush

A 2D pixel-art platformer made with **Godot 4** during a hackathon.

## The story

This year, Christmas is different.

Santa's sleigh has been **stolen**. With no sleigh and no reindeer, Santa is stranded far from the North Pole,
in the lands where his enemies operate: **the Grinch**, **Frostina the ice queen** and **Glitch the rebel elf**.

But the presents still have to be delivered. In these places, magic **doors appear at random**, and each one
leads to a child's home. Santa has to reach every door and walk through it, so that **no child wakes up
without a present** on Christmas morning.

His enemies want the same doors. They race him to each one, and they throw snowballs, coal, pine cones and
cursed gifts at him to slow him down.

## How to play

- A door appears somewhere on the map. Get there first and walk through it to deliver.
- When a door is used, it disappears and a new one appears somewhere else.
- The first one to go through **3 doors** wins the level. If it's Santa, he moves on to the next world.
- Pick up objects and throw them at your rivals: a hit player is slowed down for a moment.
- Mystery boxes fall from the sky on parachutes.
- An arrow at the edge of the screen points to the door when it is off-screen.

## Worlds

| # | World | Antagonist |
|---|---|---|
| 1 | North Pole arena | – |
| 2 | Ice palace | Frostina |
| 3 | Toy factory | Glitch |

## Characters

| Character | Role |
|---|---|
| Santa Claus | The player |
| The Grinch | AI rival |
| Frostina | AI rival, the ice queen |
| Glitch | AI rival, a rebel elf |

The rivals are AI-controlled: they find their path to the door (walking, jumping, climbing ladders, dropping
from platforms), pick up objects and throw them at the other players.

## Controls

| Action | PS4 controller | Keyboard (AZERTY) |
|---|---|---|
| Move | Left stick / D-pad | Q D (or ← →) |
| Run | Square or R1 (hold) | Shift |
| Jump (short press = small jump) | Cross | Space |
| Long jump | Run + Cross | Shift + Space |
| Climb up / down a ladder | Stick / D-pad up and down | Z / S (or ↑ ↓) |
| Crouch | Stick / D-pad down | S (or ↓) |
| Pick up an object | Triangle | E |
| Throw an object | Circle | A (or F) |
| Pause / menu | Options | Esc |

Keys are read by physical position, so ZQSD on AZERTY is WASD on QWERTY. The controller vibrates on landings,
heavy falls, throws and pickups.

## Run the game

1. Install [Godot 4](https://godotengine.org/download) (made with 4.7).
2. Open Godot, click **Import** and select `project.godot`.
3. Press **F5**.

From a terminal on macOS:

```bash
/Applications/Godot.app/Contents/MacOS/Godot --path .
```

## Project structure

| Folder | Content |
|---|---|
| `scenes/` | Title screen, menu, the three arenas, the player |
| `scripts/` | Player controller, AI (`nav_graph.gd`, `ai_brain.gd`), race rules (`race.gd`), audio, UI |
| `assets/characters/` | Character sprites and animations, one folder and one JSON per character |
| `assets/maps/` | Arena maps, backgrounds and decor |
| `assets/objects/`, `assets/mystery_boxes/` | Throwable objects and mystery boxes |
| `assets/audio/` | Music and sound effects |
| `assets/ui/` | Title background and fonts |

See [ASSETS.md](ASSETS.md) for where the art and sound come from.
