extends Resource
## Tuning for the Lunger. Speeds are multiples of the player's walk speed; distances are tiles
## (see WorldUnits.TILE). Starting values from the design brief; tune in resources/predators/lunger_stats.tres.

@export_group("Movement")
@export_range(0.05, 3.0, 0.05) var walk_speed_ratio: float = 0.4
## Leaves the fight and walks home when farther than this from its home point.
@export_range(1.0, 60.0, 0.5) var leash_tiles: float = 12.0
## Gives up on a lost target after this long without sight once it reaches the last known position.
@export_range(0.5, 30.0, 0.5) var give_up_seconds: float = 4.0

@export_group("Senses")
## Sight needs a clear line (walls and closed doors block it, glass does not).
@export_range(1.0, 30.0, 0.5) var sight_tiles: float = 7.0
@export_range(1.0, 30.0, 0.5) var hearing_tiles: float = 8.0
## Only sounds at least this loud (radius in tiles) draw it: sprinting (6.6 tiles) yes, walking (2.4) no.
@export_range(0.5, 30.0, 0.1) var loud_sound_min_tiles: float = 5.0

@export_group("Combo")
## Starts the windup when it sees the player within this range.
@export_range(1.0, 20.0, 0.5) var engage_tiles: float = 5.0
@export_range(0.45, 5.0, 0.05) var first_windup_seconds: float = 1.2
@export_range(0.5, 20.0, 0.5) var dash_tiles: float = 4.0
@export_range(0.05, 2.0, 0.01) var dash_seconds: float = 0.25
@export_range(1, 6, 1) var dashes_per_combo: int = 3
## Pause between dashes, with a visible twitch toward the next direction. 0 chains the dashes back to back: the
## first windup is then the only tell, and each dash aims at the player's position when it starts.
@export_range(0.0, 3.0, 0.05) var reaim_seconds: float = 0.0
## The aim locks this long before a windup or re-aim pause ends: the twitch then shows the final direction, and a
## player stepping sideways at walk speed is always clear of the line, even at point-blank range.
@export_range(0.0, 0.4, 0.01) var aim_lock_lead_seconds: float = 0.15
@export_range(0.0, 100.0, 1.0) var dash_damage: float = 25.0
## Knockback given to the player on a dash hit, px/s.
@export_range(0.0, 1200.0, 10.0) var dash_knockback: float = 520.0
@export_range(0.0, 10.0, 0.1) var stun_seconds: float = 1.5
@export_range(0.0, 10.0, 0.1) var recovery_seconds: float = 3.0
@export_range(1.0, 4.0, 0.05) var recovery_damage_multiplier: float = 1.5
@export_range(0.0, 20.0, 0.5) var cooldown_seconds: float = 4.0

@export_group("Noise")
## Every dash and every impact is this loud (radius in tiles) on the stimulus bus.
@export_range(1.0, 40.0, 0.5) var dash_noise_tiles: float = 12.0

@export_group("Crippled legs")
## Dash length while a leg hit is active (the `legs` impairment, 10 s).
@export_range(0.5, 20.0, 0.5) var crippled_dash_tiles: float = 2.0
