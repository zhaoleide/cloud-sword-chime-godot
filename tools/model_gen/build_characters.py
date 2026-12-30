"""Build all 7 custom character & weapon GLB models (hero, sword, 5 Xianxia NPCs).

All characters face -Z, feet sit at Y = 0.0, exact target heights matching AssetSlotLoader.
"""

from __future__ import annotations

import os
from typing import Dict, List, Tuple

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


def _build_styled_hair(
    head_node: SceneNode,
    hair_mat: MaterialSpec,
    gold_mat: MaterialSpec,
    jade_mat: MaterialSpec,
    style: str = "hero",
) -> None:
    """Build multi-strand stylized anime/Xianxia hair facing -Z without obscuring eyes."""
    cap = MeshBuilder()
    # Slightly raised & back-shifted cranium shell covering crown, sides, and back (+Z)
    cap.add_sphere(0.168, center=(0.0, 0.055, 0.032), scale=(1.02, 0.94, 1.05), segs_u=22, segs_v=14)
    # Back hair volume wrapping around neck
    cap.add_lathe(
        [(0.145, -0.11), (0.162, -0.02), (0.160, 0.06), (0.125, 0.14), (0.04, 0.19)],
        segs=18,
        y_offset=0.0,
        center=(0.0, 0.02, 0.042),
        ellipse_x=1.0,
        ellipse_z=0.92,
    )

    # Side face-framing locks (flanking cheeks out at x = +-0.128, keeping eyes completely clear!)
    for sx in (-1.0, 1.0):
        side_pts = catmull_rom_chain([
            (sx * 0.125, 0.115, -0.065),
            (sx * 0.148, 0.020, -0.072),
            (sx * 0.136, -0.105, -0.052),
            (sx * 0.112, -0.220, -0.028),
        ], 4)
        cap.add_tube(side_pts, [0.034, 0.038, 0.026, 0.008], segs=8)

    # Upper forehead bangs staying cleanly above eye brow line (y >= +0.088)
    bang_xs = [-0.095, -0.058, -0.018, 0.022, 0.060, 0.096]
    for i, bx in enumerate(bang_xs):
        tip_y = 0.105 if i in (2, 3) else (0.092 if i in (1, 4) else 0.072)
        b_pts = catmull_rom_chain([
            (bx * 0.85, 0.175, -0.028),
            (bx, 0.142, -0.118),
            (bx * 1.04, tip_y, -0.136),
        ], 3)
        cap.add_tube(b_pts, [0.028, 0.022, 0.005], segs=6)

    head_node.add_prim(cap, hair_mat)

    # Crowns & topknots by character archetype
    orn = MeshBuilder()
    jade = MeshBuilder()
    if style == "hero":
        # Sculpted topknot + golden lotus crown + jade hairpin
        knot = MeshBuilder()
        knot.add_sphere(0.068, center=(0.0, 0.235, 0.045), scale=(0.95, 1.05, 0.95), segs_u=14, segs_v=10)
        head_node.add_prim(knot, hair_mat)
        orn.add_lathe([(0.062, 0.185), (0.076, 0.220), (0.064, 0.242)], segs=12, center=(0.0, 0.0, 0.045))
        for k in range(6):
            ang = k * 60.0
            orn.add_lotus_petal(0.065, 0.036, curl=0.22, thickness=0.008, center=(0.0, 0.195, 0.045), rot_deg=(-18.0, ang, 0.0))
        orn.add_tube([(-0.165, 0.220, 0.048), (0.165, 0.226, 0.048)], [0.008, 0.008], segs=6)
        jade.add_sphere(0.018, center=(-0.175, 0.220, 0.048), segs_u=10, segs_v=8)
        jade.add_sphere(0.018, center=(0.175, 0.226, 0.048), segs_u=10, segs_v=8)
    elif style == "elder":
        knot = MeshBuilder()
        knot.add_sphere(0.070, center=(0.0, 0.235, 0.040), segs_u=14, segs_v=10)
        head_node.add_prim(knot, hair_mat)
        # Tall Daoist lotus bun crown
        orn.add_lathe([(0.072, 0.185), (0.088, 0.245), (0.056, 0.290)], segs=12, center=(0.0, 0.0, 0.040))
        jade.add_tube([(-0.17, 0.23, 0.04), (0.17, 0.23, 0.04)], 0.010, segs=6)
    elif style == "smith":
        # Rugged tied high ponytail + bronze brow-band
        orn.add_torus(0.156, 0.016, segs_u=24, segs_v=8, axis="y", center=(0.0, 0.088, 0.015))
        orn.add_box_beveled((0.068, 0.046, 0.022), (0.0, 0.090, -0.145), bevel=0.005)
        knot = MeshBuilder()
        knot.add_sphere(0.068, center=(0.0, 0.225, 0.065), segs_u=12, segs_v=10)
        head_node.add_prim(knot, hair_mat)
    elif style == "fairy":
        # Twin chignon buns + jade lotus hairpins
        buns = MeshBuilder()
        for sx in (-1.0, 1.0):
            buns.add_sphere(0.062, center=(sx * 0.125, 0.195, 0.032), scale=(0.95, 1.08, 0.92), segs_u=12, segs_v=10)
            orn.add_lotus_petal(0.062, 0.038, curl=0.30, thickness=0.008, center=(sx * 0.13, 0.17, 0.015), rot_deg=(-28.0, sx * 35.0, 0.0))
            orn.add_tube([(sx * 0.10, 0.20, 0.035), (sx * 0.24, 0.255, 0.02)], [0.007, 0.005], segs=6)
            jade.add_sphere(0.018, center=(sx * 0.245, 0.257, 0.02), segs_u=10, segs_v=8)
        head_node.add_prim(buns, hair_mat)
    elif style == "scholar":
        # Tall black-jade Confucian-Daoist scholar cap (儒巾)
        cap2 = MeshBuilder()
        cap2.add_lathe([(0.150, 0.095), (0.155, 0.190), (0.132, 0.255), (0.088, 0.285)], segs=12, center=(0.0, 0.0, 0.02))
        jade.add_prim if False else None
        jade.add_box_beveled((0.048, 0.060, 0.020), (0.0, 0.175, -0.145), bevel=0.004)
        head_node.add_prim(cap2, _mat(f"{style}_cap", "#1B2632", roughness=0.55))
        orn.add_torus(0.152, 0.011, segs_u=24, segs_v=8, axis="y", center=(0.0, 0.105, 0.02))
    elif style == "envoy":
        # Noble high golden celestial crown with arched phoenix wings
        orn.add_lathe([(0.105, 0.165), (0.125, 0.255), (0.080, 0.345), (0.025, 0.390)], segs=12, center=(0.0, 0.0, 0.015))
        for sx in (-1.0, 1.0):
            wing = catmull_rom_chain([
                (sx * 0.08, 0.21, 0.0),
                (sx * 0.175, 0.29, 0.02),
                (sx * 0.20, 0.38, 0.05),
            ], 4)
            orn.add_tube(wing, [0.022, 0.016, 0.005], segs=7)
        jade.add_sphere(0.028, center=(0.0, 0.235, -0.11), segs_u=10, segs_v=8)

    if orn.triangle_count() > 0:
        head_node.add_prim(orn, gold_mat)
    if jade.triangle_count() > 0:
        head_node.add_prim(jade, jade_mat)


