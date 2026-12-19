# Development log

## Alpha 0.01

Built the first playable 2D isometric bunker. The player can move with normalized WASD input, explore six connected areas, interact with two bulkheads, and aim and toggle a flashlight. Interaction prompts show when a bulkhead is in range and when its doorway must be cleared.

Created the main, bunker, player, and door scenes under `scenes/` and the player and door scripts under `scripts/`. Updated `project.godot` with the startup scene and input bindings. Preserved the original `node_2d.tscn` and the Godot AI plugin configuration.

### Verification

- Launched the project from its configured main scene through the live Godot editor. The game helper connected and returned no startup errors. Captured the rendered isometric bunker and flashlight.
- Ran 28 headless runtime checks on a temporary copy of the gameplay scenes, scripts, and input settings without the editor add-on. All passed, covering four keyboard directions, normalized diagonals, camera follow, solid walls, both bulkheads, three open room connections, prompt range, safe closing, and flashlight toggling.
- Sent mouse motion to the live game and verified the flashlight rotated from directly right to directly up.

Placeholder geometry and visuals remain. The flashlight has soft falloff and currently shines across walls. The bunker has no simulation or progression systems yet.

## Alpha 0.01 perspective correction

The original bunker scene baked isometric coordinates into its floors, seams, signs, wall collision, and door placement. WASD already produced axis-aligned velocity. The diagonal layout made straight movement appear skewed relative to the rooms.

Re-authored the bunker in true orthographic top-down 2D coordinates and aligned the door instances and spawn to that grid. Set the following camera to 1.55× zoom with rotation ignored. Preserved the room connections, controllers, flashlight, and input bindings. Isometric projection requires explicit approval.

The main scene launched in the live editor without reported startup errors. All 27 headless checks passed, covering world and screen displacement for each key, normalized diagonals, camera follow, wall and bulkhead collision, door interaction and safe closing, the three unobstructed entrances, and flashlight toggling. In the live game, a capture showed axis-aligned walls and a centered player, and injected mouse motion aimed the beam right and up at the new zoom.

## Alpha 0.02 — Specimen 01

Added one reusable predator with patrol, sight-triggered chase, sound investigation, last-known-position search, and return to patrol. Walls and closed bulkheads block both movement and sight. Players can sprint to escape, break line of sight, and close a clear bulkhead. Capture freezes the encounter and R reloads it.

Added `scenes/predators/specimen_01.tscn`, `scripts/predators/specimen_01.gd`, `scripts/predators/bunker_navigation.gd`, and `scripts/main/encounter.gd`. Updated the main, player, and door scenes, the existing player and door controllers, and the project input mappings. The bunker map and its top-down geometry were preserved.

F3 displays the current state and its recent transitions on the HUD, even when the specimen is off-screen. Local debug drawing shows vision, navigation, destination, last sighting, and detection status.

### Verification

- Ran 25 checks in Godot 4.7.2 headless using the gameplay scene and original input settings without the editor add-on. All passed. They covered patrol, sight and facing, wall occlusion, a fixed audible source, chase routing, closed and open bulkheads, loss of sight and search, return to patrol, capture and restart, movement and flashlight regression, and F3 state history.
- Launched the main scene in the live editor. Verified mouse aiming there. Live play exposed a restart input-order error, which was fixed by consuming the input before reloading. Capture and restart passed the subsequent runtime suite.

Hearing uses distance without wall attenuation. The navigation grid assumes the bunker remains axis-aligned and uses the existing rectangular wall and bulkhead geometry. The placeholder flashlight has no effect on detection and does not cast wall shadows.

## Alpha 0.02.1 — Darkness and visibility

The previous flashlight used an alpha cone texture without shadow-enabled lights or light occluders. Physics colliders had no effect on rendering.

Added near-black ambience, a dark exterior, configurable flashlight range and angle, and two native shadow-casting player lights. All 14 walls generate occluders from their existing collision polygons. Bulkheads generate an occluder from the blocker and toggle it with the door state. The specimen uses an additive light-only material. Its AI and collision stay active in darkness. F3 information remains opt-in.

