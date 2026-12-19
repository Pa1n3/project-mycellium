# Alpha Roadmap

## Alpha goal

One complete, winnable run through the bunker. The player starts in the Security Shelter, explores gated zones, evades a group of predators with light, sound, doors, and hiding, manages health, fatigue, battery, and infection, and reaches an ending. Every pillar in `GAME_CONTEXT.md` appears in a basic form except autonomous survivors and biological evolution, which stay post-alpha.

### Alpha is done when

- A run can be won and lost, and the ending screen states which and why.
- At least three predators share the map, with at least two behavior profiles.
- Hiding, distraction, doors, glass, and darkness each offer a real escape option.
- Fatigue, battery, health, and infection each change what the player can do, not just a number on the HUD.
- The player can save at the cot and resume after quitting or dying.
- Core actions and threats have audible feedback.
- `tests/run_all.ps1` covers each milestone, and a full run has been played in a rendered window.

## Baseline (end of C0.02)

| Area | State |
| --- | --- |
| Map | `bunker_test.tscn`: an outside yard (spawn) and nine rooms (six upper, plus a service corridor, the entrance, and quarantine below Maintenance), four bulkheads, two glass panes, five fixed lights |
| Predators | `Specimen01` upstairs and `Specimen02` (same scene) patrolling the lower level; only Specimen 01 has the abstract sleep simulation, the others hold still during rest. Five states in one script (`specimen_01.gd`), shared by awake physics and abstract sleep. Decaying memory of sightings, sounds, doors, and routes |
| Encounter | `encounter.gd` drives a predator list (noise relay, strikes, catches, fear, end-of-run freeze); `survival.gd` sleep simulation and the debug panel still use Specimen 01 only |
| Player | Health (two hits), fatigue (no effect yet), fear, flashlight battery, roll with cooldown, slow walk, sprint |
| Combat | Pulse attack with four regions, Default and Lock aim modes, session bestiary and journal. The forelimb impairment is stored but unused |
| Items | Six-slot bag, batteries and medkits as `.tres` resources, four pickups |
| Meta | Main menu, pause, settings autoload. No saving. No audio |
| Tests | Eight headless tests plus main-scene run via `tests/run_all.ps1`, plus `combat_balance_report.gd` |

## Milestones

Sizes are relative: **S** fits one working session, **M** two or three, **L** four or more.

| ID | Milestone | Size | Depends on |
| --- | --- | --- | --- |
| A0 | C0.02 playtest pass | S | — |
| A1 | Objective and ending | M | — |
| A2 | State machine and multiple predators | L | — |
| A3 | Hiding and distraction | M | A2 |
| A4 | Fatigue consequences | S | — |
| A5 | Map expansion and gating | L | A1, A2, A3 |
| A6 | Infection | M | A1 |
| A7 | Save and checkpoints | M | A2, A5 |
| A8 | Audio feedback | M | — (runs alongside the others) |

Recommended order: A0, A1, A2, A3, A4, then A5, A6, A7. A8 starts any time and grows with each milestone. A1 through A4 already give a playable, winnable loop on the current map.

---

### A0 — C0.02 playtest pass (S)

**Why.** Every C0.02 feature was verified headlessly only. Feel and layout problems are cheapest to fix now.

**Scope.** Play in a rendered window: main menu and pause, health bar and hit blink, inventory and journal layout, battery flicker, Lock mode camera behavior, wheel regions, roll cooldown, pickup prompts. Record issues and fix the ones that block play.

**Done when.** A short list of findings is resolved or filed, and the main-menu-to-death-to-restart flow works in a window.

---

### A1 — Objective and ending (M) — done

Implemented as power (Storage breaker), timed cure download that also issues the keycard (Laboratory terminal), and a called exit lift (Maintenance). Win condition: recover the cure and escape. See `ARCHITECTURE.md`, "Objective and ending".

**Why.** Without a goal, survival has no purpose and no other system can be balanced against it.

**Scope.**
- An objective chain on the current map, for example: restore power at a breaker, take a keycard from the research lab, open the exit lift.
- An `ObjectiveTracker` node that owns step state and emits `step_completed` and `run_won`. Interactables report up through signals; the tracker never reaches into them.
- An objective line on the HUD and in the pause menu.
- A win screen and a loss screen with the cause (caught, infection later), run time, and in-game time.

**Touch points.** New `scripts/main/objective_tracker.gd`; new interactables following the `get_interaction_prompt()` and `interact()` protocol; `encounter.gd` routes win and loss.

**Tests.** Completing steps out of order is rejected; the final step triggers the win screen; dying still shows the loss screen.

---

### A2 — State machine and multiple predators (L)

**Why.** Predators are meant to appear in groups, and `CLAUDE.md` requires the child-node `StateMachine` pattern with stats in `.tres` files. Doing both together avoids writing predator logic twice.

**Scope.**
- `StateMachine` and `State` base scripts with `enter(msg)`, `exit()`, `update(delta)`, `physics_update(delta)`, `handle_input(event)`, and `transition_requested(next_state, msg)`.
- Split Specimen 01 into Patrol, Investigate, Chase, Search, ReturnToPatrol, and a new StrikeRecovery state. Shared smell, hearing, memory, and navigation become child component nodes.
- A `PredatorStats` resource (speeds, smell, hearing, durations, strike recovery) and a `.tres` per species.
- Abstract sleep simulation driven by the same states, so awake and sleep behavior stay identical.
- `encounter.gd` and `survival.gd` iterate a `predators` group instead of `$Specimen01`: caught and strike signals, the noise relay, sleep simulation, and the F3 debug panel per predator.
- Three predators on the current map, with patrol routes as exported marker paths.
- A second behavior profile, for example a slower creature with very wide hearing and a weak sense of smell.

