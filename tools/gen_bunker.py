"""Generates scenes/world/bunker_test.tscn from the layout tables below.

Layout follows the "Project Mycelium bunker level design concept" image. The Ground Floor and Level -1 are separate,
unconnected areas of the same scene (Level -1 sits LOWER_Y px further down). The player moves between them through
FloorTransfer landings: an elevator room and a stair landing on each floor (fade out, teleport, fade in). The yard
(spawn and escape tunnel) lies north of the Ground Floor and enters through Decontamination. Level -2 is not built yet.

Run from the project root:  python tools/gen_bunker.py
Rooms are axis-aligned rectangles (the minimap and room_at() rely on that); each carries a `floor` meta (0 = Ground,
-1 = Level -1). Walls are 14 px thick, centred on room boundaries; outer walls sit inside the boundary. Doors (84 px)
only go in horizontal walls. Every room gets wall-mounted lamps on its north wall.
"""

from pathlib import Path

WALL = 14
HALF = WALL // 2
SEAM = 60
LOWER_Y = 700  # Level -1 is drawn this far below its "stacked" position; keeps floors out of earshot of each other.

WALL_COLOR = "0.42, 0.49, 0.51, 1"
FENCE_COLOR = "0.30, 0.27, 0.22, 1"
GLASS_COLOR = "0.43, 0.71, 0.79, 0.38"
FRAME_COLOR = "0.48, 0.59, 0.61, 1"
GROWTH_COLOR = "0.39, 0.49, 0.31, 0.61"

L = LOWER_Y
# name: (x0, y0, x1, y1, floor, floor color, sign text)
ROOMS = {
    "Outside": (420, 0, 900, 220, 0, "0.17, 0.18, 0.15, 1", "YARD"),
    "Decontamination": (600, 220, 720, 420, 0, "0.27, 0.33, 0.31, 1", "DECON"),
    "SecurityOffice": (120, 220, 360, 420, 0, "0.23, 0.33, 0.34, 1", "SECURITY OFFICE"),
    "SupplyStorage": (360, 220, 600, 420, 0, "0.34, 0.31, 0.25, 1", "SUPPLY STORAGE"),
    "Laboratory": (720, 220, 1200, 420, 0, "0.26, 0.36, 0.39, 1", "LABORATORY"),
    "UpperHall": (120, 420, 1200, 500, 0, "0.29, 0.30, 0.30, 1", ""),
    "Reception": (120, 500, 360, 700, 0, "0.30, 0.29, 0.26, 1", "RECEPTION"),
    "HiddenRecords": (360, 500, 600, 700, 0, "0.27, 0.25, 0.22, 1", "HIDDEN RECORDS"),
    "Elevator": (600, 500, 720, 700, 0, "0.24, 0.25, 0.27, 1", "ELEVATOR"),
    "Observation": (720, 500, 1200, 700, 0, "0.25, 0.32, 0.36, 1", "OBSERVATION ROOM"),
    "Stairwell": (0, 220, 120, 700, 0, "0.22, 0.23, 0.24, 1", "STAIRS"),
    "Generator": (120, 700 + L, 360, 900 + L, -1, "0.30, 0.30, 0.24, 1", "GENERATOR ROOM"),
    "Workshop": (360, 700 + L, 600, 900 + L, -1, "0.31, 0.28, 0.24, 1", "MAINTENANCE WORKSHOP"),
    "LowerElevator": (600, 700 + L, 720, 900 + L, -1, "0.24, 0.25, 0.27, 1", "ELEVATOR"),
    "Medical": (720, 700 + L, 960, 900 + L, -1, "0.30, 0.35, 0.35, 1", "MEDICAL ROOM"),
    "StaffChanging": (960, 700 + L, 1200, 1180 + L, -1, "0.27, 0.31, 0.32, 1", "STAFF CHANGING"),
    "LowerHall": (120, 900 + L, 960, 980 + L, -1, "0.26, 0.28, 0.28, 1", ""),
    "WaterUtility": (120, 980 + L, 360, 1180 + L, -1, "0.24, 0.31, 0.34, 1", "WATER UTILITY"),
    "Storage": (360, 980 + L, 720, 1180 + L, -1, "0.32, 0.28, 0.23, 1", "STORAGE"),
    "RestrictedRecords": (720, 980 + L, 960, 1180 + L, -1, "0.27, 0.25, 0.22, 1", "RESTRICTED RECORDS"),
    "LowerStairwell": (0, 700 + L, 120, 1180 + L, -1, "0.22, 0.23, 0.24, 1", "STAIRS"),
}