Changed the main, bunker, player, bulkhead, and specimen scenes. Added `scripts/world/wall_occlusion.gd` and updated the existing player and bulkhead controllers. The predator controller, navigation code, controls, and top-down layout were preserved.

### Verification

- In a live Godot preview, checked the beam stopping at a solid wall and a closed bulkhead, then reaching through the same bulkhead when opened. Also checked the near-dark scene when the flashlight was off.
- Compared paired captures with the specimen rendering enabled and disabled. The frames matched exactly behind a wall, behind a closed bulkhead, and outside the local light with the flashlight off. The frames differed when an open doorway, unobstructed flashlight beam, or local spill lit the specimen.
- Passed 13 headless regression checks for WASD, camera follow, wall and door collision, wall occluder alignment, flashlight toggle, predator patrol, and detection and chase through an open doorway with the flashlight off.

This milestone leaves a faint ambient floor and a small local spill so the player can orient without the flashlight. The specimen is still a placeholder whose visible pixels follow the lighting boundary. Darkness has no mechanical effect on its ability to detect the player.

### Fixed bunker lights

Added a cool security shelter lamp, amber corridor emergency lamp, and teal research lab lamp. All use existing wall and bulkhead occluders. Verified in Godot with the flashlight off that the corridor lamp reveals the specimen through the open storage bulkhead and the closed bulkhead conceals it, even when the corridor is lit.

## Alpha 0.03 — Time, fatigue, and rest

Added a clock and fatigue HUD, the Security Shelter cot, and predator-visit scratch marks. Updated `main.tscn`, `encounter.gd`, `player_controller.gd`, and `specimen_01.gd`. Added `survival.gd`, `shelter_bed.gd`, and `shelter_evidence.gd`.

All 28 headless checks passed. They covered the clock, sprint and critical fatigue, cot interaction and cancellation, all three durations, input lockout, recovery, continuous predator activity, closed-door rest, interruption and capture through an open route, and visit-triggered evidence with scene reset. Movement, camera follow, and flashlight toggling also passed. The live editor showed the cot menu and completed a two-hour rest while the predator moved.

The clock advances faster during rest while predator physics runs at normal speed. Fatigue is informational and does not change movement speed. Evidence is session-local.

## Alpha 0.03.1 — Glass and predator continuity

Glass already transmitted light, but the shared opaque ray hit its wall collider and hid the specimen. Moved glass to a separate collision layer. It still blocks both actors and navigation while allowing sight and light. Contact validation includes glass.

No position jump reproduced in the baseline traces. Patrol, investigation, rest, waking, and reopening the shelter bulkhead used normal collision movement. The visibility gate could hide the specimen while it continued moving, making reappearance look like a jump. Route starts now require a physical sweep from the body, and partial paths cannot trigger a long direct approach. F3 shows position, state, target, last sighting, velocity, and rest status.

Verified with Godot physics traces and live captures. Both actors were blocked by glass, lit glass revealed the specimen, and the same view without illumination hid it. Closed-door rest preserved the actor and a valid position. Reopening permitted pursuit through the doorway without relocating the body. The largest measured patrol/rest step was 1.42 pixels and the largest measured pursuit step was 3.69 pixels at 60 physics ticks per second.

## Alpha 0.03.2 — Abstract rest and sleep journal

Sleep now advances logical predator movement on the existing clearance grid in configurable five-minute batches. Swept segments preserve doors, windows, and walls. The ongoing route, state, and memory carry back to normal physics. Reachable detection interrupts rest. Actual entrance crossings leave scratch marks and can produce journal events. The summary shows elapsed sleep, recovered fatigue, and only perceived sounds.

All 25 headless Godot checks passed. They covered awake continuity, partial travel, safe wake and handoff, open and closed routes, glass, interruption and contact, evidence, hearing and event consolidation, full six-hour rest, dismissal, fatigue, movement, flashlight, and F3 diagnostics. A live Godot run also displayed the two-hour rest summary.

Sleep uses a simplified clock-to-travel scale of one second at existing AI speeds per simulated minute. Hearing uses distance and a single obstruction check, without acoustic propagation.

