# Architecture

Godot 4.7.2 with GDScript. The game uses true orthographic top-down 2D coordinates. World X runs right and world Y runs down, matching the unrotated screen axes. Isometric projection requires explicit approval.

| Scene | Responsibility |
| --- | --- |
| `scenes/ui/main_menu.tscn` | Startup scene. Start, Settings, and Exit. |
| `scenes/main/main.tscn` | Gameplay scene, loaded from the main menu. Composes the bunker, player, specimen, patrol markers, ambient lighting, and encounter HUD. |
| `scenes/world/bunker_test.tscn` | Six hand-authored areas with axis-aligned floor and wall polygons, static wall collision, and instances of two bulkheads. |
| `scenes/player/player.tscn` | CharacterBody2D with a smoothing Camera2D, proximity sensor, two lights, and HUD. |
| `scenes/predators/specimen_01.tscn` | CharacterBody2D, contact sensor, placeholder body, and local debug label. |
| `scenes/interactables/door.tscn` | Reusable bulkhead with a closed-state collider and doorway clearance sensor. |
| `scenes/interactables/item_pickup.tscn` | E-interactable world pickup for an `ItemDefinition` stack. |
| `scenes/objectives/*.tscn` | Breaker, cure terminal, and exit lift for the alpha objective chain. |

`scripts/player/player_controller.gd` handles normalized movement, converts viewport mouse coordinates to world-space aim, generates the flashlight texture on startup, and routes E to the nearest eligible Area2D in reach. Interactable areas expose `get_interaction_prompt()` and `interact()`. `scripts/interactables/door.gd` owns the door state and checks body overlap before closing.

Wall visuals and collision share the same axis-aligned footprints. The Camera2D ignores rotation and follows the player with position smoothing at 1.55× zoom. Movement uses normalized world X/Y input independently of the camera. Physics layer 1 is solid geometry, layer 2 is the player, and layer 3 is interactable areas, and layer 4 is the predator. Door clearance monitors both bodies. Layer 5 is solid glass and is included in both movement masks and the navigation grid. The player carries two PointLight2D nodes for directional and close-range visibility.

| Input | Actions |
| --- | --- |
| W, A, S, D | `move_up`, `move_left`, `move_down`, `move_right` |
| Shift | `sprint` |
| F3 | `predator_debug` |
| R | `restart_encounter` after contact |
| E | `interact` |
| Tab | `toggle_lock_mode` (Default ↔ Lock aim mode) |
| Mouse wheel | `region_next` / `region_previous` while locked |
| Esc | `ui_cancel`: closes the rest menu or sleep summary, else cancels a combat lock, else closes the journal or inventory, else opens or closes the pause menu |
| F | `toggle_flashlight` (cannot turn on with an empty battery) |
| I | `open_inventory` (real time, no pause) |
| B | `open_journal` (bestiary, real time, no pause) |
| M | `open_map` (full bunker map, real time, no pause) |
| Mouse | Aim the beam |

## Layout and predators

The player spawns in the fenced yard outside the bunker (`Outside` in `bunker_test.tscn`). The closed `EntranceDoor` leads into the Entrance, which opens onto the service corridor along with Quarantine. The closed `MaintenanceHatch` connects the service corridor up to Maintenance (the lift room), and from there the Central Corridor reaches the upper rooms.

`encounter.gd` drives every predator listed in `PREDATOR_PATROLS` (node name to patrol marker parent): `Specimen01` uses `Patrol` upstairs, and `Specimen02` (another `specimen_01.tscn` instance) uses `PatrolLower`. All predators hear the player, doors, and objective noise, strike through the same health rules, count toward fear, and freeze when the run ends. Specimen 01 alone feeds the debug panel and the abstract sleep simulation. The other predators have their processing disabled while the player rests. Predators cannot open bulkheads, so Specimen 02 stays downstairs until the hatch is opened.

## Objective and ending

The alpha run is won by recovering the cure research and escaping. `scripts/main/objective_tracker.gd` (added by `encounter.gd` as `ObjectiveTracker`) owns the step state and shows the current objective at the top of the screen and in the pause menu. The props under `ObjectiveProps` in `main.tscn` signal up; the tracker gates them by calling down.

1. **Restore power.** `scenes/objectives/breaker.tscn` in Storage. One use, emits a 450 noise.
2. **Download the cure research.** `scenes/objectives/cure_terminal.tscn` in the Laboratory. Needs power. Holding E for `download_seconds` (6) copies the research; releasing E, moving beyond 72 pixels, or taking a hit pauses it with progress kept. It emits a 380 noise every 2 seconds while downloading. Completion also issues the lift keycard.
3. **Escape.** `scenes/objectives/exit_lift.tscn` in Maintenance. Needs the cure and keycard. Calling it emits a 600 noise and starts an 8-second countdown; arrival opens the doors with a 420 noise, and stepping into the cabin wins.

