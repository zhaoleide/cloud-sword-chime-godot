"""Build 4 Song-Yuan curved Xianxia architecture GLB models.

All buildings face +Z (stairs & main plaque face +Z), bottom sits at Y = 0.0.
"""

from __future__ import annotations

import os
from typing import List

from .gltf_builder import (
    MaterialSpec,
    MeshBuilder,
    SceneBuilder,
    SceneNode,
    hex_to_linear_rgb,
    hex_to_linear_rgba,
)
from .textures import (
    make_lattice_window_tex,
    make_marble_tex,
    make_plaque_tex,
    make_roof_tile_tex,
)


def _mat(
    name: str,
    hex_col: str,
    tex: bytes | None = None,
    emissive_hex: str | None = None,
    emissive_strength: float = 0.0,
    emissive_tex: bytes | None = None,
    metallic: float = 0.0,
    roughness: float = 0.72,
    double_sided: bool = False,
) -> MaterialSpec:
    ec = (0.0, 0.0, 0.0)
    if emissive_hex:
        r, g, b = hex_to_linear_rgb(emissive_hex)
        ec = (r * emissive_strength, g * emissive_strength, b * emissive_strength)
    return MaterialSpec(
        name=name,
        base_color=(1.0, 1.0, 1.0, 1.0) if tex else hex_to_linear_rgba(hex_col),
        base_tex_png=tex,
        emissive_color=ec,
        emissive_tex_png=emissive_tex,
        metallic=metallic,
        roughness=roughness,
        double_sided=double_sided,
    )


def _add_plaque(
    parent: SceneNode,
    text: str,
    w: float,
    h: float,
    center: tuple[float, float, float],
    both_sides: bool = False,
    bg_hex: str = "#1C292E",
    gold_hex: str = "#F2CE62",
    depth: float = 0.24,
) -> None:
    tex = make_plaque_tex(text, bg_hex=bg_hex, gold_hex=gold_hex)
    plq_mat = _mat(f"plaque_{text}", "#FFFFFF", tex=tex, emissive_tex=tex, emissive_strength=0.14, roughness=0.45)
    frame_mat = _mat(f"plaque_frame_{text}", "#D8AC3E", metallic=0.78, roughness=0.28)
    frame = MeshBuilder()
    frame.add_box_beveled((w + 0.28, h + 0.24, depth), center, bevel=0.03)
    parent.add_prim(frame, frame_mat)

    face = MeshBuilder()
    cx, cy, cz = center
    hw, hh = w * 0.5, h * 0.5
    zf = cz + depth * 0.5 + 0.015
    face.add_quad(
        (cx - hw, cy - hh, zf),
        (cx + hw, cy - hh, zf),
        (cx + hw, cy + hh, zf),
        (cx - hw, cy + hh, zf),
        ((0.0, 1.0), (1.0, 1.0), (1.0, 0.0), (0.0, 0.0)),
        desired_normal=(0.0, 0.0, 1.0),
    )
    if both_sides:
        zb = cz - depth * 0.5 - 0.015
        face.add_quad(
            (cx + hw, cy - hh, zb),
            (cx - hw, cy - hh, zb),
            (cx - hw, cy + hh, zb),
            (cx + hw, cy + hh, zb),
            ((0.0, 1.0), (1.0, 1.0), (1.0, 0.0), (0.0, 0.0)),
            desired_normal=(0.0, 0.0, -1.0),
        )
    parent.add_prim(face, plq_mat)


