# Parity with the Java mod

**Parity: 33%** (28 of 86 rows are Same). Audited 2026-12-05.

- Port audited: **7.0.3-alpha.1** (Sunrise Dev `814d486`).
- Original: Hostile Neural Networks 26.1.2-7.0.0 by Shadows_of_Fire.
- Evidence: the code, the original jar, and in-game runs of earlier builds of this port (2026-11-24 to 2026-11-29: smoke test 42/42, feature, outline and command tests, screenshots). 7.0.3-alpha.1 itself is build-checked only; it has not been run in game on `814d486`.
- A row without in-game or test evidence is Untested, even where the code and data are in place. Untested rows do not count as Same.
- The earlier release, 7.0.2, also lacks the Data Center outline, `/hnn_client set_hud_pos`, the drawn mob on model icons and the animated JEI cards.

| Status | Rows |
|---|---|
| Same | 28 |
| Differs | 6 |
| Missing | 6 |
| Engine-blocked | 1 |
| Untested | 45 |
| **Total** | **86** |

## Blocks and items

| Feature | Status | Notes |
|---|---|---|
| Simulation Chamber block | Same | Places facing the player (in-game test). |
| Loot Fabricator block | Same | Placed and used (smoke test). |
| Data Center block | Same | Placed and used (smoke test). |
| Data Center IO Port block and its modes | Same | Modes cycle by hand with the message (in-game test). |
| Machines' block drops (loot tables) | Untested |  |
| Machines' contents when broken | Untested |  |
| Data Model item and per-mob name | Same | Used by every machine test. |
| Mob Prediction items: per-mob name and tint | Same | Name test and screenshot. |
| Generalized predictions (Overworld, Nether, End, Twilight) | Untested | Only the Overworld one came out in tests. |
| Prediction Matrix | Same | Consumed by the chamber (smoke test). |
| Creative tab with every model and prediction | Untested |  |
| Crafting recipes (8 machine and tool recipes) | Untested | Same files as the Java mod; not crafted in game. |
| Living Matter recipes | Untested | Same files as the Java mod; not crafted in game. |

## Data models

| Feature | Status | Notes |
|---|---|---|
| Zombie and cow data models | Same | Simulated, fabricated and trained in tests. |
| The other 35 vanilla mob data models | Untested | Same data as the Java mod, built into the port. |
| Data models for other mods' mobs | Untested |  |
| 9 block (ore) data models | Untested | Off by default, as in the Java mod. |
| Model variants (one model matching several mobs) | Untested |  |
| Model tiers: names, data thresholds, accuracy, progression | Untested | Only that a Faulty model cannot simulate is tested. |
| Datapacks can add or change data models and tiers | Differs | The models and tiers are built into the mod; a datapack cannot add or change them. |

## Gathering data

| Feature | Status | Notes |
|---|---|---|
| Attune a blank model to a mob (right-click) | Same | In-game test. |
| Attune a blank model to a block | Untested |  |
| A kill trains the models in the Deep Learner | Same | Smoke test. |
| Mining a block trains block models (Silk Touch rule) | Untested |  |

## Deep Learner

| Feature | Status | Notes |
|---|---|---|
| Screen: put models in and take them out | Untested | Only the empty screen was captured. |
| Screen: model information and mob statistics | Differs | Health, armour and experience come from a built-in table; animals' experience shows the middle value, 2. |
| Mob preview in the screens | Untested | The screens draw the mob where the game can; not captured in game. |
| HUD with the held learner's models | Untested |  |
| Tooltip with the models' data bars | Untested |  |

## Simulation Chamber

| Feature | Status | Notes |
|---|---|---|
| Simulation cycle: matrix and energy in, base drop and prediction out | Same | Smoke and in-game tests; 128 FE a tick for the zombie. |
| A Faulty model cannot simulate | Same | In-game test. |
| Prediction chance by model accuracy | Untested |  |
| Redstone control modes (all three machines) | Untested |  |
| Status and failure messages on the machine screens | Untested |  |
| Screen, slots and shift-click rules | Same | Smoke test and screenshot. |
| Hopper automation | Same | A hopper inserts only what is valid and cannot pull the model out. |

## Loot Fabricator