Objective noise goes through the same predator hearing as footsteps, so the predator's hearing range caps the effective radius. Both outcomes go through `encounter._end_run()`, which stops survival, locks and freezes the actors, blocks the pause menu, and opens `scripts/ui/end_screen.gd` with the cause and run stats (real play time, in-game time survived, hits taken, items used, bestiary regions confirmed) plus Retry and Main menu. R still restarts.

## Minimap and danger zones

`encounter.gd` adds `scripts/map/map_knowledge.gd` (`MapKnowledge`) and `scripts/map/map_overlay.gd` (`MapOverlay`). The overlay draws a north-up corner minimap and, on M, a full-screen map; neither pauses. Both are `scripts/map/map_view.gd` instances over the same knowledge.

- **Discovery.** Rooms are the bunker floor polygons listed in `room_names`. A room is drawn only after the player has stood in it; undiscovered space stays black.
- **Links.** Two rooms link when any point along their shared edge is free of solid and glass collision. Links rebuild two physics ticks after any bulkhead changes, so they follow open and closed doors.
- **Noise echo.** Every noise the predator can hear (footsteps, doors, objective props) is also sent to `add_noise()` and drawn as a ring that expands to the true noise radius and fades over `noise_echo_seconds`. Repeats from the same spot within 0.3 s fold into one ring.
- **Creature footsteps.** Every predator emits `footstep` while moving (every 0.5 s with a 170 radius on patrol, every 0.3 s with a 300 radius while charging). `add_creature_step()` records a step only when the player is within its radius, halved when a wall or closed door is between them. A heard step draws a smaller orange-red ring and a footprint dot that fades over `footprint_seconds` (5), wherever it is, even in undiscovered space.
- **Danger.** A room turns red for `detection_memory_seconds` (12) when the player hears a creature step in it, or, checked every 0.1 s, when a combat target in it is currently perceived (`CombatController.can_perceive`: line of sight and lit, like targeting). Discovered rooms linked to a red room are red-near (lighter red). All other discovered rooms are yellow: no creature detected, never guaranteed safe.
- **Markers.** Doors near discovered rooms are drawn green when open and red when closed. The current objective prop gets a gold diamond once its room is discovered. The player is a triangle pointing along the flashlight.

## Menus and settings

`scripts/ui/main_menu.gd` builds the startup menu. `encounter.gd` adds `scripts/ui/pause_menu.gd` as the first child of the main scene so unhandled Esc reaches it only after the rest menu, sleep summary, and combat lock decline it. The pause menu runs with `PROCESS_MODE_ALWAYS`, pauses the tree, and offers Resume, Settings, Main menu, and Exit game. It also opens when the window loses focus. `scripts/ui/settings_panel.gd` is shared by both menus. The `GameSettings` autoload (`scripts/main/game_settings.gd`) stores master volume, fullscreen, V-Sync, and the starting aim mode in `user://settings.cfg`, applies them on load and on every change, and `CombatController` reads the starting aim mode when the gameplay scene loads.

## Inventory, battery, and healing

Items are `ItemDefinition` resources (`scripts/inventory/item_definition.gd`) stored in `resources/items/`: `battery.tres` (stack 4, restores 100% charge) and `medkit.tres` (stack 3, restores 50 health). The player's `Inventory` node holds six stack slots and uses the player's `apply_item()` through its `applier` Callable, so an item is consumed only when its effect applied; a medkit at full health or a battery at full charge is kept. `InventoryPanel` (I) shows a Main section for carried gear (flashlight state and charge, pulse emitter recovery) and a Bag grid where clicking a stack uses it. The panel and the bestiary journal never pause the tree.

`FlashlightBattery` drains only the main beam: 100% lasts `full_charge_seconds` (180) of use. At or below 20% the beam dims to 60% energy and flickers; at 0% it switches off and F cannot turn it back on until a battery is used. The radial spill light needs no battery. Combat visibility samples the beam's current energy, so a weak or dead flashlight also weakens target acquisition.

`scenes/interactables/item_pickup.tscn` is an E-interactable on layer 3. The main scene places a battery in the shelter, a medkit in the central corridor, a battery in the east corridor, and a medkit in the research lab. The encounter connects each pickup's `collect_requested` to the inventory and leaves any overflow on the floor. Resting at the cot heals `rest_heal_per_minute` (25 per in-game hour) alongside fatigue recovery, and the sleep summary reports health recovered.

