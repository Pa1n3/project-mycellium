extends Resource
## How walls and doors weaken stimuli between a source and a listener. A single rule applies to every stimulus
## type: the perceived strength (radius in px) is the emitted strength times one factor per obstacle on the
## straight line between them. Quiet sounds stop at a wall in practice; loud ones carry into nearby rooms, weakened.
## No sound pathfinding: a straight-line count of obstacles (StimulusBus.perceived_strength).

## Closed bulkhead, welded door or standing barricade between source and listener.
@export_range(0.0, 1.0, 0.05) var closed_door_multiplier: float = 0.6
## Each wall (or glass pane) between source and listener.
@export_range(0.0, 1.0, 0.05) var wall_multiplier: float = 0.4
## More walls than this on the line and the stimulus is not perceived at all.
@export_range(0, 10, 1) var max_walls: int = 2
