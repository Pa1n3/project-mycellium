# Next — A0 playtest, then A2 state machine and multiple predators

Follow `docs/ALPHA_ROADMAP.md`. A1 (objective and ending) is done. A0 is still open: play a full run in a rendered window, from main menu through power, download, lift, and the end screen, plus a death and Retry, and check the C0.02 UI (pause, health bar and hit blink, inventory and journal layout, battery flicker, Lock mode camera, wheel regions, roll cooldown). Fix what blocks play.

Then A2: rebuild the existing predator behavior checks as headless tests, then move Specimen 01 onto the child-node `StateMachine` pattern with `.tres` stats and let the encounter drive several predators. Decide the second species concept first.