| Feature | Status | Notes |
|---|---|---|
| Choose a drop and fabricate it | Same | Smoke test. |
| Queue mode (several drops in turn) | Untested | The mode button is tested, not production from a queue. |
| Screen, slots and shift-click rules | Same | Smoke test and screenshot. |
| Item and energy automation (hoppers, pipes, cables) | Untested |  |
| Fabrication Directive: copy and apply selections | Same | In-game test. |
| Fabrication Directive tooltip listing stored selections | Differs | Only the first stored selection is listed; the Java tooltip scrolls through them. |

## Data Center

| Feature | Status | Notes |
|---|---|---|
| Multiblock shell validation and breaking | Same | In-game test. |
| Floor and wall block tags | Same | Shell of obsidian and black stained glass forms. |
| Messages explaining an invalid shell | Untested |  |
| Simulation: drop selection needed, outputs and base drop | Same | In-game test with one model. |
| Several models running at once | Untested |  |
| Inputs port takes items from a hopper | Same | In-game test. |
| Outputs port automation | Untested |  |
| Energy port | Untested |  |
| Screen, slots and shift-click rules | Same | Smoke test and screenshot. |
| Drop configuration screen (fixed and queue) | Same | In-game test. |
| Keeps its chunks loaded | Untested |  |
| Outline around a formed shell | Same | Shows on a formed shell and goes when it breaks (in-game test). |
| Floating mobs (ghosts) inside the Data Center | Engine-blocked | Needs [sunrise#5275](https://github.com/sunrise-org/sunrise/issues/5275). |

## Looks and tooltips

| Feature | Status | Notes |
|---|---|---|
| Data Model item drawing its mob in inventories | Same | Zombie, creeper, blaze, Ender Dragon, enderman and spider seen (screenshot). |
| Data Model item drawing its mob in hand and in the world | Missing | Only the frame is drawn. |
| Data Model tooltip (tier, data, cost, variants) | Untested |  |
| Item and machine descriptions in tooltips | Untested |  |
| Coloured tooltip frame for the mod's items | Untested |  |
| Translations (8 languages) | Untested | Same files as the Java mod; only English was seen in game. |

## Configuration

| Feature | Status | Notes |
|---|---|---|
| Right Click To Attune | Untested |  |
| Action Upgrades Model | Untested |  |
| Sim Chamber Upgrades Model | Untested |  |
| Continuous Accuracy | Untested |  |
| Enable Block Data Models | Untested |  |
| Data Center Sim Cost Multiplier | Untested |  |
| Sim Chamber Power Cap | Differs | Read once when the game starts. |
| Loot Fab Power Cap | Differs | Read once when the game starts. |
| Data Center Power Cap | Differs | Read once when the game starts. |
| Loot Fab Power Cost | Untested |  |
| Deep Learner HUD position | Untested |  |
| Server settings sent to clients | Untested |  |

## Commands

| Feature | Status | Notes |
|---|---|---|
| `/hostilenetworks give_model` | Same | Gives the model and its chat line (in-game test). |
| `/hostilenetworks generate_model_json` | Missing | No way yet to roll a mob's death loot with a killer or write raw data pack files. |
| `/hostilenetworks update_model_json` | Missing | Same reason. |
| `/hostilenetworks generate_all` | Missing | Same reason. |
| `/hostilenetworks datafix_all` | Missing | Same reason. |
| `/hnn_client set_hud_pos` | Same | The position is saved (in-game test). |

## Integrations

| Feature | Status | Notes |
|---|---|---|
| JEI: Simulation Chamber category | Untested | Moved to Sunrise's built-in JEI; not seen in game since. |
| JEI: Loot Fabricator category | Untested | Moved to Sunrise's built-in JEI; not seen in game since. |
| JEI: per-model subtypes for models and predictions | Untested | Moved to Sunrise's built-in JEI; not seen in game since. |
| JEI: crafting stations for both categories | Untested |  |
| JEI: Data Center and IO port information pages | Untested | Each is one paragraph per card. |
| Jade: the IO port's mode, with its config switch | Same | Mode line seen in game (screenshot). |
| Curios: Deep Learner slot and open key | Missing | Curios is not available on Sunrise. |