def _build_humanoid_common(
    root_name: str,
    target_height: float,
    robe_base: str,
    robe_trim: str,
    robe_gold: str,
    motif: str,
    hair_hex: str,
    eye_hex: str,
    face_style: str,
    skin_hex: str = "#F7E1CC",
    trim_hex: str | None = None,
    sleeve_flare: float = 0.145,
    shoulder_armor: bool = False,
    with_streamers: bool = False,
    streamer_hex: str = "#69E4D5",
    beard: bool = False,
    broad_shoulders: bool = False,
    weapon_kind: str = "none",
) -> SceneNode:
    root = SceneNode(root_name)
    body = SceneNode("Body")
    root.add_child(body)

    robe_tex = make_robe_tex(robe_base, robe_trim, robe_gold, motif=motif)
    face_tex = make_anime_face_tex(skin_hex=skin_hex, eye_hex=eye_hex, brow_hex=hair_hex if face_style != "elder" else "#D4D8DC", style=face_style)

    robe_mat = _mat(f"{root_name}_robe", robe_base, tex=robe_tex, roughness=0.72, double_sided=True)
    trim_mat = _mat(f"{root_name}_trim", trim_hex or robe_trim, roughness=0.58)
    gold_mat = _mat(f"{root_name}_gold", robe_gold, metallic=0.78, roughness=0.28, emissive_hex=robe_gold, emissive_strength=0.10)
    jade_mat = _mat(f"{root_name}_jade", "#64E8D6", roughness=0.22, emissive_hex="#40C8B8", emissive_strength=0.35)
    skin_mat = _mat(f"{root_name}_skin", skin_hex, roughness=0.68)
    face_mat = _mat(f"{root_name}_face", "#FFFFFF", tex=face_tex, roughness=0.64)
    hair_mat = _mat(f"{root_name}_hair", hair_hex, roughness=0.52)
    boot_mat = _mat(f"{root_name}_boot", "#1F262C", roughness=0.60)

    sx_mult = 1.18 if broad_shoulders else 1.0

    # Pleated flowing Hanfu lower skirt robe (y = 0.09..0.90)
    skirt = MeshBuilder()
    skirt.add_lathe(
        [(0.34, 0.08), (0.31, 0.24), (0.26, 0.48), (0.21, 0.72), (0.19, 0.90)],
        segs=24,
        fold_amp=0.065,
        fold_freq=7,
        ellipse_x=1.02 * sx_mult,
        ellipse_z=0.92,
        uv_front_neg_z=True,
    )
    # Upper robe torso (y = 0.88..1.35)
    skirt.add_lathe(
        [(0.185, 0.88), (0.205, 1.06), (0.235, 1.24), (0.185, 1.35), (0.082, 1.38)],
        segs=22,
        ellipse_x=1.05 * sx_mult,
        ellipse_z=0.80,
        uv_front_neg_z=True,
    )
    body.add_prim(skirt, robe_mat)

    # Cross-collar lapels (交领右衽) + layered waist sash + cloud boots
    trim = MeshBuilder()
    # Waist sash belt
    trim.add_lathe(
        [(0.205, 0.82), (0.218, 0.89), (0.208, 0.96)],
        segs=20,
        ellipse_x=1.06 * sx_mult,
        ellipse_z=0.84,
    )
    # Front hanging sash apron strip
    trim.add_box_beveled((0.12, 0.56, 0.032), (0.0, 0.56, -0.23), rot_deg=(7.0, 0.0, 0.0), bevel=0.006)
    # Cross collar bands seated flush along front chest surface (-Z)
    trim.add_tube(catmull_rom_chain([(-0.095, 1.36, -0.135), (-0.020, 1.24, -0.194), (0.068, 1.06, -0.172), (0.105, 0.92, -0.156)], 4), 0.019, segs=7)
    trim.add_tube(catmull_rom_chain([(0.095, 1.36, -0.135), (0.032, 1.25, -0.192), (-0.018, 1.18, -0.186)], 4), 0.018, segs=7)
    # Layered shoulder mantle/collar
    if shoulder_armor:
        armor_tex, armor_emi = make_armor_tex(robe_trim, robe_gold, streamer_hex)
        armor_mat = _mat(f"{root_name}_armor", "#FFFFFF", tex=armor_tex, emissive_tex=armor_emi, emissive_strength=0.45, metallic=0.65, roughness=0.35)
        pauld = MeshBuilder()
        for sx in (-1.0, 1.0):
            pauld.add_lathe(
                [(0.155, 0.0), (0.135, 0.07), (0.085, 0.13), (0.015, 0.15)],
                segs=12,
                center=(sx * 0.255 * sx_mult, 1.26, 0.0),
                rot_deg=(0.0, 0.0, -sx * 24.0),
                ellipse_x=1.2,
                ellipse_z=1.0,
            )
        body.add_prim(pauld, armor_mat)
    else:
        for sx in (-1.0, 1.0):
            trim.add_sphere(0.115 * sx_mult, center=(sx * 0.22 * sx_mult, 1.28, 0.0), scale=(1.15, 0.58, 0.92), segs_u=14, segs_v=10)
    body.add_prim(trim, trim_mat)

    # Gold waist clasp & pendant
    gold = MeshBuilder()
    gold.add_box_beveled((0.088, 0.088, 0.036), (0.0, 0.89, -0.195), bevel=0.010)
    gold.add_torus(0.038, 0.008, segs_u=14, segs_v=6, axis="z", center=(0.0, 0.72, -0.225))
    body.add_prim(gold, gold_mat)
    jade_p = MeshBuilder()
    jade_p.add_box_beveled((0.056, 0.086, 0.022), (0.0, 0.65, -0.235), bevel=0.008)
    jade_p.add_tube([(0.0, 0.60, -0.235), (0.0, 0.48, -0.25)], [0.012, 0.022], segs=6)
    body.add_prim(jade_p, jade_mat)

    # Neck
    neck = MeshBuilder()
    neck.add_lathe([(0.062, 1.33), (0.056, 1.44)], segs=12)
    body.add_prim(neck, skin_mat)

    # Legs + cloud boots (grounded firmly at Y = 0.0)
    for side, name in ((-1.0, "LegL"), (1.0, "LegR")):
        leg = SceneNode(name, translation=(side * 0.095, 0.56, 0.0))
        lm = MeshBuilder()
        lm.add_lathe([(0.062, -0.46), (0.072, -0.22), (0.082, 0.0)], segs=12)
        leg.add_prim(lm, trim_mat)
        bm = MeshBuilder()
        # Boot shaft + upturned cloud toe facing -Z
        bm.add_box_beveled((0.105, 0.105, 0.215), (0.0, -0.507, -0.042), bevel=0.020)
        bm.add_sphere(0.052, center=(0.0, -0.515, -0.145), scale=(0.95, 0.68, 1.15), segs_u=10, segs_v=8)
        leg.add_prim(bm, boot_mat)
        body.add_child(leg)

    # Head with sculpted anime features facing -Z
    head = SceneNode("Head", translation=(0.0, 1.545, 0.0))
    hm = MeshBuilder()
    hm.add_sculpted_head(rx=0.142, ry=0.158, rz=0.146)
    head.add_prim(hm, face_mat)
    # Subtle sculpted ears
    ears = MeshBuilder()
    for sx in (-1.0, 1.0):
        ears.add_sphere(0.028, center=(sx * 0.136, -0.01, 0.015), scale=(0.45, 1.0, 0.72), segs_u=8, segs_v=6)
    head.add_prim(ears, skin_mat)
    _build_styled_hair(head, hair_mat, gold_mat, jade_mat, style=face_style)

    if beard:
        bm = MeshBuilder()
        b_pts = catmull_rom_chain([
            (0.0, -0.11, -0.115),
            (0.0, -0.25, -0.125),
            (0.0, -0.44, -0.105),
            (0.0, -0.56, -0.085),
        ], 4)
        bm.add_tube(b_pts, [0.058, 0.050, 0.028, 0.008], segs=8)
        for sx in (-1.0, 1.0):
            mus = catmull_rom_chain([(sx * 0.015, -0.085, -0.135), (sx * 0.065, -0.105, -0.125), (sx * 0.095, -0.155, -0.11)], 3)
            bm.add_tube(mus, [0.016, 0.014, 0.005], segs=6)
        head.add_prim(bm, hair_mat)

    body.add_child(head)

    # Flowing curved back ponytail / hair drape
    ht = SceneNode("HairTail", translation=(0.0, 1.56, 0.13))
    htm = MeshBuilder()
    ht_pts = catmull_rom_chain([
        (0.0, 0.02, 0.0),
        (0.0, -0.20, 0.09),
        (0.0, -0.48, 0.15),
        (0.0, -0.78, 0.22),
    ], 5)
    htm.add_tube(ht_pts, [(0.11, 0.045), (0.125, 0.042), (0.095, 0.032), (0.025, 0.012)], segs=10)
    ht.add_prim(htm, hair_mat)
    # Ribbon tie at mid ponytail
    rib = MeshBuilder()
    rib.add_torus(0.055, 0.010, segs_u=14, segs_v=6, axis="y", center=(0.0, -0.08, 0.045))
    ht.add_prim(rib, jade_mat if face_style == "hero" else gold_mat)
    body.add_child(ht)

    # Arms with wide graceful Hanfu sleeves
    arm_l = SceneNode("ArmL", translation=(-0.275 * sx_mult, 1.25, 0.0))
    am_l = MeshBuilder()
    am_l.add_lathe(
        [(sleeve_flare, -0.42), (sleeve_flare * 0.92, -0.26), (0.085, -0.08), (0.072, 0.02)],
        segs=14,
        fold_amp=0.05,
        fold_freq=5,
        ellipse_x=0.88,
        ellipse_z=1.18,
    )
    arm_l.add_prim(am_l, robe_mat)
    hl = MeshBuilder()
    hl.add_sphere(0.042, center=(0.0, -0.43, -0.015), scale=(0.85, 1.15, 0.72), segs_u=10, segs_v=8)
    arm_l.add_prim(hl, skin_mat)
    body.add_child(arm_l)

    arm_r = SceneNode("ArmR", translation=(0.275 * sx_mult, 1.25, 0.0))
    am_r = MeshBuilder()
    am_r.add_lathe(
        [(sleeve_flare, -0.42), (sleeve_flare * 0.92, -0.26), (0.085, -0.08), (0.072, 0.02)],
        segs=14,
        fold_amp=0.05,
        fold_freq=5,
        ellipse_x=0.88,
        ellipse_z=1.18,
    )
    arm_r.add_prim(am_r, robe_mat)
    hr = MeshBuilder()
    hr.add_sphere(0.042, center=(0.0, -0.43, -0.015), scale=(0.85, 1.15, 0.72), segs_u=10, segs_v=8)
    arm_r.add_prim(hr, skin_mat)

    # Weapon socket for player hero (Godot attaches sword.glb here)
    ws = SceneNode("WeaponSocket", translation=(0.03, -0.44, -0.05))
    arm_r.add_child(ws)

    # Built-in NPC held props
    if weapon_kind == "whisk":
        # Horsetail whisk (拂尘) for Elder Xuanji
        handle = MeshBuilder()
        handle.add_lathe([(0.018, -0.08), (0.022, 0.14), (0.016, 0.34)], segs=10, center=(0.02, -0.40, -0.10), rot_deg=(-55.0, 0.0, 0.0))
        arm_r.add_prim(handle, gold_mat)
        brush = MeshBuilder()
        brush.add_tube(catmull_rom_chain([(0.02, -0.21, -0.37), (0.02, -0.13, -0.58), (0.02, -0.18, -0.78)], 4), [0.022, 0.075, 0.012], segs=10)
        arm_r.add_prim(brush, _mat("elder_whisk", "#F4F6F0", roughness=0.8))
    elif weapon_kind == "hammer":
        # Ornate rune forging hammer for Master Ouye (angled heroically over right side)
        hm_shaft = MeshBuilder()
        hm_shaft.add_lathe([(0.026, -0.18), (0.024, 0.72)], segs=10, center=(0.14, -0.36, -0.06), rot_deg=(-18.0, 0.0, -24.0))
        arm_r.add_prim(hm_shaft, _mat("ouye_shaft", "#4D2B1E", roughness=0.65))
        hm_head = MeshBuilder()
        hm_head.add_box_beveled((0.36, 0.20, 0.22), (0.40, 0.24, -0.26), rot_deg=(-18.0, 0.0, -24.0), bevel=0.028)
        arm_r.add_prim(hm_head, _mat("ouye_head", "#5C5858", metallic=0.82, roughness=0.35, emissive_hex="#FF7530", emissive_strength=0.45))
    elif weapon_kind == "gourd":
        # Glowing bronze-jade alchemy gourd for Alchemist Qinglian
        gd = MeshBuilder()
        gd.add_lathe([(0.01, 0.0), (0.095, 0.06), (0.085, 0.14), (0.036, 0.19), (0.062, 0.25), (0.028, 0.31), (0.018, 0.34)], segs=16, center=(0.02, -0.44, -0.18))
        arm_r.add_prim(gd, jade_mat)
        band = MeshBuilder()
        band.add_torus(0.040, 0.008, segs_u=14, segs_v=6, axis="y", center=(0.02, -0.25, -0.18))
        arm_r.add_prim(band, gold_mat)
    elif weapon_kind == "scroll":
        # Unrolled glowing scripture scroll for Librarian Qingwei
        paper = MeshBuilder()
        paper.add_box_beveled((0.40, 0.28, 0.018), (-0.10, -0.34, -0.24), rot_deg=(-25.0, 12.0, 0.0), bevel=0.003)
        arm_r.add_prim(paper, _mat("scroll_paper", "#FFF4CE", emissive_hex="#F0C860", emissive_strength=0.35, roughness=0.7))
        rollers = MeshBuilder()
        for sx in (-0.21, 0.21):
            rollers.add_lathe([(0.022, -0.17), (0.022, 0.17)], segs=10, center=(-0.10 + sx, -0.34, -0.24), rot_deg=(-25.0, 12.0, 0.0))
        arm_r.add_prim(rollers, jade_mat)
    elif weapon_kind == "armillary":
        # Spinning golden celestial armillary staff for Envoy Tianshu
        st = MeshBuilder()
        st.add_lathe([(0.022, -0.58), (0.022, 0.72)], segs=10, center=(0.03, -0.35, -0.14), rot_deg=(-12.0, 0.0, 0.0))
        st.add_torus(0.14, 0.012, segs_u=20, segs_v=6, axis="z", center=(0.03, 0.44, -0.28))
        st.add_torus(0.12, 0.010, segs_u=20, segs_v=6, axis="y", center=(0.03, 0.44, -0.28), rot_deg=(28.0, 0.0, 20.0))
        arm_r.add_prim(st, gold_mat)
        orb = MeshBuilder()
        orb.add_sphere(0.048, center=(0.03, 0.44, -0.28), segs_u=12, segs_v=8)
        arm_r.add_prim(orb, _mat("envoy_orb", "#9CF8FF", emissive_hex="#5CE8FF", emissive_strength=1.4))

    body.add_child(arm_r)

    # Flowing arched silk streamers (飘带 / 仙女披帛)
    if with_streamers:
        st_node = SceneNode("Streamers", translation=(0.0, 1.24, 0.0))
        st_mat = _mat(f"{root_name}_streamer", streamer_hex, emissive_hex=streamer_hex, emissive_strength=0.22, roughness=0.45, double_sided=True)
        sm = MeshBuilder()
        for sx in (-1.0, 1.0):
            pts = catmull_rom_chain([
                (sx * 0.16, 0.04, 0.06),
                (sx * 0.40, 0.16, 0.16),
                (sx * 0.46, -0.18, 0.24),
                (sx * 0.34, -0.58, 0.34),
                (sx * 0.26, -0.92, 0.44),
            ], 6)
            sm.add_tube(pts, [(0.048, 0.010), (0.058, 0.010), (0.052, 0.008), (0.038, 0.008), (0.012, 0.006)], segs=8)
        # Overhead celestial shawl arch for fairy
        if face_style == "fairy":
            arch = catmull_rom_chain([
                (-0.36, 0.08, 0.12),
                (-0.22, 0.40, 0.24),
                (0.0, 0.48, 0.27),
                (0.22, 0.40, 0.24),
                (0.36, 0.08, 0.12),
            ], 5)
            sm.add_tube(arch, (0.048, 0.012), segs=8)
        st_node.add_prim(sm, st_mat)
        body.add_child(st_node)

    # Scale whole root cleanly if target height differs from ~1.82m canonical build
    canonical_h = 1.86
    s_fit = target_height / canonical_h
    root.scale = (s_fit, s_fit, s_fit)
    return root