FLOOR_LABELS = {"Stairwell": "GROUND", "LowerStairwell": "LEVEL -1"}

# Horizontal walls: (y, x0, x1, gaps, style). Styles keep outer walls inside the boundary.
H_WALLS = [
    (0, 420, 900, [], "fence_top"),
    (220, 0, 1200, [(618, 702)], "center"),            # EntranceDoor
    (420, 113, 1207, [(198, 282), (296, 344), (438, 522), (607, 713), (918, 1002)], "center"),
    (500, 113, 1207, [(198, 282), (438, 522), (607, 713), (918, 1002), (1080, 1140)], "center"),
    (700, 0, 1200, [], "outer_bottom"),
    (700 + L, 0, 1200, [], "outer_top"),
    (900 + L, 113, 967, [(198, 282), (438, 522), (607, 713), (798, 882)], "center"),
    (980 + L, 113, 967, [(198, 282), (498, 582), (798, 882)], "center"),
    (1180 + L, 0, 1200, [], "outer_bottom"),
]

# Vertical walls: (x, y0, y1, gaps, style)
V_WALLS = [
    (420, 0, 220, [], "fence_left"),
    (900, 0, 220, [], "fence_right"),
    (0, 220, 700, [], "outer_left"),
    (1200, 220, 700, [], "outer_right"),
    (0, 700 + L, 1180 + L, [], "outer_left"),
    (1200, 700 + L, 1180 + L, [], "outer_right"),
    (120, 220, 700, [(427, 493)], "center"),
    (360, 220, 420, [], "center"),
    (360, 500, 700, [], "center"),
    (600, 220, 420, [], "center"),
    (600, 500, 700, [], "center"),
    (720, 220, 420, [], "center"),
    (720, 500, 700, [], "center"),
    (120, 700 + L, 1180 + L, [(907 + L, 973 + L)], "center"),
    (360, 700 + L, 900 + L, [], "center"),
    (360, 980 + L, 1180 + L, [], "center"),
    (600, 700 + L, 900 + L, [], "center"),
    (720, 700 + L, 900 + L, [], "center"),
    (720, 980 + L, 1180 + L, [], "center"),
    (960, 700 + L, 1180 + L, [(907 + L, 973 + L)], "center"),
]

# Glass panes in horizontal walls: (name, y, x0, x1). They must sit inside a gap of their wall.
WINDOWS = [
    ("ShelterWindow", 420, 296, 344),
    ("ObservationWindow", 500, 1080, 1140),
]

# Doors: (node name, x, y, door_name)
DOORS = [
    ("EntranceDoor", 660, 220, "Bunker entrance"),
    ("SecurityDoor", 240, 420, "Security bulkhead"),
    ("SupplyDoor", 480, 420, "Supply bulkhead"),
    ("RecordsDoor", 480, 500, "Records bulkhead"),
    ("ObservationDoor", 960, 500, "Observation bulkhead"),
    ("GeneratorDoor", 240, 900 + L, "Generator bulkhead"),
    ("MedicalDoor", 840, 900 + L, "Medical bulkhead"),
    ("RestrictedDoor", 840, 980 + L, "Restricted bulkhead"),
]

# Floor transfers: (node name, x, y, destination node, prompt, arrival offset, kind)
TRANSFERS = [
    ("ElevatorDown", 660, 676, "ElevatorUp", "Take the elevator down to Level -1", (0, -100), "elevator_south"),
    ("ElevatorUp", 660, 724 + L, "ElevatorDown", "Take the elevator up to the Ground Floor", (0, 100), "elevator_north"),
    ("StairsDown", 60, 672, "StairsUp", "Go down the stairs to Level -1", (0, -100), "stairs"),
    ("StairsUp", 60, 728 + L, "StairsDown", "Go up the stairs to the Ground Floor", (0, 100), "stairs"),
]

# Wall lamp palette: kind -> (light color, fixture color, energy)
LAMP = {
    "white": ("0.86, 0.92, 1, 1", "0.62, 0.74, 0.86, 1", 0.95),
    "cyan": ("0.62, 0.92, 0.86, 1", "0.36, 0.72, 0.62, 1", 0.9),
    "warm": ("1, 0.84, 0.58, 1", "0.82, 0.64, 0.30, 1", 0.9),
    "emergency": ("1, 0.55, 0.30, 1", "0.82, 0.38, 0.16, 1", 0.85),
    "yard": ("0.66, 0.76, 0.98, 1", "0.46, 0.56, 0.78, 1", 0.95),
}
ROOM_LAMP = {
    "Outside": "yard", "Laboratory": "cyan", "Observation": "cyan", "Medical": "white", "SecurityOffice": "white",
    "Generator": "warm", "Workshop": "warm", "Storage": "warm", "SupplyStorage": "warm", "Reception": "warm",
    "UpperHall": "emergency", "LowerHall": "emergency", "Stairwell": "emergency", "LowerStairwell": "emergency",
}

