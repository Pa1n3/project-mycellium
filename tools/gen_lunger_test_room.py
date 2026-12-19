"""Generates scenes/test_rooms/lunger_test_room.tscn.

Room: 24 x 16 tiles (768 x 512 px) with two pillars, a barricaded closet in the north wall, a welded bulkhead in the
south wall leading to a corridor where a Specimen patrols, and wall lamps. Run from the project root:
    python tools/gen_lunger_test_room.py
"""

from pathlib import Path

W = 14  # wall thickness
WALL_COLOR = "0.42, 0.49, 0.51, 1"


def rect(x0: float, y0: float, x1: float, y1: float) -> str:
    def n(v: float) -> str:
        return str(int(v)) if float(v).is_integer() else "%.1f" % v
    return "PackedVector2Array(%s)" % ", ".join(n(c) for c in (x0, y0, x1, y0, x1, y1, x0, y1))


FLOORS = [
    ("Room", (0, 0, 768, 512), "0.27, 0.29, 0.28, 1"),
    ("Closet", (600, -160, 684, 0), "0.30, 0.27, 0.22, 1"),
    ("Corridor", (200, 526, 484, 700), "0.24, 0.26, 0.27, 1"),
]

WALLS = [
    (-W, -W, 600, 0), (684, -W, 768 + W, 0),            # north, gap for the closet (barricade)
    (-W, 512, 300, 512 + W), (384, 512, 768 + W, 512 + W),  # south, gap for the welded door
    (-W, 0, 0, 512), (768, 0, 768 + W, 512),             # west, east
    (600 - W, -160 - W, 684 + W, -160), (600 - W, -160, 600, -W), (684, -160, 684 + W, -W),  # closet
    (200 - W, 512 + W, 200, 700 + W), (484, 512 + W, 484 + W, 700 + W), (200 - W, 700, 484 + W, 700 + W),  # corridor
    (232, 168, 280, 216), (488, 296, 536, 344),          # pillars
]

LAMPS = [(192, 18), (576, 18), (192, 494), (576, 494), (642, -142), (342, 682)]