## Alpha 0.04 — Predator memory and behavioral adaptation

Specimen 01 now learns from sightings, repeated sounds, actual routes, blocked doors, and investigation outcomes. The same decaying memory informs awake and abstract decisions. Doors and glass keep their collision rules. F3 shows the learning diagnostics.

All 21 headless Godot checks passed across sight and chase, failure reinforcement and decay, door reopening, successful known routes, rejection of unexplored alternatives, continuous awake movement, sleep handoff, glass, fatigue, journal, evidence, flashlight occluders, and movement. The live editor also displayed the memory diagnostics. Traversal preferences apply to explored locations and paths. Alternate entrances to the same shelter are not available in this map.

## Combat Alpha C0.01

Added real-time creature targeting, region selection, pulse attack, stamina-independent movement modes, fear, anatomical effects, a session bestiary, and F3 combat diagnostics. Absence of light prevents initial lock. Walls and doors block attacks, and glass permits sight while stopping the attack. The predator continues moving while targeted.

Passed 45 runtime checks through the live Godot project, including user input and HUD routing, concealment and expiry, range and obstruction, fear and fatigue modifiers, all four regions, defeat and rest, and journal, memory, flashlight, and evidence regressions. A separate live preview showed the locked HUD and a leg hit with its accuracy breakdown.

## Combat Alpha C0.02 — Balancing, health, equipment, and bestiary journal

Measured pursuit combat with `tests/combat_balance_report.gd`, which runs the live accuracy formula against Specimen 01's regions over 4000 straight-line chases per scenario. Standing still always ended in contact, and a single leg hit let a locked, retreating player outpace the specimen. Leg slow dropped from 42% to 25% and from 10 to 4 in-game minutes, so the specimen still closes at about 37 pixels per second when slowed. Solo kills remain possible by design because predators are planned to appear in groups.

Rolls now chain twice before a 2.5-second cooldown. The mouse wheel cycles regions while locked. Tab toggles Lock aim mode, which auto-locks the nearest visible creature and switches targets when the aim moves toward another. The startup scene is now a main menu, Esc opens a pause menu when nothing else uses it, and a `GameSettings` autoload persists volume, fullscreen, V-Sync, and the starting aim mode.

Contact no longer ends the encounter outright. Each hit removes half of the player's 100 health, grants 1.5 seconds of invulnerability, and holds the specimen still for 1.2 seconds; the second hit is the catch. Health returns through medkits and through rest at 25 per in-game hour. The flashlight now runs on a 180-second battery that dims and flickers below 20% and cuts out when empty. A real-time inventory (I) separates carried gear from a six-slot bag, and four pickups are placed in the shelter, corridors, and lab. The bestiary journal (B) lists observed species and confirmed region effects.

### Verification

- `tests/run_all.ps1` runs eight headless checks plus the main-scene run. All passed. They covered roll chaining, wheel cycling, Lock mode acquisition, switching, and cancel, pause and Esc layering, settings persistence, the main-menu flow, half-health hits with invulnerability and specimen recovery, medkit and battery use without waste, battery drain, empty-beam lockout, low-charge dimming, bag overflow, the journal, pickups on open floor, glass and closed-bulkhead strike blocking, a strike through an open bulkhead, and a full two-hour rest healing 50 health.
- The project was placed under git with a baseline commit. A stale godot_ai updater backup that broke `--import` was moved outside the project.

None of the new menus, HUD elements, or Lock mode camera behavior have been checked in a rendered window yet. The balance report models open ground without walls or aiming error.

## Alpha A1 — Objective and ending

The run now has a goal: recover the cure research and escape. A breaker in Storage restores power, the Laboratory terminal copies the cure research over a six-second hold and issues the lift keycard, and the Maintenance lift arrives eight seconds after it is called. Each step is loud and goes through predator hearing, so progress draws Specimen 01. Releasing E, leaving the terminal, or taking a hit pauses the download without losing progress. The current objective shows at the top of the screen and in the pause menu.

Both outcomes open a new end screen with the cause, real and in-game time, hits taken, items used, and bestiary regions confirmed, plus Retry and Main menu. It replaces the old caught overlay. The pause menu is blocked once a run ends.