GROWTHS = [
    (1000, 380, 34, 16), (1030, 392, 19, 10), (870, 640, 26, 13), (520, 1140 + L, 30, 14),
    (548, 1150 + L, 16, 10), (1080, 1100 + L, 28, 15), (60, 1120 + L, 22, 12),
]


def pts(*coords: float) -> str:
    return "PackedVector2Array(%s)" % ", ".join(_num(c) for c in coords)


def _num(value: float) -> str:
    return str(int(value)) if float(value).is_integer() else ("%.1f" % value)


def rect(x0: float, y0: float, x1: float, y1: float) -> str:
    return pts(x0, y0, x1, y0, x1, y1, x0, y1)


def split(a: int, b: int, gaps: list) -> list:
    segments, cursor = [], a
    for g0, g1 in sorted(gaps):
        if g0 > cursor:
            segments.append((cursor, g0))
        cursor = max(cursor, g1)
    if cursor < b:
        segments.append((cursor, b))
    return segments


def h_band(y: int, style: str) -> tuple:
    return {"center": (y - HALF, y + HALF), "fence_top": (y, y + WALL), "outer_top": (y, y + WALL),
            "outer_bottom": (y - WALL, y)}[style]


def v_band(x: int, style: str) -> tuple:
    return {"center": (x - HALF, x + HALF), "outer_left": (x, x + WALL), "outer_right": (x - WALL, x),
            "fence_left": (x, x + WALL), "fence_right": (x - WALL, x)}[style]


def h_wall_style(y: int, x: float) -> str | None:
    """Style of the horizontal wall on boundary y at x, or None where there is no solid wall (gap, door, glass)."""
    for wy, x0, x1, gaps, style in H_WALLS:
        if wy == y and x0 + 12 <= x <= x1 - 12 and not any(g0 - 14 <= x <= g1 + 14 for g0, g1 in gaps):
            return style
    return None


def lamps_for(x0: int, y0: int, x1: int, y1: int) -> list:
    """Wall lamps: one per ~240 px of width on the north wall, falling back to the south wall where the north one
    is open, and lamps on both walls for rooms deeper than 300 px. Returns [(x, y, texture_scale, wall side)]."""
    width, depth = x1 - x0, y1 - y0
    count = max(1, round(width / 240))
    both = depth > 300
    reach = min(max((depth / (2 if both else 1)) * 1.3, width / count * 0.9), 330) / 128.0
    lamps = []
    for i in range(count):
        want = x0 + width * (i + 0.5) / count
        placed_north = placed_south = False
        for shift in (0, 30, -30, 60, -60, 90, -90):
            x = want + shift
            if not x0 + 16 <= x <= x1 - 16:
                continue
            north, south = h_wall_style(y0, x), h_wall_style(y1, x)
            if not placed_north and north and (both or not placed_south):
                face = y0 + (WALL if north in ("outer_top", "fence_top") else HALF)
                lamps.append((x, face + 9, round(reach, 2), "north"))
                placed_north = True
            if not placed_south and south and (both or not placed_north):
                face = y1 - (WALL if south == "outer_bottom" else HALF)
                lamps.append((x, face - 9, round(reach, 2), "south"))
                placed_south = True
            if placed_north and (placed_south or not both) or placed_south and not both:
                break
    if not lamps:
        # North and south both open (a pass-through room): mount one lamp on the west wall instead.
        lamps.append((x0 + HALF + 9, (y0 + y1) / 2, round(reach, 2), "west"))
    return lamps


