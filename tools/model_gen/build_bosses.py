"""Build all 12 unique chapter Boss GLB models matching ChapterData.BOSS_SPECS.

All bosses face -Z, bottom sits at Y = 0.0, with Body + rotating Halo (+ optional ArmL/ArmR) pivots.
"""

from __future__ import annotations

import math
import os
from typing import List

from .gltf_builder import (
    MaterialSpec,
    MeshBuilder,
    SceneBuilder,
    SceneNode,
    catmull_rom_chain,
    hex_to_linear_rgb,
    hex_to_linear_rgba,
)
from .textures import (
    make_anime_face_tex,
    make_armor_tex,
    make_blade_tex,
    make_robe_tex,
    make_scale_tex,
)


def _mat(
    name: str,
    hex_col: str,
    tex: bytes | None = None,
    emissive_hex: str | None = None,
    emissive_strength: float = 0.0,
    emissive_tex: bytes | None = None,
    metallic: float = 0.0,
    roughness: float = 0.62,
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


def _fit_height(root: SceneNode, target_h: float) -> SceneNode:
    def _y_bounds(node: SceneNode, oy: float) -> tuple[float, float]:
        cy = oy + node.translation[1]
        lo, hi = 1e9, -1e9
        for m, _ in node.primitives:
            if m.positions:
                mn, mx = m.bounds()
                lo = min(lo, mn[1] + cy)
                hi = max(hi, mx[1] + cy)
        for ch in node.children:
            clo, chi = _y_bounds(ch, cy)
            lo, hi = min(lo, clo), max(hi, chi)
        return lo, hi

    lo, hi = _y_bounds(root, 0.0)
    h = max(0.01, hi - lo)
    s = target_h / h
    root.scale = (s, s, s)
    root.translation = (0.0, -lo * s, 0.0)
    return root


def _build_eastern_dragon(
    name: str,
    target_h: float,
    primary_hex: str,
    secondary_hex: str,
    accent_hex: str,
    horn_hex: str,
    armillary: bool = False,
) -> SceneNode:
    """Sculpted S-coiled rising Eastern dragon facing -Z with antlers, whiskers, claws & dharma Halo."""
    root = SceneNode(name)
    body = SceneNode("Body")
    root.add_child(body)

    sc_tex, sc_emi = make_scale_tex(primary_hex, secondary_hex, accent_hex)
    scale_mat = _mat(f"{name}_scales", "#FFFFFF", tex=sc_tex, emissive_tex=sc_emi, emissive_strength=0.45, metallic=0.28, roughness=0.42)
    horn_mat = _mat(f"{name}_horn", horn_hex, metallic=0.72, roughness=0.28, emissive_hex=horn_hex, emissive_strength=0.22)
    glow_mat = _mat(f"{name}_glow", accent_hex, emissive_hex=accent_hex, emissive_strength=1.6)
    belly_mat = _mat(f"{name}_belly", horn_hex, roughness=0.48)

    # S-coiled majestic ascending spine
    ctrl = [
        (-1.45, 0.42, 1.35),
        (1.30, 0.68, 1.05),
        (-1.10, 1.68, 0.55),
        (1.05, 2.65, 0.15),
        (-0.55, 3.65, -0.35),
        (0.0, 4.35, -0.78),
    ]
    spine = catmull_rom_chain(ctrl, 8)
    radii = [
        (0.14, 0.14),
        (0.32, 0.30),
        (0.46, 0.42),
        (0.54, 0.48),
        (0.50, 0.44),
        (0.40, 0.36),
    ]
    dragon_mesh = MeshBuilder()
    dragon_mesh.add_tube(spine, radii, segs=16, fin_height=0.24, u_scale=2.0, v_scale=5.0)
    # 4 clawed dragon limbs flaring dynamically
    for sx, py, pz in ((-1.0, 3.45, -0.25), (1.0, 3.25, -0.15), (-1.0, 1.85, 0.55), (1.0, 1.55, 0.75)):
        lp = catmull_rom_chain([(sx * 0.35, py, pz), (sx * 1.15, py - 0.15, pz - 0.35), (sx * 1.38, py - 0.48, pz - 0.78)], 4)
        dragon_mesh.add_tube(lp, [0.22, 0.15, 0.11], segs=9)
        for ci in (-1, 0, 1):
            dragon_mesh.add_blade(0.32, 0.065, 0.035, y_base=0.0, center=(sx * 1.38 + ci * 0.10, py - 0.52, pz - 0.85), rot_deg=(-105.0, 0.0, ci * 16.0))
    # Sculpted snout / brow / lower jaw facing -Z
    hc = (0.0, 4.55, -1.08)
    dragon_mesh.add_sphere(0.52, center=hc, scale=(0.98, 0.82, 1.18), segs_u=18, segs_v=12)
    dragon_mesh.add_box_beveled((0.64, 0.36, 0.96), (0.0, 4.46, -1.68), bevel=0.09)
    dragon_mesh.add_box_beveled((0.52, 0.20, 0.78), (0.0, 4.18, -1.58), rot_deg=(12.0, 0.0, 0.0), bevel=0.06)
    body.add_prim(dragon_mesh, scale_mat)

    # Golden brow crests, branching stag antlers, whiskers, fangs & dorsal flames
    horns = MeshBuilder()
    for sx in (-1.0, 1.0):
        # Main branching stag antler sweeping back & up
        a_pts = catmull_rom_chain([
            (sx * 0.26, 4.92, -0.92),
            (sx * 0.58, 5.45, -0.45),
            (sx * 0.88, 5.95, -0.10),
        ], 4)
        horns.add_tube(a_pts, [0.095, 0.068, 0.018], segs=8)
        b_pts = catmull_rom_chain([(sx * 0.52, 5.36, -0.52), (sx * 0.38, 5.78, -0.68)], 3)
        horns.add_tube(b_pts, [0.055, 0.014], segs=6)
        # Sweeping long whiskers (龙须)
        w_pts = catmull_rom_chain([
            (sx * 0.30, 4.38, -2.02),
            (sx * 0.92, 4.22, -2.28),
            (sx * 1.48, 3.85, -1.92),
            (sx * 1.72, 3.55, -1.45),
        ], 5)
        horns.add_tube(w_pts, [0.036, 0.026, 0.016, 0.005], segs=6)
        # Fangs
        horns.add_blade(0.24, 0.065, 0.04, y_base=0.0, center=(sx * 0.20, 4.34, -1.95), rot_deg=(180.0, 0.0, 0.0))
    body.add_prim(horns, horn_mat)

    # Tail tuft + glowing eyes + pearl/orb
    glow = MeshBuilder()
    for sx in (-1.0, 1.0):
        glow.add_sphere(0.115, center=(sx * 0.34, 4.70, -1.48), scale=(1.1, 0.72, 0.85), segs_u=12, segs_v=8)
    # Tail flame fan
    glow.add_lotus_petal(0.95, 0.42, curl=0.25, thickness=0.06, center=(-1.50, 0.45, 1.38), rot_deg=(45.0, -70.0, 20.0))
    # Floating Dragon Pearl (龙珠) off to the side so jaws, fangs & eyes show clearly!
    glow.add_sphere(0.24, center=(1.58, 4.45, -1.85), segs_u=14, segs_v=10)
    body.add_prim(glow, glow_mat)

    # Rear rotating Dharma Halo or Armillary Sphere (浑天仪 for Astral Dragon)
    halo = SceneNode("Halo", translation=(0.0, 3.65, 0.45))
    hm = MeshBuilder()
    if armillary:
        hm.add_torus(2.35, 0.085, segs_u=36, segs_v=10, axis="z")
        hm.add_torus(2.05, 0.070, segs_u=32, segs_v=8, axis="y", rot_deg=(28.0, 0.0, 18.0))
        hm.add_torus(1.75, 0.060, segs_u=28, segs_v=8, axis="x", rot_deg=(0.0, 35.0, 22.0))
        halo.add_prim(hm, horn_mat)
        stars = MeshBuilder()
        for k in range(8):
            a = k * math.tau / 8.0
            stars.add_sphere(0.14, center=(math.cos(a) * 2.35, math.sin(a) * 2.35, 0.0), segs_u=10, segs_v=8)
        halo.add_prim(stars, glow_mat)
    else:
        hm.add_torus(2.25, 0.11, segs_u=36, segs_v=10, axis="z")
        hm.add_torus(1.88, 0.055, segs_u=32, segs_v=8, axis="z")
        for k in range(8):
            a = k * math.tau / 8.0
            hm.add_blade(0.55, 0.18, 0.05, y_base=0.0, center=(math.cos(a) * 2.15, math.sin(a) * 2.15, 0.0), rot_deg=(0.0, 0.0, math.degrees(a) - 90.0))
        halo.add_prim(hm, horn_mat)
    body.add_child(halo)

    # Tiny belly trim plate under jaw for silhouette contrast
    bl = MeshBuilder()
    bl.add_sphere(0.28, center=(0.0, 4.02, -0.92), scale=(1.0, 0.45, 1.3), segs_u=10, segs_v=8)
    body.add_prim(bl, belly_mat)
    return _fit_height(root, target_h)


def _build_deity_boss(
    name: str,
    target_h: float,
    robe_base: str,
    robe_trim: str,
    gold_hex: str,
    glow_hex: str,
    motif: str,
    face_style: str = "hero",
    eye_hex: str = "#FFD048",
    four_armed: bool = False,
    lotus_throne: bool = False,
    thunder_drums: bool = False,
    orbiting_swords: int = 0,
    pheasant_plumes: bool = False,
    dual_halberds: bool = False,
    big_greatsword: bool = False,
    third_eye: bool = False,
    imperial_crown: bool = False,
) -> SceneNode:
    root = SceneNode(name)
    body = SceneNode("Body")
    root.add_child(body)

    r_tex = make_robe_tex(robe_base, robe_trim, gold_hex, motif=motif)
    ar_tex, ar_emi = make_armor_tex(robe_trim, gold_hex, glow_hex)
    f_tex = make_anime_face_tex(skin_hex="#F5DEC8", eye_hex=eye_hex, brow_hex="#201C24", style=face_style)

    robe_mat = _mat(f"{name}_robe", "#FFFFFF", tex=r_tex, roughness=0.65, double_sided=True)
    armor_mat = _mat(f"{name}_armor", "#FFFFFF", tex=ar_tex, emissive_tex=ar_emi, emissive_strength=0.45, metallic=0.70, roughness=0.32)
    gold_mat = _mat(f"{name}_gold", gold_hex, metallic=0.82, roughness=0.25, emissive_hex=gold_hex, emissive_strength=0.18)
    glow_mat = _mat(f"{name}_glow", glow_hex, emissive_hex=glow_hex, emissive_strength=0.95)
    drum_mat = _mat(f"{name}_drum", glow_hex, emissive_hex=glow_hex, emissive_strength=0.52, roughness=0.45)
    face_mat = _mat(f"{name}_face", "#FFFFFF", tex=f_tex, roughness=0.62)
    hair_mat = _mat(f"{name}_hair", "#1B1E28", roughness=0.52)

    base_y = 0.0
    if lotus_throne:
        # 12-petal blooming jade-white lotus throne
        base_y = 0.65
        lotus = MeshBuilder()
        lotus.add_lathe([(0.65, 0.0), (0.98, 0.35), (0.72, 0.68)], segs=18)
        for ring_i, (cnt, plen, pw, curl, tilt) in enumerate(((10, 1.35, 0.56, 0.38, 52.0), (8, 1.05, 0.46, 0.28, 30.0))):
            for k in range(cnt):
                a = k * (360.0 / cnt) + ring_i * 18.0
                lotus.add_lotus_petal(plen, pw, curl=curl, thickness=0.055, center=(math.sin(math.radians(a)) * 0.55, 0.18 + ring_i * 0.18, math.cos(math.radians(a)) * 0.55), rot_deg=(tilt, a, 0.0))
        body.add_prim(lotus, _mat(f"{name}_lotus", "#E8FAF4", emissive_hex=glow_hex, emissive_strength=0.28, roughness=0.38))

    # Grand sweeping multi-layered robes
    robe = MeshBuilder()
    robe.add_lathe(
        [(0.95, base_y + 0.02), (0.78, base_y + 0.95), (0.52, base_y + 2.05), (0.48, base_y + 2.35), (0.64, base_y + 3.25), (0.44, base_y + 3.68)],
        segs=24, fold_amp=0.10, fold_freq=8, ellipse_x=1.08, ellipse_z=0.86, uv_front_neg_z=True,
    )
    body.add_prim(robe, robe_mat)

    # Chest emblem armor & layered grand shoulder pauldrons
    armor = MeshBuilder()
    armor.add_box_beveled((0.86, 0.92, 0.66), (0.0, base_y + 2.95, -0.10), bevel=0.08)
    for sx in (-1.0, 1.0):
        armor.add_lathe([(0.44, 0.0), (0.38, 0.22), (0.20, 0.36)], segs=12, center=(sx * 0.78, base_y + 3.28, 0.0), rot_deg=(0.0, 0.0, -sx * 24.0), ellipse_x=1.18, ellipse_z=1.0)
    body.add_prim(armor, armor_mat)

    # Glowing chest sigil & floating silk ribbons
    glow = MeshBuilder()
    glow.add_sphere(0.18, center=(0.0, base_y + 3.00, -0.44), scale=(1.0, 1.25, 0.45), segs_u=12, segs_v=8)
    for sx in (-1.0, 1.0):
        rb_pts = catmull_rom_chain([
            (sx * 0.55, base_y + 3.35, 0.16),
            (sx * 1.28, base_y + 3.80, 0.38),
            (sx * 1.48, base_y + 2.35, 0.60),
            (sx * 1.05, base_y + 0.95, 0.75),
        ], 6)
        glow.add_tube(rb_pts, [(0.11, 0.02), (0.14, 0.02), (0.12, 0.02), (0.03, 0.01)], segs=7)
    body.add_prim(glow, glow_mat)

    # Expressive front-facing sculpted head (-Z) + majestic hair & crown
    head_y = base_y + 4.02
    hm = MeshBuilder()
    hm.add_sculpted_head(rx=0.32, ry=0.36, rz=0.33, center=(0.0, head_y, 0.0))
    body.add_prim(hm, face_mat)
    hair = MeshBuilder()
    hair.add_sphere(0.36, center=(0.0, head_y + 0.12, 0.08), scale=(1.04, 0.95, 1.08), segs_u=16, segs_v=12)
    hair.add_tube(catmull_rom_chain([(0.0, head_y + 0.05, 0.30), (0.0, head_y - 0.85, 0.55), (0.0, head_y - 1.95, 0.75)], 5), [(0.26, 0.09), (0.30, 0.09), (0.06, 0.02)], segs=9)
    body.add_prim(hair, hair_mat)

    crown = MeshBuilder()
    if imperial_crown:
        # Flat-topped regal Emperor Mianliu crown (冕旒) with jade bead curtain
        crown.add_lathe([(0.32, head_y + 0.24), (0.36, head_y + 0.48), (0.30, head_y + 0.62)], segs=12)
        crown.add_box_beveled((1.28, 0.07, 0.78), (0.0, head_y + 0.65, 0.0), bevel=0.015)
        for bx in (-0.42, -0.21, 0.0, 0.21, 0.42):
            crown.add_tube([(bx, head_y + 0.62, -0.36), (bx, head_y + 0.36, -0.36)], [0.014, 0.018], segs=6)
            crown.add_tube([(bx, head_y + 0.62, 0.36), (bx, head_y + 0.36, 0.36)], [0.014, 0.018], segs=6)
    else:
        for k in range(5):
            a = (k - 2) * 0.42
            crown.add_blade(0.65 - abs(k - 2) * 0.08, 0.16, 0.05, y_base=head_y + 0.30, center=(math.sin(a) * 0.26, 0.0, -math.cos(a) * 0.16), rot_deg=(-8.0, 0.0, -math.degrees(a) * 0.7))
    if pheasant_plumes:
        # Twin sweeping pheasant plumes (雉鸡翎) for Celestial General
        for sx in (-1.0, 1.0):
            pl = catmull_rom_chain([(sx * 0.22, head_y + 0.46, 0.02), (sx * 0.92, head_y + 1.15, 0.24), (sx * 1.48, head_y + 0.82, 0.55), (sx * 1.65, head_y + 0.25, 0.72)], 5)
            crown.add_tube(pl, [0.055, 0.042, 0.028, 0.008], segs=7)
    if third_eye:
        te = MeshBuilder()
        te.add_sphere(0.065, center=(0.0, head_y + 0.18, -0.32), scale=(0.75, 1.35, 0.45), segs_u=10, segs_v=8)
        body.add_prim(te, glow_mat)
    body.add_prim(crown, gold_mat)

    # Arms (+ optional extra pair for 4-armed Blood Asura!)
    arm_pairs = [(-1.0, 1.0, base_y + 3.22, "ArmL", "ArmR")]
    if four_armed:
        arm_pairs.append((-1.0, 1.0, base_y + 2.55, "ArmL2", "ArmR2"))
    for sx_l, sx_r, ay, nl, nr in arm_pairs:
        for sx, nm in ((sx_l, nl), (sx_r, nr)):
            an = SceneNode(nm, translation=(sx * 0.84, ay, 0.0))
            am = MeshBuilder()
            am.add_lathe([(0.24, -1.25), (0.20, -0.60), (0.26, 0.0)], segs=12, fold_amp=0.06, fold_freq=5)
            an.add_prim(am, armor_mat if four_armed or big_greatsword else robe_mat)
            # Held weapons flared dramatically outward for clean boss silhouette
            if dual_halberds or (big_greatsword and nm == "ArmR"):
                wp = MeshBuilder()
                if big_greatsword:
                    b_tex, b_emi = make_blade_tex("#5A4A3E", glow_hex)
                    bmat = _mat(f"{name}_gs", "#FFFFFF", tex=b_tex, emissive_tex=b_emi, emissive_strength=0.95, metallic=0.72)
                    wp.add_blade(3.45, 0.56, 0.12, y_base=-0.35, center=(sx * 0.65, -0.78, -0.35), rot_deg=(-18.0, 0.0, -sx * 28.0))
                    an.add_prim(wp, bmat)
                else:
                    wp.add_lathe([(0.055, -1.9), (0.055, 2.2)], segs=8, center=(sx * 0.62, -0.75, -0.25), rot_deg=(-16.0, 0.0, -sx * 24.0))
                    wp.add_blade(1.15, 0.34, 0.07, y_base=1.85, center=(sx * 0.62, -0.75, -0.25), rot_deg=(-16.0, 0.0, -sx * 24.0))
                    an.add_prim(wp, gold_mat if not four_armed else glow_mat)
            body.add_child(an)

    # Grand rotating Halo behind back (swords, thunder drums, Taiji ring, or lotus aura)
    halo = SceneNode("Halo", translation=(0.0, base_y + 3.15, 0.72))
    hm = MeshBuilder()
    hm.add_torus(1.95, 0.095, segs_u=36, segs_v=10, axis="z")
    hm.add_torus(1.52, 0.052, segs_u=32, segs_v=8, axis="z")
    halo.add_prim(hm, gold_mat)

    hg = MeshBuilder()
    if thunder_drums:
        # Bronze-rimmed thunder drums with deep violet-glow faces
        drum_rims = MeshBuilder()
        for k in range(8):
            a = k * math.tau / 8.0
            cx, cy = math.cos(a) * 1.95, math.sin(a) * 1.95
            drum_rims.add_torus(0.28, 0.055, segs_u=16, segs_v=6, axis="z", center=(cx, cy, 0.0))
            hg.add_lathe([(0.24, -0.09), (0.26, 0.0), (0.24, 0.09)], segs=12, center=(cx, cy, 0.0), rot_deg=(90.0, 0.0, 0.0))
        halo.add_prim(drum_rims, gold_mat)
        halo.add_prim(hg, drum_mat)
    elif orbiting_swords > 0:
        for k in range(orbiting_swords):
            a = k * math.tau / orbiting_swords + math.pi * 0.5
            hg.add_blade(1.45, 0.22, 0.06, y_base=-0.35, center=(math.cos(a) * 2.15, math.sin(a) * 2.15, 0.0), rot_deg=(0.0, 0.0, math.degrees(a) - 90.0))
        halo.add_prim(hg, glow_mat)
    else:
        for k in range(12):
            a = k * math.tau / 12.0
            hg.add_lotus_petal(0.55, 0.22, curl=0.14, thickness=0.04, center=(math.cos(a) * 1.90, math.sin(a) * 1.90, 0.0), rot_deg=(0.0, 0.0, math.degrees(a) - 90.0))
        halo.add_prim(hg, glow_mat)
    body.add_child(halo)

    return _fit_height(root, target_h)


def generate_all(base_dir: str) -> List[dict]:
    results = []
    specs = [
        ("enemies/boss_primordial_dragon.glb", _build_eastern_dragon("BossPrimordialDragon", 5.8, "#1A5C5C", "#0E2D32", "#5EF2DF", "#E5BC50")),
        ("enemies/boss_bamboo_spirit.glb", _build_deity_boss("BossBambooSpirit", 5.2, "#E4F4E6", "#2B7A56", "#D8B854", "#68F0A8", motif="cloud", face_style="hero", eye_hex="#268A5E", orbiting_swords=6)),
        ("enemies/boss_sword_colossus.glb", _build_deity_boss("BossSwordColossus", 6.0, "#3A2C28", "#6C4832", "#C98A42", "#FF8C3A", motif="forge", face_style="smith", eye_hex="#FF7828", big_greatsword=True, orbiting_swords=6)),
        ("enemies/boss_flame_dragon.glb", _build_eastern_dragon("BossFlameDragon", 6.2, "#3D1E18", "#1C0C0A", "#FF6820", "#FFB846")),
        ("enemies/boss_blood_asura.glb", _build_deity_boss("BossBloodAsura", 5.8, "#5A1826", "#9E2034", "#D8B49A", "#FF304C", motif="forge", face_style="smith", eye_hex="#FF2846", four_armed=True, dual_halberds=True)),
        ("enemies/boss_abyss_lord.glb", _build_deity_boss("BossAbyssLord", 6.0, "#241838", "#4B2B72", "#9A6BFF", "#C88CFF", motif="constellation", face_style="scholar", eye_hex="#B46BFF", third_eye=True, imperial_crown=True)),
        ("enemies/boss_frost_serpent.glb", _build_eastern_dragon("BossFrostSerpent", 6.2, "#6AC0E8", "#2B668E", "#C6F4FF", "#E2F8FF")),
        ("enemies/boss_lotus_immortal.glb", _build_deity_boss("BossLotusImmortal", 5.6, "#ECF8F4", "#329688", "#E4BA58", "#6CF2DE", motif="lotus", face_style="fairy", eye_hex="#2A9A8C", lotus_throne=True)),
        ("enemies/boss_celestial_general.glb", _build_deity_boss("BossCelestialGeneral", 6.0, "#8E2822", "#B88E2E", "#F0C850", "#FFE478", motif="imperial", face_style="hero", eye_hex="#D4A024", pheasant_plumes=True, dual_halberds=True)),
        ("enemies/boss_astral_dragon.glb", _build_eastern_dragon("BossAstralDragon", 6.6, "#223468", "#0E1634", "#7CF0FF", "#F0C858", armillary=True)),
        ("enemies/boss_thunder_deity.glb", _build_deity_boss("BossThunderDeity", 6.2, "#2E2258", "#5E3CA0", "#E8BE54", "#C48CFF", motif="constellation", face_style="envoy", eye_hex="#B87CFF", thunder_drums=True, imperial_crown=True)),
        ("enemies/boss_chaos_progenitor.glb", _build_deity_boss("BossChaosProgenitor", 6.8, "#F8F2E2", "#B88C28", "#F6D458", "#FFF2A2", motif="imperial", face_style="envoy", eye_hex="#F0B830", imperial_crown=True, third_eye=True, orbiting_swords=6)),
    ]
    for rel, root in specs:
        out = os.path.join(base_dir, rel)
        results.append(SceneBuilder(root, add_idle_anim=True, anim_node_name="Body").export_glb(out))
    return results