### Verification

- `tests/test_objectives.gd` passed. It covered props on open floor and reachable from the shelter, terminal and lift gating before their prerequisites, single-use breaker, breaker noise pulling the specimen out of patrol, hold, release, and hit interruption of the download with progress kept, completion granting cure and keycard, the lift countdown, boarding into the win screen with stats, and the blocked pause menu.
- The full suite (nine checks plus the main-scene run) passed.

The end screen, objective line, and prop visuals have not been checked in a rendered window yet.

## Minimap with noise echo and danger zones

A north-up corner minimap is always on, and M opens a full-screen map without pausing. Rooms appear only after the player enters them. Every noise the predator can hear also draws an expanding ring at its true radius. Discovered rooms are tinted yellow when no creature has been detected there, which is never a guarantee of safety. A room where the player currently sees a creature turns red and holds red for 12 seconds after losing sight; discovered rooms with an open passage to it turn a lighter red. Doors show open or closed, and the current objective gets a marker once its room is discovered.

### Verification

- `tests/test_minimap.gd` passed: six rooms registered, only the shelter known at spawn, rooms unlocking on entry, links following door state, breaker noise echo with its true radius, red, red-near, and yellow-behind-a-closed-door, red fading after the memory window, echoes fading, and M toggling the full map.
- The full suite (ten checks plus the main-scene run) passed.

Not yet checked in a rendered window: minimap position against the top-right combat HUD, colors, and ring readability.

## Lower level: service corridor, archive, quarantine

The bunker now extends below Maintenance, the lift room. A new Maintenance hatch (a bulkhead, closed at start) leads down into a full-width service corridor with an orange emergency lamp. Open doorways off that corridor lead into two rooms the size of Maintenance: the records archive (battery pickup) and quarantine (medkit pickup, fungal growth). Ventilation has no way down. The old outer bottom wall is now the divider between the upper rooms and the service corridor. The Maintenance and Ventilation divider was extended to close the gap this would have opened.

Navigation, light occlusion, and the minimap read the room polygons and wall colliders directly, so they cover the new area without code changes. The minimap room list gained the three rooms. Specimen 01's patrol is unchanged, because it cannot open bulkheads and a patrol point behind the closed hatch would stall it.

### Verification

- `tests/test_minimap.gd` passed with nine rooms. New link checks: the hatch separates and then joins Maintenance and the service corridor; the corridor opens into both rooms; ventilation, archive, and quarantine stay walled off from one another. Both new pickups are reachable on the navigation grid from the shelter with the doors open.
- `tests/test_c002_regressions.gd` now expects six pickups. The full suite passed.

Not yet checked in a rendered window.

## Outside start, Entrance, and Specimen 02

The records archive is now the Entrance. The run starts in a fenced yard outside the bunker, lit by a dim floodlight. The player enters through a new bunker entrance bulkhead into the Entrance, then crosses the service corridor and opens the Maintenance hatch to reach the upper level. The minimap now has ten areas, including Outside.

A second predator, Specimen 02, is another instance of the Specimen 01 scene. It patrols the service corridor, Quarantine, and the Entrance. The encounter now drives a list of predators: noise relay, strikes and catches, fear threat, reveal toggle, and the end-of-run freeze cover all of them. Only Specimen 01 runs the abstract sleep simulation; the others hold still while the player rests. The caught message no longer names a specific specimen.

### Verification

- New `tests/test_second_predator.gd` passed. It checks the outside spawn, that the entrance starts closed, and that the encounter drives two predators. Specimen 02 patrols at least four map cells over 40 seconds, never rises above the closed hatch, and stays undisturbed while the player is outside. It hears player noise, and its hit takes half health and starts strike recovery. Its second hit ends the run with it frozen.
- The minimap and objective tests were updated for the outside spawn: shelter, storage, lab, lift, and both lower pickups are reachable from the yard with the doors open. Outside and Entrance link only when the bunker door is open. Both tests hold Specimen 02 away.
- The full suite passed.

Not yet checked in a rendered window.