def main() -> None:
    out = ['[gd_scene load_steps=7 format=3]', '',
           '[ext_resource type="PackedScene" path="res://scenes/interactables/door.tscn" id="1"]', '',
           '[ext_resource type="Script" path="res://scripts/world/wall_occlusion.gd" id="2"]', '',
           '[ext_resource type="PackedScene" path="res://scenes/interactables/floor_transfer.tscn" id="3"]', '',
           '[sub_resource type="Gradient" id="fixture_falloff"]',
           'offsets = PackedFloat32Array(0, 0.23, 0.61, 0.85, 1)',
           'colors = PackedColorArray(1, 1, 1, 0.94, 1, 1, 1, 0.85, 1, 1, 1, 0.52, 1, 1, 1, 0.17, 1, 1, 1, 0)', '',
           '[sub_resource type="GradientTexture2D" id="fixture_glow"]',
           'gradient = SubResource("fixture_falloff")', 'width = 256', 'height = 256', 'fill = 1',
           'fill_from = Vector2(0.5, 0.5)', 'fill_to = Vector2(1, 0.5)', '',
           '[sub_resource type="CanvasItemMaterial" id="fixture_emitter"]', 'light_mode = 1', '',
           '[node name="Bunker" type="Node2D"]', '']

    def node(name: str, kind: str, parent: str, *props: str) -> None:
        out.append('[node name="%s" type="%s" parent="%s"]' % (name, kind, parent))
        out.extend(props)
        out.append('')

    def label(name: str, parent: str, text: str, cx: float, cy: float, width: float, size: int, modulate: str) -> None:
        node(name, "Label", parent, "offset_left = %.1f" % (cx - width / 2), "offset_top = %.1f" % (cy - 12),
             "offset_right = %.1f" % (cx + width / 2), "offset_bottom = %.1f" % (cy + 12),
             "horizontal_alignment = 1", "vertical_alignment = 1", "mouse_filter = 2",
             "modulate = Color(%s)" % modulate, "theme_override_font_sizes/font_size = %d" % size, 'text = "%s"' % text)

    for name, (x0, y0, x1, y1, floor, color, sign) in ROOMS.items():
        node(name, "Polygon2D", ".", "color = Color(%s)" % color, "polygon = " + rect(x0, y0, x1, y1),
             "metadata/floor = %d" % floor)
        if name == "Outside":
            node("Path", "Polygon2D", name, "color = Color(0.24, 0.24, 0.21, 1)", "polygon = " + rect(622, 14, 698, 220))
            label("TunnelSign", name, "ESCAPE TUNNEL", 800, 84, 140, 12, "0.95, 0.78, 0.42, 0.9")
        elif name in FLOOR_LABELS:
            down = name == "Stairwell"
            # Steps fill the half of the landing that leads to the other floor.
            s0, s1 = (y0 + 240, y1 - 8) if down else (y0 + 8, y0 + 240)
            for y in range(s0, s1, 14):
                node("Step%d" % y, "Polygon2D", name, "color = Color(0.12, 0.13, 0.14, 0.6)",
                     "polygon = " + rect(x0 + 16, y, x1 - 16, y + 4))
            label("FloorName", name, FLOOR_LABELS[name], 60, (y0 + 120) if down else (y1 - 120), 112, 14,
                  "0.95, 0.78, 0.42, 0.9")
        else:
            for x in range((x0 // SEAM + 1) * SEAM, x1, SEAM):
                node("SeamX%d" % x, "Polygon2D", name, "color = Color(0.12, 0.15, 0.17, 0.35)",
                     "polygon = " + rect(x, y0, x + 1.4, y1))
            for y in range((y0 // SEAM + 1) * SEAM, y1, SEAM):
                node("SeamY%d" % y, "Polygon2D", name, "color = Color(0.12, 0.15, 0.17, 0.35)",
                     "polygon = " + rect(x0, y, x1, y + 1.4))
        if sign and name not in FLOOR_LABELS:
            width = max(100, len(sign) * 11)
            label("Sign", name, sign, (x0 + x1) / 2, (y0 + y1) / 2, width, 12 if width < 140 else 16,
                  "0.73, 0.82, 0.82, 0.85")

    for index, (x, y, w, h) in enumerate(GROWTHS):
        node("Growth%d" % index, "Polygon2D", ".", "color = Color(%s)" % GROWTH_COLOR, "polygon = " + rect(x, y, x + w, y + h))

    node("Walls", "StaticBody2D", ".", 'script = ExtResource("2")')
    count = 0

    def wall(poly: str, color: str) -> None:
        nonlocal count
        node("Collision%d" % count, "CollisionPolygon2D", "Walls", "polygon = " + poly)
        node("Foot%d" % count, "Polygon2D", "Walls", "color = Color(%s)" % color, "polygon = " + poly)
        count += 1

    for y, x0, x1, gaps, style in H_WALLS:
        a, b = h_band(y, style)
        color = FENCE_COLOR if style.startswith("fence") else WALL_COLOR
        for s0, s1 in split(x0, x1, gaps):
            wall(rect(s0, a, s1, b), color)
    for x, y0, y1, gaps, style in V_WALLS:
        a, b = v_band(x, style)
        color = FENCE_COLOR if style.startswith("fence") else WALL_COLOR
        for s0, s1 in split(y0, y1, gaps):
            wall(rect(a, s0, b, s1), color)
    for name, y, x0, x1 in WINDOWS:
        node(name + "Glass", "Polygon2D", "Walls", "color = Color(%s)" % GLASS_COLOR, "polygon = " + rect(x0, y - 3, x1, y + 3))
        node(name + "LeftFrame", "Polygon2D", "Walls", "color = Color(%s)" % FRAME_COLOR, "polygon = " + rect(x0 - 3, y - HALF, x0 + 3, y + HALF))
        node(name + "RightFrame", "Polygon2D", "Walls", "color = Color(%s)" % FRAME_COLOR, "polygon = " + rect(x1 - 3, y - HALF, x1 + 3, y + HALF))
    node("WindowPanes", "StaticBody2D", "Walls", "collision_layer = 16", "collision_mask = 0")
    for name, y, x0, x1 in WINDOWS:
        node(name + "Collider", "CollisionPolygon2D", "Walls/WindowPanes", "polygon = " + rect(x0, y - HALF, x1, y + HALF))

    for name, x, y, label_text in DOORS:
        out.append('[node name="%s" parent="." instance=ExtResource("1")]' % name)
        out.extend(["position = Vector2(%d, %d)" % (x, y), 'door_name = "%s"' % label_text, ''])

    for name, x, y, target, prompt, (ax, ay), kind in TRANSFERS:
        out.append('[node name="%s" parent="." instance=ExtResource("3")]' % name)
        out.extend(["position = Vector2(%d, %d)" % (x, y), 'destination = NodePath("../%s")' % target,
                    'prompt = "%s"' % prompt, "arrival_offset = Vector2(%d, %d)" % (ax, ay), ''])
        if kind.startswith("elevator"):
            # Closed car doors on the shaft wall behind the landing.
            face = 1 if kind == "elevator_south" else -1
            wy = y + face * 17
            node("CarDoors", "Polygon2D", name, "color = Color(0.40, 0.42, 0.41, 1)", 'material = SubResource("fixture_emitter")',
                 "polygon = " + rect(-40, wy - y - 5, 40, wy - y + 5))
            node("DoorSeam", "Polygon2D", name, "color = Color(0.10, 0.11, 0.11, 1)", 'material = SubResource("fixture_emitter")',
                 "polygon = " + rect(-1, wy - y - 5, 1, wy - y + 5))
            node("CallLight", "Polygon2D", name, "color = Color(0.45, 0.95, 0.55, 1)",
                 'material = SubResource("fixture_emitter")', "polygon = " + rect(46, wy - y - 3, 52, wy - y + 3))

    node("FixedLights", "Node2D", ".")
    for name, (x0, y0, x1, y1, _floor, _color, _sign) in ROOMS.items():
        kind = ROOM_LAMP.get(name, "white")
        light_color, fixture_color, energy = LAMP[kind]
        for index, (lx, ly, scale, side) in enumerate(lamps_for(x0, y0, x1, y1)):
            lamp = "%sLamp%d" % (name, index)
            node(lamp, "PointLight2D", "FixedLights", "position = Vector2(%s, %s)" % (_num(lx), _num(ly)),
                 "color = Color(%s)" % light_color, "energy = %s" % energy, "shadow_enabled = true",
                 "shadow_filter = 1", "shadow_filter_smooth = 0.6", 'texture = SubResource("fixture_glow")',
                 "texture_scale = %s" % scale)
            # Fixture bracket sits on the wall face behind the light.
            bracket = {"north": rect(-9, -9, 9, -3), "south": rect(-9, 3, 9, 9), "west": rect(-9, -9, -3, 9)}[side]
            node("Fixture", "Polygon2D", "FixedLights/" + lamp, 'material = SubResource("fixture_emitter")',
                 "color = Color(%s)" % fixture_color, "polygon = " + bracket)

    target = Path(__file__).resolve().parent.parent / "scenes" / "world" / "bunker_test.tscn"
    target.write_text("\n".join(out).rstrip() + "\n", encoding="utf-8", newline="\n")
    print("wrote %s: %d rooms, %d wall segments, %d doors, %d transfers" % (target, len(ROOMS), count, len(DOORS), len(TRANSFERS)))


if __name__ == "__main__":
    main()