def build_sword_model() -> SceneNode:
    """Build 云鸣青锋 flying sword (pommel at Y=0.0, grip center Y=0.14, tip Y=1.25)."""
    root = SceneNode("SwordRoot")
    blade_tex, blade_emi = make_blade_tex("#8CF2E6", "#E8FFFC")
    blade_mat = _mat("sword_blade", "#FFFFFF", tex=blade_tex, emissive_tex=blade_emi, emissive_strength=0.65, metallic=0.62, roughness=0.22)
    gold_mat = _mat("sword_gold", "#E8BE52", metallic=0.85, roughness=0.24, emissive_hex="#D9A83C", emissive_strength=0.18)
    grip_mat = _mat("sword_grip", "#1E3A42", roughness=0.65)
    tassel_mat = _mat("sword_tassel", "#5AE8D6", emissive_hex="#3ED0BE", emissive_strength=0.35, roughness=0.5)

    # Lotus-bud pommel (starts at y = 0.01 -> bottom at y = 0.0)
    pom = MeshBuilder()
    pom.add_lathe([(0.010, 0.0), (0.042, 0.035), (0.032, 0.068), (0.022, 0.082)], segs=12)
    # Winged cloud-scroll crossguard (y = 0.24..0.31)
    pom.add_box_beveled((0.24, 0.048, 0.068), (0.0, 0.272, 0.0), bevel=0.012)
    for sx in (-1.0, 1.0):
        wing = catmull_rom_chain([
            (sx * 0.10, 0.268, 0.0),
            (sx * 0.175, 0.295, 0.0),
            (sx * 0.205, 0.345, 0.0),
        ], 4)
        pom.add_tube(wing, [0.026, 0.020, 0.008], segs=8)
    root.add_prim(pom, gold_mat)

    # Braided grip (y = 0.08..0.26)
    grip = MeshBuilder()
    grip.add_lathe([(0.024, 0.08), (0.027, 0.17), (0.024, 0.26)], segs=12, fold_amp=0.08, fold_freq=6)
    root.add_prim(grip, grip_mat)

    # Beveled diamond-section jade-steel blade (y = 0.29..1.25)
    bl = MeshBuilder()
    bl.add_blade(length=0.96, width=0.105, thickness=0.030, taper_start=0.72, y_base=0.29)
    root.add_prim(bl, blade_mat)

    # Swaying jade tassel near pommel
    tas = MeshBuilder()
    t_pts = catmull_rom_chain([(0.0, 0.02, 0.0), (0.03, -0.02, 0.04), (0.05, -0.06, 0.08)], 3)
    tas.add_tube(t_pts, [0.012, 0.022, 0.006], segs=8)
    # Wait: keep tassel above Y=0 so pommel rests at Y=0.0! Lift tassel to attach along upper side of pommel
    tas = MeshBuilder()
    t_pts = catmull_rom_chain([(0.036, 0.05, 0.0), (0.075, 0.03, 0.02), (0.105, 0.012, 0.03)], 3)
    tas.add_tube(t_pts, [0.010, 0.020, 0.006], segs=8)
    root.add_prim(tas, tassel_mat)
    return root