## Blind predators: sound and smell, bleeding, heard creature steps

Predators no longer see. Each one smells the player within 90 pixels when no wall, glass, or closed bulkhead is between them, and hears noise as before. While chasing, every heard noise refreshes its target and keeps the chase going, so moving quietly is how to lose it. A landed hit makes the player bleed for 45 seconds, shown in the HUD with blood drops on the floor. While bleeding, the player can be smelled from 420 pixels of walkable distance, which closed doors still block. A medkit or rest stops the bleeding. Damage to the sensory organs now dulls smell and hearing instead of vision.

Predators now make footsteps while moving: every 0.5 seconds with a 170 radius on patrol, every 0.3 seconds with a 300 radius while charging. When the player is within earshot (halved through walls and closed doors), each step shows on the minimap as an orange-red ring and a fading footprint dot, even in undiscovered space, and marks its room red. Seeing a creature in the flashlight still marks red too.

### Verification

- New `tests/test_blind_senses.gd` passed. It covers:
  - smell: a silent player 200 pixels away in the open goes unsensed; 70 pixels in the open is smelled; a closed bulkhead or glass blocks smell and an open bulkhead lets it through.
  - bleeding: a landed hit starts it; a bleeding player is smelled from across the shelter door when it is open, but not when it is closed; healing stops it, and it also ends on its own.
  - noise keeps a chase alive, refreshing the target and the timer.
  - creature steps: heard near, not heard far, muffled through a door but still heard at close range; a heard step leaves a footprint and a ring and marks the room red; a walking specimen produces heard steps.
- The full suite passed. The balance report is unchanged, because it models a chase already under way. The warning scan found nothing.

Not yet checked in a rendered window: footprint and ring readability, the BLEEDING label, and the blood drops.

## Lunger (enemy milestone 1) and shared enemy core

Added the shared pieces both new enemies need:
- a static stimulus bus, which now carries the Specimen's hearing;
- a 32 px tile unit;
- a generic child-node state machine;
- `Health.take_damage(amount, knockback)` with player knockback;
- an anatomy damage multiplier;
- breakable barricades that navigation treats as obstacles;
- welded doors.

Added the Lunger, a sighted host that shuffles at 0.4x player walk. It telegraphs a 1.2 s windup, then chains up to three 4-tile dashes with 0.45 s twitching re-aims between them. It lands at most one 25-damage hit per combo. Hitting a wall stuns it for 1.5 s. After a combo it recovers for 3 s, taking 1.5x damage, then cools down for 4 s. It is leashed 12 tiles from home, and every dash and impact is a 12-tile noise. It lives in a new test room only.

Canon change: only the Specimens are blind. They will sense a carried light once the light aura lands in milestone 2.

### Verification

- New `tests/test_lunger.gd` passed in `scenes/test_rooms/lunger_test_room.tscn`. It covers:
  - a walking bot that sidesteps at a right angle 0.25 s into each tell avoids every dash of a full three-dash combo, from 60, 100 and 140 px;
  - a player standing still is hit exactly once per combo (100 to 75 health);
  - the windup is at least 0.45 s;
  - a pillar dash stuns it for 1.5 s, stopping at the pillar face;
  - recovery takes 1.5x damage, and normal damage applies outside it;
  - two dashes break the barricade and open its navigation route;
  - the welded door stuns the dash, stays shut and cannot be opened;
  - dash noise is 12 tiles on the stimulus bus and alerts the Specimen behind the welded door;
  - it walks home when leashed;
  - it is never inside a wall or door on any tick.
- The full suite and the main scene check passed.

Not yet checked in a rendered window or by hand: the windup swell and glow, the twitch readability, knockback feel, the leg cripple (only the code path exists; it is not tested), and the debug overlay drawing.

## Lunger tuning: faster dashes, visible cooldown

The dash now takes 0.15 s instead of 0.25 s, about 850 px/s over the same 4 tiles. The aim lock lead rose from 0.15 to 0.2 s, so a sidestep at walk speed still clears the line. During the 4 s cooldown after a combo, the body dims and pulses to show it is spent. The test room now starts with the Lunger on screen, and its lamps are brighter. The windup halo is larger and orange.

