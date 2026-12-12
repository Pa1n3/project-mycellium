# Next — Playtest C0.02, then multiple predators

Playtest the C0.02 build in a rendered window: menus, pause, health bar and hit blink, inventory and journal layout, battery flicker, Lock mode camera, wheel regions, and roll cooldown. Fix what feels wrong.

Then generalize the encounter from one hardwired `Specimen01` to several predators, moving predator behavior onto the child-node `StateMachine` pattern and `.tres` stat resources described in `CLAUDE.md`. Re-run the balance report against groups rather than single specimens.