**Risks.** This is the largest refactor. The existing awake and sleep checks in the development log need to be rebuilt as headless tests before splitting the script, so regressions show up immediately.

**Tests.** Every existing predator behavior test passes per predator; three predators sleep-simulate without overlap errors; two predators chasing at once both respect doors and glass; the balance report gains a group scenario.

**Open questions.** What is the second species: its senses, speed, and what makes it play differently?

---

### A3 — Hiding and distraction (M)

**Why.** Survival takes priority over combat, but today the only escape tools are bulkheads, silence, and distance.

**Scope.**
- Hiding spots (lockers, vents, under desks). Entering one takes time and makes noise, masks the player's scent, and narrows the view. A predator that heard the player enter checks that spot. Memory makes predators check spots they have found used before.
- Throwable noisemakers (an empty can, a bottle): aimed with the mouse, they land, emit a noise event at the impact point, and are consumed. They plug into the existing noise relay and predator investigation.
- A `Hide` state on the player side and a `CheckHidingSpot` predator state (requires A2).

**Tests.** A predator that did not hear the entry walks past the spot; a predator that heard it checks it; a thrown item draws an investigating predator to the impact point; memory raises the check rate for a reused spot.

---

### A4 — Fatigue consequences (S)

**Why.** Fatigue is informational only, so resting has no reason to compete with exploring.

**Scope.** Above 40, sprint speed and roll distance drop. Above 70, accuracy suffers more and footsteps grow louder. Above 90, sprint is disabled and the screen edges dim. Thresholds live in a `FatigueEffects` resource.

**Tests.** Movement speed, noise radius, and accuracy factor change at each threshold and recover after rest.

---

### A5 — Map expansion and gating (L)

**Why.** Six rooms cannot carry a run, and pickups and objectives need space to matter.

**Scope.**
- Three or four zones beyond the current bunker (for example: maintenance, containment, lift lobby), using `TileMapLayer` rather than hand-authored polygons.
- Gates: keycard doors, a powered door, a collapsed route that needs a tool.
- Hiding spots, pickups, lights, and dark stretches placed per zone, with item scarcity tuned for one run.
- Navigation grid and wall occlusion generated for the new layout.

**Tests.** Every gate is reachable in its intended order; every pickup and hiding spot is on open floor; navigation reaches every patrol point; the objective chain completes on the full map.

**Open questions.** What is the target run length (for example 30 to 45 minutes)?

---

### A6 — Infection (M)

**Why.** The fungus is the premise of the game, and the cure needs something to cure.

**Scope.**
- An infection meter (0 to 100) that rises from predator hits and from spore areas, and slows only while the player is treated.
- Effects at thresholds: slower healing, a stronger fear rise, occasional vision distortion, and death at 100.
- A suppressant item that slows infection for a while, and the cure objective step from A1 that clears it.

**Tests.** Hits and spore areas raise infection by the configured amounts; suppressant slows the rate; reaching 100 ends the run with the infection cause.

**Open questions.** Should infection be the main pressure on the clock (forcing progress), or a slow secondary threat?

---

### A7 — Save and checkpoints (M)

**Why.** One death currently restarts the whole session, which will be punishing on a larger map.

**Scope.** Save at the cot: player stats, inventory, objective step, opened doors, collected pickups, predator positions, states, and memory, clock, and bestiary. Load from the main menu ("Continue"). One save slot to start.

**Tests.** Save, quit, and load restores every listed field; a dead run reloads the last cot save.

**Open questions.** Cot-only saving, or also autosave at zone transitions?

---

### A8 — Audio feedback (M, runs alongside the others)

**Why.** In a stealth game built on hearing, audio is how the player knows what is happening.

**Scope.** Footsteps per movement mode, door and bulkhead sounds, predator footsteps and vocal cues by state, strike and hurt sounds, flashlight click and low-battery buzz, a heartbeat tied to fear, and ambience per zone. Uses the `GameSettings` master volume, plus music and effects buses.

**Tests.** Each event plays on the expected bus; volume settings apply to each bus.

---

## Should-have after the core loop

| ID | Item | Notes |
| --- | --- | --- |
| B1 | Knowledge documents | Notes and terminal logs that unlock cure steps and add bestiary entries. Extends the journal (B) |
| B2 | Item scarcity and new items | Flares, bandages for a bleed effect, simple two-item crafting |
| B3 | Weapon economy | Ammo is done (the pistol replaced the pulse). Open: a use for the stored forelimb impairment (for example a weaker strike) |
| B4 | Persistent predator learning | Predator memory carries across saves so predators adapt to repeated tactics |

## Out of scope for alpha

- Four autonomous survivors, alliances, and cooperation.
- Biological adaptation and evolution of predators.
- Dialogue.
- Isometric projection (requires explicit approval, per `ARCHITECTURE.md`).

## Decisions needed

1. ~~Alpha win condition (A1).~~ Decided: recovering the cure and escaping is the single main objective.
2. Second predator species concept (A2).
3. Target run length (A5).
4. Role of infection: main time pressure or a slow secondary threat (A6).
5. Save model: cot only, or also zone autosaves (A7).