def _build_palace(
    name: str,
    width: float,
    depth: float,
    height: float,
    roof_hex: str,
    roof_ridge_hex: str,
    wall_hex: str,
    pillar_hex: str,
    plaque_text: str,
    two_tier: bool,
    target_height: float,
) -> SceneNode:
    root = SceneNode(name)
    marble_tex = make_marble_tex("#ECE8DB", "#C6C0B0")
    roof_tex = make_roof_tile_tex(roof_hex, roof_ridge_hex)
    win_tex, win_emi = make_lattice_window_tex("#6B2A1E", "#FFE096")

    stone_mat = _mat(f"{name}_marble", "#FFFFFF", tex=marble_tex, roughness=0.72)
    wall_mat = _mat(f"{name}_wall", wall_hex, roughness=0.80)
    pillar_mat = _mat(f"{name}_pillar", pillar_hex, roughness=0.45)
    roof_mat = _mat(f"{name}_roof", "#FFFFFF", tex=roof_tex, roughness=0.38, double_sided=True)
    gold_mat = _mat(f"{name}_gold", "#DFB244", metallic=0.80, roughness=0.26, emissive_hex="#C99832", emissive_strength=0.14)
    wood_mat = _mat(f"{name}_wood", "#6E2E22", roughness=0.65)
    win_mat = _mat(f"{name}_window", "#FFFFFF", tex=win_tex, emissive_tex=win_emi, emissive_strength=0.75, roughness=0.55)
    lantern_mat = _mat(f"{name}_lantern", "#FF784E", emissive_hex="#FF5A2C", emissive_strength=1.55, roughness=0.45)

    # Stepped carved marble sumeru plinth (须弥座)
    plinth_h = 1.65
    stone = MeshBuilder()
    stone.add_box_beveled((width + 6.4, 0.55, depth + 6.0), (0.0, 0.275, 0.0), bevel=0.04)
    stone.add_box_beveled((width + 5.8, plinth_h - 0.55, depth + 5.4), (0.0, 0.55 + (plinth_h - 0.55) * 0.5, 0.0), bevel=0.04)
    # Front grand stairs (+Z) with side cheek walls
    stair_z0 = (depth + 5.4) * 0.5
    for s in range(5):
        sh = plinth_h * (5 - s) / 5.0
        stone.add_box_beveled((7.4, sh, 0.92), (0.0, sh * 0.5, stair_z0 + 0.45 + s * 0.88), bevel=0.02)
    for sx in (-3.95, 3.95):
        stone.add_box_beveled((0.55, plinth_h * 0.72, 4.6), (sx, plinth_h * 0.36, stair_z0 + 2.2), rot_deg=(18.0, 0.0, 0.0), bevel=0.04)
    # Marble balustrades flanking terrace front
    for sx in (-1.0, 1.0):
        bx0 = sx * 4.4
        bx1 = sx * (width * 0.5 + 2.65)
        b_mid = 0.5 * (bx0 + bx1)
        b_len = abs(bx1 - bx0)
        stone.add_box_beveled((b_len, 0.16, 0.28), (b_mid, plinth_h + 0.78, stair_z0 - 0.18), bevel=0.02)
        stone.add_box_beveled((b_len, 0.48, 0.20), (b_mid, plinth_h + 0.36, stair_z0 - 0.18))
        for k in range(3):
            px = bx0 + (bx1 - bx0) * (k / 2.0)
            stone.add_box_beveled((0.30, 1.05, 0.30), (px, plinth_h + 0.525, stair_z0 - 0.18), bevel=0.02)
            stone.add_sphere(0.14, center=(px, plinth_h + 1.12, stair_z0 - 0.18), segs_u=10, segs_v=8)

    # Hall walls
    walls = MeshBuilder()
    walls.add_box_beveled((width, height, depth), (0.0, plinth_h + height * 0.5, 0.0), bevel=0.05)

    # Glowing lattice grand doors & flanking windows proud of +Z face
    wins = MeshBuilder()
    fz = depth * 0.5 + 0.12
    wins.add_box_beveled((4.2, height * 0.68, 0.18), (0.0, plinth_h + height * 0.34, fz))
    for wx in (-width * 0.30, width * 0.30):
        wins.add_box_beveled((2.8, height * 0.42, 0.16), (wx, plinth_h + height * 0.50, fz))
    # Rear subtle windows
    bz = -depth * 0.5 - 0.10
    for wx in (-width * 0.28, width * 0.28):
        wins.add_box_beveled((2.4, height * 0.36, 0.14), (wx, plinth_h + height * 0.50, bz))

    # Vermilion entasis columns on stone drum plinths + front hanging lanterns
    pillars = MeshBuilder()
    lant = MeshBuilder()
    gold = MeshBuilder()
    wood = MeshBuilder()
    cols = 6 if width > 16.0 else 4
    cz_f = depth * 0.5 + 1.55
    for c in range(cols):
        cx = -width * 0.46 + (width * 0.92) * (c / float(cols - 1))
        stone.add_lathe([(0.52, 0.0), (0.46, 0.38), (0.38, 0.46)], segs=12, center=(cx, plinth_h, cz_f))
        pillars.add_lathe([(0.35, 0.44), (0.32, height * 0.5), (0.28, height)], segs=14, center=(cx, plinth_h, cz_f))
        if c == 0 or c == cols - 1:
            ly = plinth_h + height - 1.35
            lant.add_sphere(0.34, center=(cx, ly, cz_f + 0.58), scale=(0.90, 1.15, 0.90), segs_u=14, segs_v=10)
            gold.add_lathe([(0.20, 0.0), (0.24, 0.08)], segs=10, center=(cx, ly + 0.34, cz_f + 0.58))
            gold.add_lathe([(0.20, 0.08), (0.14, 0.0)], segs=10, center=(cx, ly - 0.42, cz_f + 0.58))

    # Golden terrace molding trim + wooden lintel & dougong bracket clusters
    gold.add_box_beveled((width + 6.1, 0.22, depth + 5.7), (0.0, plinth_h + 0.06, 0.0), bevel=0.02)
    wood.add_box_beveled((width + 1.2, 0.48, 0.52), (0.0, plinth_h + height - 0.22, cz_f))
    wood.add_dougong_row(width * 0.92, cz_f + 0.14, plinth_h + height - 0.02, count=cols + 3, scale=1.0)

    # Curved lower hip-and-gable roof (歇山顶)
    roof = MeshBuilder()
    r1_y = plinth_h + height + 0.18
    roof.add_curved_roof(width + 6.8, depth + 6.2, 3.05, droop=0.30, corner_lift=0.45, thickness=0.28, y_base=r1_y, uv_scale_x=5.0, uv_scale_z=2.5)
    gold.add_roof_ridges(width + 6.8, depth + 6.2, 3.05, droop=0.30, corner_lift=0.45, y_base=r1_y, ridge_r=0.17)

    if two_tier:
        upper_y = r1_y + 1.65
        upper_h = 2.65
        walls.add_box_beveled((width * 0.64, upper_h, depth * 0.60), (0.0, upper_y + upper_h * 0.5, 0.0), bevel=0.04)
        wood.add_dougong_row(width * 0.58, depth * 0.30 + 0.28, upper_y + upper_h - 0.18, count=7, scale=0.82)
        wins.add_box_beveled((width * 0.36, upper_h * 0.42, 0.18), (0.0, upper_y + upper_h * 0.46, depth * 0.30 + 0.10))
        r2_y = upper_y + upper_h + 0.05
        roof.add_curved_roof(width * 0.80, depth * 0.76, 2.85, droop=0.32, corner_lift=0.50, thickness=0.24, y_base=r2_y, uv_scale_x=4.0, uv_scale_z=2.0)
        gold.add_roof_ridges(width * 0.80, depth * 0.76, 2.85, droop=0.32, corner_lift=0.50, y_base=r2_y, ridge_r=0.18)

    root.add_prim(stone, stone_mat)
    root.add_prim(walls, wall_mat)
    root.add_prim(wins, win_mat)
    root.add_prim(pillars, pillar_mat)
    root.add_prim(wood, wood_mat)
    root.add_prim(roof, roof_mat)
    root.add_prim(gold, gold_mat)
    root.add_prim(lant, lantern_mat)

    if plaque_text:
        _add_plaque(root, plaque_text, 4.4, 1.32, (0.0, plinth_h + height - 0.85, cz_f + 0.56), both_sides=False)

    # Normalize to exact target height (bottom at Y = 0)
    max_y = 0.0
    for m, _ in root.primitives:
        _, mx = m.bounds()
        max_y = max(max_y, mx[1])
    if max_y > 0.1:
        # Scale uniformly around Y=0 to match target height
        s = target_height / max_y
        # Actually keep X/Z true to world_builder collider dimensions if close; slight Y adjust is even cleaner
        if abs(s - 1.0) > 0.15:
            root.scale = (s, s, s)
        else:
            root.scale = (1.0, s, 1.0)
    return root