## Bestiary journal

`CombatBestiary` records each observed species with its display name and anatomy regions, and emits `changed` when a species or region is newly recorded. `scripts/ui/bestiary_journal.gd` (B) lists every observed species with its confirmed region count, and shows each region's discovery text once a hit has confirmed it.

## Specimen 01

`scripts/predators/specimen_01.gd` owns PATROL, INVESTIGATE, CHASE, SEARCH, and RETURN_TO_PATROL. The specimen is blind. It senses the player in two ways. **Smell** gives the exact position: within `smell_radius` (90) with no wall, glass, or closed bulkhead in between, or, while the player is bleeding, within `bleed_smell_radius` (420) of walkable distance on the navigation grid, so closed doors still stop it. **Hearing** (`hear_noise`) gives an approximate position: outside a chase it starts an investigation, and during a chase every heard noise refreshes the target and resets the lost-contact timer, so a noisy player is never shaken off. Losing both for `target_memory_duration` (2 s) starts a search around the last known position, then a return to patrol. The sensory organs region dulls both smell and hearing while impaired.

`scripts/predators/bunker_navigation.gd` builds an AStarGrid2D from the bunker floor extents, wall collision footprints, and closed bulkhead shapes. Cells are 12 pixels wide with 15 pixels of obstacle clearance. Diagonals require free neighboring cells. Routes rebuild when a bulkhead changes state. The grid start must be physically reachable from the current body position, and a final chase approach is restricted to a short clear segment after a route. An unreachable goal produces a partial path to the reachable side. The specimen has no door interaction. If enclosed with every patrol point outside, it watches the reachable side and can resume its return when the route reopens.

Player sprint steps and bulkhead changes emit a position and audible radius. The encounter relays these events to the predator. Hearing caps the radius by its own range and snaps the origin to a 24-pixel grid, avoiding continuous tracking. Contact makes the specimen emit `struck_player`. The encounter applies the hit to the player's `Health` component (`scripts/player/player_health.gd`): each landed hit removes `hit_fraction` (0.5) of 100 maximum health and grants 1.5 seconds of invulnerability, shown as a blink and in the bottom-left health bar. A surviving hit calls `begin_strike_recovery()`, which holds the specimen still for `strike_recovery_seconds` (1.2) before it resumes pursuit; overlapping contact is rechecked every physics tick, so standing inside the specimen is hit again once invulnerability ends. The hit that empties health calls `confirm_catch()`, and the encounter freezes the actors and reloads the scene on R. Health returns only through medkits and rest.

Each landed hit also makes the player bleed for `bleed_seconds` (45): the HUD shows BLEEDING with a countdown and blood drops fall on the floor. Any healing (medkit or rest) stops the bleeding.

Predator exports cover patrol and chase speeds, smell and bleed-smell ranges, hearing range, footstep interval and radius, investigation and search durations, memory grace, and detection interval. Player exports cover sprint speed, audible radius, and distance between sprint steps. Doors expose their audible radius.

F3 toggles an on-screen history of the last five states and local world overlays for smell and hearing ranges, destination, path, last sighting, and detection status. Both views default to hidden.

## Lighting and visibility

The main canvas uses near-black CanvasModulate ambience. A separate background canvas supplies the dark exterior color. The player character uses a dim unshaded material for readability. The flashlight builds a soft cone texture once on startup. Its exported range is 355 world pixels and its full cone angle is 40 degrees by default. F toggles the flashlight while the short radial light stays active.

Both lights use native Godot 2D shadows. `wall_occlusion.gd` builds a LightOccluder2D from each enabled, shadow-casting wall collider at startup. The shelter and storage panes live on a separate static body, outside wall occluder generation. They allow light and sight in both directions. Light-only shading still determines whether the specimen is drawn. Each bulkhead builds its occluder from the blocker rectangle. The same successful interaction that updates the blocker, panel, and navigation signal enables or disables the door's occluder.

The specimen's body and markings use an additive, light-only CanvasItemMaterial. Only illumination reaching those pixels contributes color, and the additive blend preserves the background when the contribution is zero. Any compatible shadowed light can reveal the specimen. This changes visual rendering only. Perception, navigation, noise, collision, and F3 debugging still operate independently.

The bunker has three always-on, shadow-casting point lights under `Bunker/FixedLights`, with a shared radial falloff texture. The specimen also requires a clear line from the player before drawing its light-only silhouette. It reuses the opaque-geometry ray at the perception update interval. Contact checks also include glass. The silhouette is only what the player sees; the specimen's own detection uses smell and hearing.