The dodge bot in `tests/test_lunger.gd` now picks one sidestep direction per tell, toward more open floor, and holds it. Before, a lookahead that touched the Lunger's body made it flip sides every tick. A run where the dodge baits a dash into a wall counts as a pass, and at least one full three-dash combo must be dodged.

### Verification

- `tests/test_lunger.gd` passed.

Not yet checked by hand: the cooldown pulse.

## Lunger: no pause between dashes

By design decision, `reaim_seconds` is now 0. The three dashes chain back to back after the 1.2 s windup, which is now the only tell. Each dash aims at the player's position when it starts. This drops the brief's rule of at least 0.45 s of tell per attack for dashes 2 and 3. A combo still lands at most one 25-damage hit.

Not run: `tests/test_lunger.gd`, whose dodge checks assumed a pause between dashes.

## Lunger: two dashes per combo

`dashes_per_combo` is now 2. After the 1.2 s windup come two 4-tile dashes back to back, then recovery (3 s, 1.5x damage) and cooldown (4 s).

## Wall muffling for all stimuli; Lunger tests updated to the current tuning

Walls and doors now muffle every stimulus by one rule, as the planner specified:
- a closed door or barricade multiplies strength by 0.6;
- each wall multiplies it by 0.4;
- more than 2 walls and it is not heard.

The multipliers are in `resources/core/stimulus_muffling.tres`. The Specimen and the Lunger apply the rule before their own hearing checks.

The Lunger's re-aim pause is back to 0.45 s, the spec minimum. It replaces the earlier no-pause trial; 2 dashes per combo are kept.

`tests/test_lunger.gd` now reads counts from the stats and checks more of the spec:
- every re-aim tell lasts at least 0.45 s;
- a hit ends the combo with no further dash;
- recovery lasts 3 s;
- the Lunger is drawn whenever it is in line of sight, and hidden behind a pillar.

The new `tests/test_stimulus_muffling.gd` checks:
- the clear-line, door, barricade, one-wall, two-wall, three-or-more-wall and open-door cases;
- a sprint step behind a wall is not heard by the Specimen, and a loud sound is.

In `tests/test_objectives.gd`, the breaker-noise check now places the Specimen outside the Generator door, not behind a solid wall, where muffling correctly stops the sound.

### Verification

- The full suite passed after the objectives test change, and so did the main scene check.

Not yet checked by hand: muffling in real play, and the corner double-count limit.

### Lunger double dash, Milestone 1 closed

By design decision, the Lunger charges with a double dash: `reaim_seconds` is 0, so the 2 dashes chain back to back after the 1.2 s windup, which is the only tell. This overrides the spec's 0.45 s re-aim tell. `reaim_seconds` now accepts 0, and the re-aim check in `tests/test_lunger.gd` runs only when the pause is above 0. With no pause, the dodge test checks that a sidestep after the windup clears the first dash and that a combo lands at most one hit; the chained dash re-aims at the player and may land.

By design decision, the rest after a double dash is shorter: recovery is 1.0 s (was 3 s, the spec value) and cooldown is 0.5 s (was 4 s), so the Lunger attacks again about 1.5 s after a combo. Recovery still takes 1.5x damage. The recovery check in `tests/test_lunger.gd` now reads the length from the stats.

## Find a pistol

The pulse attack is gone. The player starts unarmed and finds a silenced pistol in the Security Office: 8-round magazine, 1.8 s reload on R, 0.8 s between shots, 0.67x damage, and shots heard within 8 tiles. Two pickups hold 8 rounds each. In the Lunger test room the player starts armed, and restart moved from R to Backspace.

### Verification

- New `tests/test_pistol.gd` passed, as did the inventory, lock mode, region wheel, menus, Lunger and player health tests and the main scene check. The rest of the suite was not run.
- The balance report, now using the pistol, gives 0% kills against a Specimen charging in a straight line from 270 px or closer. It does not model doors, rolls or cover.

Not yet checked in a rendered window: the ammo readout, the pickups and the feel of the pistol.