def _build_paifang(title: str = "云深山门", target_height: float = 7.2) -> SceneNode:
    """Build 4-pillar, 3-bay Song-Yuan mountain gate facing +Z and -Z."""
    root = SceneNode("PaifangGate")
    marble_tex = make_marble_tex("#ECE8DB", "#C6C0B0")
    roof_tex = make_roof_tile_tex("#1E6F6E", "#104545")

    stone_mat = _mat("paifang_stone", "#FFFFFF", tex=marble_tex, roughness=0.72)
    pillar_mat = _mat("paifang_pillar", "#A83024", roughness=0.45)
    roof_mat = _mat("paifang_roof", "#FFFFFF", tex=roof_tex, roughness=0.36, double_sided=True)
    gold_mat = _mat("paifang_gold", "#E2B546", metallic=0.80, roughness=0.25, emissive_hex="#C99832", emissive_strength=0.14)
    lantern_mat = _mat("paifang_lantern", "#FF784E", emissive_hex="#FF5A2C", emissive_strength=1.55, roughness=0.45)

    stone = MeshBuilder()
    pillars = MeshBuilder()
    wood = MeshBuilder()
    roof = MeshBuilder()
    gold = MeshBuilder()
    lant = MeshBuilder()

    # Exact pillar X centers matching WorldBuilder colliders: [-4.8, -2.5, 2.5, 4.8]
    for px in (-4.8, -2.5, 2.5, 4.8):
        # Drum plinth stones (抱鼓石) flanking each pillar base
        stone.add_box_beveled((0.92, 0.72, 1.38), (px, 0.36, 0.0), bevel=0.05)
        for sz in (-0.64, 0.64):
            stone.add_sphere(0.28, center=(px, 0.42, sz), scale=(0.65, 1.0, 0.95), segs_u=12, segs_v=10)
        h = 5.55 if abs(px) < 3.0 else 4.55
        pillars.add_lathe([(0.32, 0.70), (0.30, 0.70 + h * 0.5), (0.27, 0.70 + h)], segs=14, center=(px, 0.0, 0.0))

    # Crossbeams & dougong brackets across main & side bays
    pillars.add_box_beveled((5.65, 0.62, 0.52), (0.0, 5.08, 0.0), bevel=0.03)
    gold.add_box_beveled((5.4, 0.16, 0.60), (0.0, 5.45, 0.0))
    gold.add_box_beveled((5.4, 0.14, 0.60), (0.0, 4.72, 0.0))
    for side in (-1.0, 1.0):
        pillars.add_box_beveled((2.8, 0.48, 0.44), (side * 3.65, 4.18, 0.0), bevel=0.03)
        gold.add_box_beveled((2.6, 0.12, 0.52), (side * 3.65, 4.46, 0.0))

    # Build curved roofs cleanly via sub MeshBuilders
    mr = MeshBuilder()
    mr.add_curved_roof(7.9, 2.75, 1.55, droop=0.32, corner_lift=0.48, thickness=0.22, y_base=5.65, uv_scale_x=4.0, uv_scale_z=1.5)
    roof.merge(mr)
    gold.add_roof_ridges(7.9, 2.75, 1.55, droop=0.32, corner_lift=0.48, y_base=5.65, ridge_r=0.13)

    for side in (-1.0, 1.0):
        sr = MeshBuilder()
        sr.add_curved_roof(3.65, 2.25, 1.08, droop=0.32, corner_lift=0.48, thickness=0.18, y_base=4.65, uv_scale_x=2.5, uv_scale_z=1.5)
        sr.transform((side * 3.65, 0.0, 0.0))
        roof.merge(sr)
        srg = MeshBuilder()
        srg.add_roof_ridges(3.65, 2.25, 1.08, droop=0.32, corner_lift=0.48, y_base=4.65, ridge_r=0.10)
        srg.transform((side * 3.65, 0.0, 0.0))
        gold.merge(srg)
        # Hanging gate lanterns
        lant.add_sphere(0.24, center=(side * 2.1, 4.15, 0.42), scale=(0.9, 1.15, 0.9), segs_u=12, segs_v=8)
        lant.add_sphere(0.24, center=(side * 2.1, 4.15, -0.42), scale=(0.9, 1.15, 0.9), segs_u=12, segs_v=8)

    # Dougong brackets under main gate roof
    wood.add_dougong_row(4.6, 0.0, 5.38, count=5, scale=0.72)

    root.add_prim(stone, stone_mat)
    root.add_prim(pillars, pillar_mat)
    root.add_prim(wood, pillar_mat)
    root.add_prim(roof, roof_mat)
    root.add_prim(gold, gold_mat)
    root.add_prim(lant, lantern_mat)

    _add_plaque(root, title, 3.05, 0.94, (0.0, 5.15, 0.0), both_sides=True, bg_hex="#182B2E", gold_hex="#F4CE62", depth=0.68)

    # Fit exact vertical height while preserving X pillar spacing
    max_y = 0.0
    for m, _ in root.primitives:
        _, mx = m.bounds()
        max_y = max(max_y, mx[1])
    if max_y > 0.1:
        root.scale = (1.0, target_height / max_y, 1.0)
    return root


def generate_all(base_dir: str) -> List[dict]:
    results = []
    specs = [
        (
            "architecture/main_palace.glb",
            _build_palace(
                "MainPalace", 21.0, 11.2, 5.8,
                "#186A6B", "#0C3E40", "#EDE8DA", "#A83226",
                "云深仙殿", two_tier=True, target_height=11.5,
            ),
        ),
        ("architecture/paifang.glb", _build_paifang("云深山门", 7.2)),
        (
            "architecture/side_hall_forge.glb",
            _build_palace(
                "SideHallForge", 10.8, 7.8, 4.4,
                "#7E3B26", "#461E14", "#EAE0D2", "#8E3425",
                "百炼阁", two_tier=False, target_height=8.2,
            ),
        ),
        (
            "architecture/side_hall_library.glb",
            _build_palace(
                "SideHallLibrary", 10.8, 7.8, 4.4,
                "#245A84", "#12304A", "#E9EEF2", "#8E3425",
                "藏经阁", two_tier=False, target_height=8.2,
            ),
        ),
    ]
    for rel, root in specs:
        out = os.path.join(base_dir, rel)
        results.append(SceneBuilder(root, add_idle_anim=False).export_glb(out))
    return results