def main() -> None:
    out = ['[gd_scene load_steps=11 format=3]', '',
           '[ext_resource type="Script" path="res://scripts/test_rooms/lunger_test_room.gd" id="1"]',
           '[ext_resource type="Script" path="res://scripts/world/wall_occlusion.gd" id="2"]',
           '[ext_resource type="PackedScene" path="res://scenes/interactables/door.tscn" id="3"]',
           '[ext_resource type="PackedScene" path="res://scenes/interactables/barricade.tscn" id="4"]',
           '[ext_resource type="PackedScene" path="res://scenes/player/player.tscn" id="5"]',
           '[ext_resource type="PackedScene" path="res://scenes/predators/lunger.tscn" id="6"]',
           '[ext_resource type="PackedScene" path="res://scenes/predators/specimen_01.tscn" id="7"]', '',
           '[sub_resource type="Gradient" id="falloff"]',
           'offsets = PackedFloat32Array(0, 0.23, 0.61, 0.85, 1)',
           'colors = PackedColorArray(1, 1, 1, 0.94, 1, 1, 1, 0.85, 1, 1, 1, 0.52, 1, 1, 1, 0.17, 1, 1, 1, 0)', '',
           '[sub_resource type="GradientTexture2D" id="glow"]',
           'gradient = SubResource("falloff")', 'width = 256', 'height = 256', 'fill = 1',
           'fill_from = Vector2(0.5, 0.5)', 'fill_to = Vector2(1, 0.5)', '',
           '[sub_resource type="CanvasItemMaterial" id="emitter"]', 'light_mode = 1', '',
           '[node name="LungerTestRoom" type="Node2D"]', 'script = ExtResource("1")', '']

    def node(name: str, kind: str, parent: str, *props: str) -> None:
        out.append('[node name="%s" type="%s" parent="%s"]' % (name, kind, parent))
        out.extend(props)
        out.append('')

    node("Void", "CanvasLayer", ".", "layer = -1")
    node("Black", "ColorRect", "Void", "anchors_preset = 15", "anchor_right = 1.0", "anchor_bottom = 1.0",
         "mouse_filter = 2", "color = Color(0.003, 0.004, 0.007, 1)")
    node("Ambient", "CanvasModulate", ".", "color = Color(0.05, 0.055, 0.065, 1)")
    node("Bunker", "Node2D", ".")
    for name, (x0, y0, x1, y1), color in FLOORS:
        node(name, "Polygon2D", "Bunker", "color = Color(%s)" % color, "polygon = " + rect(x0, y0, x1, y1),
             "metadata/floor = 0")
    node("Walls", "StaticBody2D", "Bunker", 'script = ExtResource("2")')
    for index, (x0, y0, x1, y1) in enumerate(WALLS):
        node("Collision%d" % index, "CollisionPolygon2D", "Bunker/Walls", "polygon = " + rect(x0, y0, x1, y1))
        node("Foot%d" % index, "Polygon2D", "Bunker/Walls", "color = Color(%s)" % WALL_COLOR, "polygon = " + rect(x0, y0, x1, y1))
    out += ['[node name="WeldedDoor" parent="Bunker" instance=ExtResource("3")]', "position = Vector2(342, 519)",
            'door_name = "Welded bulkhead"', "welded = true", '']
    out += ['[node name="Barricade" parent="Bunker" instance=ExtResource("4")]', "position = Vector2(642, -7)", '']
    node("FixedLights", "Node2D", "Bunker")
    for index, (x, y) in enumerate(LAMPS):
        node("Lamp%d" % index, "PointLight2D", "Bunker/FixedLights", "position = Vector2(%d, %d)" % (x, y),
             "color = Color(0.92, 0.9, 0.84, 1)", "energy = 1.35", "shadow_enabled = true", "shadow_filter = 1",
             "shadow_filter_smooth = 0.6", 'texture = SubResource("glow")', "texture_scale = 3.2")
        node("Fixture", "Polygon2D", "Bunker/FixedLights/Lamp%d" % index, 'material = SubResource("emitter")',
             "color = Color(0.8, 0.78, 0.7, 1)", "polygon = " + rect(-9, -4, 9, 2))
    out += ['[node name="Player" parent="." instance=ExtResource("5")]', "position = Vector2(160, 400)", '']
    out += ['[node name="Lunger" parent="." instance=ExtResource("6")]', "position = Vector2(480, 400)", '']
    out += ['[node name="Specimen01" parent="." instance=ExtResource("7")]', "position = Vector2(260, 640)", '']
    node("SpecimenPatrol", "Node2D", ".")
    node("West", "Marker2D", "SpecimenPatrol", "position = Vector2(250, 640)")
    node("East", "Marker2D", "SpecimenPatrol", "position = Vector2(430, 640)")
    node("Help", "CanvasLayer", ".", "layer = 5")
    node("Text", "Label", "Help", "offset_left = 24.0", "offset_top = 80.0", "offset_right = 640.0",
         "offset_bottom = 160.0", "theme_override_font_sizes/font_size = 13",
         "modulate = Color(0.9, 0.88, 0.8, 0.85)",
         'text = "LUNGER TEST ROOM   F3 debug overlay   G god mode (on)   R reload   Backspace restart\\n'
         'Sidestep at a right angle after each tell. Bait dashes into the pillars (stun), the barricade (north,'
         ' 2 dashes) and the welded door (south)."')

    target = Path(__file__).resolve().parent.parent / "scenes" / "test_rooms" / "lunger_test_room.tscn"
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text("\n".join(out).rstrip() + "\n", encoding="utf-8", newline="\n")
    print("wrote", target)


if __name__ == "__main__":
    main()