## Time, fatigue, and rest

`Survival` in the main scene owns elapsed in-game minutes and fatigue. The default clock rate is one in-game minute per real second. The player reports actual sprint movement for the higher fatigue rate. Fatigue caps at 100 and appears with its current condition in the HUD.

The shelter cot offers 2, 4, or 6 hours. During rest, `survival.gd` advances adjustable five-minute batches over a short real-time window. `specimen_01.gd` advances its existing goals, timers, and waypoint progress on the same AStar collision graph. The body stays still during abstract simulation. Each logical segment is swept against physical geometry, and the final logical position transfers back to the body on waking. Smelling the player with a reachable route interrupts rest. Contact resumes its normal encounter behavior.

The shelter entrance Area2D records awake visits, and logical entrance crossings can reveal the same persistent scratch marks during sleep. `sleep_journal.gd` records timestamped events with approximate locations. Distance and an opaque-geometry ray attenuate sounds before the summary shows up to three consolidated observations. F3 shows mode, physical and logical position, route, and recent events. Scene restart clears marks, clock, and fatigue.

## Predator memory

`predator_memory.gd` holds up to 48 timestamped records for sightings, sounds, blocked doors, successful approaches, and investigation outcomes. Repeated observations reinforce strength after per-type cooldowns. Strength decays using in-game time in both simulation modes. Door failures and successes have twice the configurable half-life of ordinary observations.

`specimen_01.gd` scores local investigation and patrol alternatives using activity, successful approaches, and door failures. Learned alternatives must have a currently reachable path through previously visited cells. Small seeded variation breaks close scores. Blocker memory requires encountering the door at an actual route endpoint, and repeated failures shorten the investigation. Reopening a door reduces its historical penalty. Current smell contact still takes priority for chase.

The same memory and route decisions run during awake physics and abstract sleep. F3 lists recent strengths, blocked-door counts, the strongest observed location, and the current route preference. Journal entries remain based on perceived activity.

## Combat Alpha C0.01

The player owns a CombatController, CharacterCondition, and CombatHUD. LMB locks a visible creature on the first click and attempts a shot on subsequent world clicks. Keys 1–4 and HUD buttons select regions, and the mouse wheel cycles them while locked (`region_next` wheel down, `region_previous` wheel up, wrapping at both ends). RMB or Escape cancels lock. Tab toggles the aim mode, shown under the fear readout. Default mode keeps click-to-lock. Lock mode automatically locks the nearest visible creature inside acquisition range, re-acquires after a lock is lost, and switches to another visible creature when mouse movement points the aim within `lock_switch_cone_degrees` (35°) of it and at least `lock_switch_margin_degrees` (12°) closer than the current target. RMB or Escape in Lock mode cancels and returns to Default mode. Ctrl performs a 120-pixel crouch jump in the held movement direction or backward from aim when stationary. The crouch pose ends with the dash or on impact, and normal movement resumes. Two dashes can chain back to back; a third is blocked until 2.5 seconds pass after the last dash (`crouch_dash_chain_limit`, `crouch_dash_cooldown_seconds`), and a single dash followed by the same pause also resets the chain. Alt holds slow walk, and Shift sprints when other modes permit. Target lock caps movement, disables sprint, and centers the camera on the target's last visible position. Releasing the lock restores player follow. Each movement mode emits its own footstep radius.

CombatTarget advertises a creature's anatomy and lifetime. CombatRegion resources define names, difficulty, effects, duration, injury, and discovery text. CombatAnatomy owns health and effect deadlines in world minutes. Specimen 01 reads them in awake and abstract movement and perception. Forelimb impairment is stored for later combat behavior. Torso injury persists across sleep and defeat stops the specimen in both modes.

CombatVisibility checks target presentation, opaque geometry, and the light level at the target center. The attack ray also blocks on glass. CombatResolver validates range, visibility, obstruction, and recovery before rolling. Accuracy is base plus proficiency minus fear, authoritative fatigue, region difficulty, movement, and distance penalties, then clamped by CombatProfile. Default shot recovery is 0.35 seconds before the fear modifier. Fear rises with nearby danger or pursuit and settles when safe.

The session bestiary starts unknown. Visual lock records observation, and a successful hit confirms only that region's effect. CombatHUD displays the current selection, discovered information, recovery, and feedback. F3 adds accuracy factors and active impairments. Sleep cancels lock, and the game clock still advances injury timers.
