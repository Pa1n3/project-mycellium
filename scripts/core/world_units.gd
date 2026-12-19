extends RefCounted
## World unit conventions. Enemy tuning is written in tiles; code converts with `tiles()`. The bunker has no
## TileMap: 1 tile is a design unit of 32 px (the player body is about 22 px across).

const TILE := 32.0


static func tiles(count: float) -> float:
	return count * TILE