def generate_all(base_dir: str) -> List[dict]:
    results = []
    specs = [
        (
            "player/hero.glb",
            _build_humanoid_common(
                "HeroRoot", 1.78,
                robe_base="#F2F6F2", robe_trim="#247C7A", robe_gold="#E5BC50",
                motif="cloud", hair_hex="#182028", eye_hex="#268B88", face_style="hero",
                sleeve_flare=0.145, with_streamers=True, streamer_hex="#6AE8D8",
            ),
            True,
        ),
        ("player/sword.glb", build_sword_model(), False),
        (
            "npcs/elder_xuanji.glb",
            _build_humanoid_common(
                "ElderXuanji", 1.82,
                robe_base="#DCECE8", robe_trim="#276F6C", robe_gold="#D9AE4A",
                motif="crane", hair_hex="#E2E6EC", eye_hex="#3E7C86", face_style="elder",
                skin_hex="#F0D4BC", sleeve_flare=0.165, beard=True, weapon_kind="whisk",
            ),
            True,
        ),
        (
            "npcs/master_ouye.glb",
            _build_humanoid_common(
                "MasterOuye", 1.84,
                robe_base="#5A2820", robe_trim="#8E3422", robe_gold="#D49A3E",
                motif="forge", hair_hex="#241E1C", eye_hex="#D67C2C", face_style="smith",
                skin_hex="#E5B996", sleeve_flare=0.105, shoulder_armor=True,
                broad_shoulders=True, streamer_hex="#FF7C36", weapon_kind="hammer",
            ),
            True,
        ),
        (
            "npcs/alchemist_qinglian.glb",
            _build_humanoid_common(
                "AlchemistQinglian", 1.74,
                robe_base="#E6F5EC", robe_trim="#389872", robe_gold="#E2BA58",
                motif="lotus", hair_hex="#1E2832", eye_hex="#2C9C74", face_style="fairy",
                skin_hex="#FBE6D6", sleeve_flare=0.155, with_streamers=True,
                streamer_hex="#8CF2B8", weapon_kind="gourd",
            ),
            True,
        ),
        (
            "npcs/librarian_zangjing.glb",
            _build_humanoid_common(
                "LibrarianZangjing", 1.78,
                robe_base="#EAEFF4", robe_trim="#2A5882", robe_gold="#CCA850",
                motif="ink_wash", hair_hex="#222630", eye_hex="#2B5B8F", face_style="scholar",
                skin_hex="#F2DAC6", sleeve_flare=0.170, weapon_kind="scroll",
            ),
            True,
        ),
        (
            "npcs/envoy_tianshu.glb",
            _build_humanoid_common(
                "EnvoyTianshu", 1.80,
                robe_base="#F5F0E2", robe_trim="#B88E2A", robe_gold="#F0C84C",
                motif="constellation", hair_hex="#201C26", eye_hex="#C89428", face_style="envoy",
                skin_hex="#F5DFC8", sleeve_flare=0.150, shoulder_armor=True,
                with_streamers=True, streamer_hex="#F6D878", weapon_kind="armillary",
            ),
            True,
        ),
    ]
    for rel, root, anim in specs:
        out = os.path.join(base_dir, rel)
        info = SceneBuilder(root, add_idle_anim=anim, anim_node_name="Body").export_glb(out)
        results.append(info)
    return results
