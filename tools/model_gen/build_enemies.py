"""Build all 8 regular Xianxia enemy GLB models.

All enemies face -Z, bottom sits at Y = 0.0, with Body + optional Halo/ArmL/ArmR pivots.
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
from .textures import make_armor_tex, make_blade_tex, make_fur_tex, make_scale_tex


def _mat(
    name: str,
    hex_col: str,
    tex: bytes | None = None,
    emissive_hex: str | None = None,
    emissive_strength: float = 0.0,
    emissive_tex: bytes | None = None,
    metallic: float = 0.0,
    roughness: float = 0.68,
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


def _build_ink_wraith() -> SceneNode:
    root = SceneNode("InkWraith")
    body = SceneNode("Body")
    root.add_child(body)
    ink_mat = _mat("wraith_ink", "#182028", roughness=0.78, double_sided=True)
    mist_mat = _mat("wraith_mist", "#24303E", emissive_hex="#3E5C7C", emissive_strength=0.18, roughness=0.58)
    mask_mat = _mat("wraith_mask", "#E2DFD4", roughness=0.45)
    eye_mat = _mat("wraith_eye", "#FFB84A", emissive_hex="#FF8C2A", emissive_strength=1.8)

    # Tattered ink shroud torso
    robe = MeshBuilder()
    robe.add_lathe(
        [(0.44, 0.08), (0.36, 0.40), (0.28, 0.85), (0.32, 1.25), (0.20, 1.48)],
        segs=18, fold_amp=0.18, fold_freq=7,
    )
    # Swirling ink tendrils around base
    for i in range(5):
        a = i * math.tau / 5.0
        pts = catmull_rom_chain([
            (math.cos(a) * 0.25, 0.45, math.sin(a) * 0.25),
            (math.cos(a + 0.5) * 0.48, 0.22, math.sin(a + 0.5) * 0.48),
            (math.cos(a + 1.0) * 0.42, 0.02, math.sin(a + 1.0) * 0.42),
        ], 4)
        robe.add_tube(pts, [0.075, 0.055, 0.014], segs=7)
    body.add_prim(robe, ink_mat)

    # Hooded jagged mask facing -Z
    hood = MeshBuilder()
    hood.add_lathe([(0.24, 1.40), (0.28, 1.62), (0.18, 1.86), (0.04, 1.98)], segs=12, fold_amp=0.10, fold_freq=4)
    body.add_prim(hood, mist_mat)
    mask = MeshBuilder()
    mask.add_box_beveled((0.26, 0.30, 0.12), (0.0, 1.62, -0.22), bevel=0.025)
    mask.add_blade(0.22, 0.08, 0.04, y_base=1.72, center=(0.0, 0.0, -0.22), rot_deg=(-12.0, 0.0, 0.0))
    body.add_prim(mask, mask_mat)
    eyes = MeshBuilder()
    for sx in (-1.0, 1.0):
        eyes.add_box_beveled((0.072, 0.036, 0.032), (sx * 0.068, 1.64, -0.28), rot_deg=(0.0, 0.0, sx * 16.0))
    body.add_prim(eyes, eye_mat)

    # Sweeping clawed sleeves
    for sx, nm in ((-1.0, "ArmL"), (1.0, "ArmR")):
        arm = SceneNode(nm, translation=(sx * 0.32, 1.24, -0.02))
        am = MeshBuilder()
        pts = catmull_rom_chain([(0.0, 0.0, 0.0), (sx * 0.22, -0.15, -0.18), (sx * 0.18, -0.28, -0.44)], 4)
        am.add_tube(pts, [0.10, 0.14, 0.045], segs=8)
        arm.add_prim(am, ink_mat)
        cl = MeshBuilder()
        for ci in (-1, 0, 1):
            cl.add_blade(0.20, 0.032, 0.02, y_base=0.0, center=(sx * 0.18 + ci * 0.035, -0.28, -0.46), rot_deg=(-85.0, 0.0, ci * 12.0))
        arm.add_prim(cl, eye_mat)
        body.add_child(arm)

    return _fit_height(root, 2.00)


def _build_spirit_wolf() -> SceneNode:
    root = SceneNode("SpiritWolf")
    body = SceneNode("Body")
    root.add_child(body)
    fur_tex = make_fur_tex("#286E74", "#98FAF0")
    fur_mat = _mat("wolf_fur", "#FFFFFF", tex=fur_tex, roughness=0.68)
    dark_mat = _mat("wolf_dark", "#1C353C", roughness=0.62)
    glow_mat = _mat("wolf_glow", "#42D8C8", emissive_hex="#26B8A8", emissive_strength=0.72)

    # Muscular torso aligned along Z (head facing -Z, tail toward +Z)
    torso = MeshBuilder()
    sp = catmull_rom_chain([(0.0, 0.72, 0.62), (0.0, 0.78, 0.20), (0.0, 0.80, -0.24), (0.0, 0.88, -0.56)], 5)
    torso.add_tube(sp, [(0.16, 0.18), (0.20, 0.23), (0.24, 0.26), (0.22, 0.24)], segs=12, fin_height=0.05)
    # Layered shoulder ruff mane
    for a_deg in (-55, -25, 0, 25, 55):
        a = math.radians(a_deg)
        ruff_pts = catmull_rom_chain([
            (math.sin(a) * 0.18, 0.94, -0.35),
            (math.sin(a) * 0.30, 0.98, -0.10),
            (math.sin(a) * 0.26, 0.90, 0.14),
        ], 3)
        torso.add_tube(ruff_pts, [0.08, 0.095, 0.02], segs=7)
    body.add_prim(torso, fur_mat)

    # Sculpted wolf head facing -Z
    head = MeshBuilder()
    head.add_sphere(0.21, center=(0.0, 1.00, -0.68), scale=(0.94, 0.86, 1.15), segs_u=14, segs_v=10)
    # Angular muzzle snout
    head.add_lathe([(0.125, 0.0), (0.090, 0.18), (0.048, 0.34)], segs=8, center=(0.0, 0.95, -0.82), rot_deg=(-90.0, 0.0, 0.0), ellipse_x=1.0, ellipse_z=0.78)
    # Pointed wolf ears
    for sx in (-1.0, 1.0):
        head.add_lathe([(0.068, 0.0), (0.042, 0.16), (0.008, 0.28)], segs=6, center=(sx * 0.135, 1.14, -0.62), rot_deg=(-8.0, 0.0, -sx * 18.0))
    body.add_prim(head, fur_mat)

    # Glowing cyan eyes, forehead rune, & tail tip flames
    glow = MeshBuilder()
    for sx in (-1.0, 1.0):
        glow.add_box_beveled((0.056, 0.026, 0.03), (sx * 0.10, 1.04, -0.86), rot_deg=(0.0, -sx * 24.0, sx * 14.0))
    glow.add_blade(0.18, 0.065, 0.03, y_base=1.10, center=(0.0, 0.0, -0.84), rot_deg=(-22.0, 0.0, 0.0))
    body.add_prim(glow, glow_mat)

    # 4 articulated clawed legs grounded at Y=0
    legs = MeshBuilder()
    for sx in (-1.0, 1.0):
        # Front legs
        f_pts = catmull_rom_chain([(sx * 0.18, 0.72, -0.34), (sx * 0.19, 0.38, -0.30), (sx * 0.19, 0.08, -0.38)], 3)
        legs.add_tube(f_pts, [0.082, 0.056, 0.046], segs=8)
        legs.add_box_beveled((0.10, 0.08, 0.16), (sx * 0.19, 0.04, -0.44), bevel=0.02)
        # Rear legs
        r_pts = catmull_rom_chain([(sx * 0.18, 0.68, 0.44), (sx * 0.20, 0.42, 0.60), (sx * 0.18, 0.08, 0.46)], 3)
        legs.add_tube(r_pts, [0.092, 0.062, 0.046], segs=8)
        legs.add_box_beveled((0.10, 0.08, 0.16), (sx * 0.18, 0.04, 0.40), bevel=0.02)
    body.add_prim(legs, dark_mat)

    # Multi-tuft sweeping spirit flame tail
    tail = MeshBuilder()
    t_pts = catmull_rom_chain([(0.0, 0.72, 0.62), (0.0, 0.90, 0.96), (0.0, 1.24, 1.15), (0.0, 1.40, 1.05)], 4)
    tail.add_tube(t_pts, [0.075, 0.14, 0.11, 0.025], segs=9)
    body.add_prim(tail, glow_mat)
    return _fit_height(root, 1.40)


def _build_armored_construct(
    name: str,
    target_h: float,
    metal_hex: str,
    trim_hex: str,
    glow_hex: str,
    weapon: str = "halberd",
    with_halo_drums: bool = False,
    with_floating_blades: bool = False,
    horns: bool = True,
) -> SceneNode:
    root = SceneNode(name)
    body = SceneNode("Body")
    root.add_child(body)
    ar_tex, ar_emi = make_armor_tex(metal_hex, trim_hex, glow_hex)
    armor_mat = _mat(f"{name}_armor", "#FFFFFF", tex=ar_tex, emissive_tex=ar_emi, emissive_strength=0.55, metallic=0.72, roughness=0.34)
    trim_mat = _mat(f"{name}_trim", trim_hex, metallic=0.78, roughness=0.28)
    glow_mat = _mat(f"{name}_glow", glow_hex, emissive_hex=glow_hex, emissive_strength=1.65)
    dark_mat = _mat(f"{name}_dark", "#242830", roughness=0.6)

    # Broad armored torso + waist + tassets
    torso = MeshBuilder()
    torso.add_lathe([(0.34, 0.85), (0.28, 1.08), (0.48, 1.62), (0.36, 1.88)], segs=12, ellipse_x=1.18, ellipse_z=0.78)
    # Waist armor plates (战裙)
    for k in range(6):
        a = k * math.tau / 6.0
        torso.add_box_beveled((0.26, 0.44, 0.07), (math.cos(a) * 0.34, 0.72, math.sin(a) * 0.28), rot_deg=(0.0, -math.degrees(a) + 90.0, 0.0), bevel=0.015)
    body.add_prim(torso, armor_mat)

    # Core chest gem & eyes
    glow = MeshBuilder()
    glow.add_sphere(0.14, center=(0.0, 1.48, -0.34), scale=(1.0, 1.15, 0.55), segs_u=12, segs_v=8)
    body.add_prim(glow, glow_mat)

    # Armored legs grounded at Y = 0
    legs = MeshBuilder()
    for sx in (-1.0, 1.0):
        legs.add_lathe([(0.14, 0.0), (0.16, 0.42), (0.19, 0.86)], segs=10, center=(sx * 0.23, 0.0, 0.0))
        legs.add_box_beveled((0.26, 0.14, 0.36), (sx * 0.23, 0.07, -0.06), bevel=0.025)
    body.add_prim(legs, armor_mat)

    # War helm & horns facing -Z
    helm = MeshBuilder()
    helm.add_lathe([(0.20, 1.86), (0.22, 2.08), (0.15, 2.26), (0.04, 2.34)], segs=10)
    body.add_prim(helm, trim_mat)
    eyes = MeshBuilder()
    for sx in (-1.0, 1.0):
        eyes.add_box_beveled((0.085, 0.032, 0.032), (sx * 0.078, 2.06, -0.21))
    body.add_prim(eyes, glow_mat)
    if horns:
        hr = MeshBuilder()
        for sx in (-1.0, 1.0):
            pts = catmull_rom_chain([(sx * 0.16, 2.15, 0.0), (sx * 0.34, 2.34, 0.06), (sx * 0.42, 2.55, -0.04)], 3)
            hr.add_tube(pts, [0.055, 0.038, 0.010], segs=7)
        body.add_prim(hr, trim_mat)

    # Pauldrons & arms
    for sx, nm in ((-1.0, "ArmL"), (1.0, "ArmR")):
        arm = SceneNode(nm, translation=(sx * 0.56, 1.66, 0.0))
        am = MeshBuilder()
        am.add_sphere(0.22, center=(0.0, 0.04, 0.0), scale=(1.15, 0.85, 1.0), segs_u=12, segs_v=8)
        am.add_lathe([(0.14, -0.78), (0.12, -0.40), (0.16, 0.0)], segs=10, center=(sx * 0.06, 0.0, 0.0))
        arm.add_prim(am, armor_mat)
        fist = MeshBuilder()
        fist.add_box_beveled((0.20, 0.22, 0.22), (sx * 0.06, -0.82, -0.04), bevel=0.03)
        arm.add_prim(fist, glow_mat if weapon == "fists" else dark_mat)
        if nm == "ArmR" and weapon in ("halberd", "greatsword"):
            wp = MeshBuilder()
            if weapon == "halberd":
                wp.add_lathe([(0.035, -1.2), (0.035, 1.45)], segs=8, center=(0.08, -0.60, -0.35), rot_deg=(-28.0, 0.0, 0.0))
                wp.add_blade(0.75, 0.26, 0.06, y_base=1.10, center=(0.08, -0.60, -0.35), rot_deg=(-28.0, 0.0, 0.0))
            else:
                b_tex, b_emi = make_blade_tex(metal_hex, glow_hex)
                bl_mat = _mat(f"{name}_blade", "#FFFFFF", tex=b_tex, emissive_tex=b_emi, emissive_strength=0.75, metallic=0.7)
                wp.add_blade(1.75, 0.28, 0.08, y_base=0.0, center=(0.06, -0.62, -0.38), rot_deg=(-45.0, 0.0, 0.0))
                arm.add_prim(wp, bl_mat)
                wp = MeshBuilder()
            if wp.triangle_count() > 0:
                arm.add_prim(wp, trim_mat)
        body.add_child(arm)

    # Rotating rear Halo (thunder drums / floating broken swords)
    if with_halo_drums or with_floating_blades:
        halo = SceneNode("Halo", translation=(0.0, 1.62, 0.42))
        hm = MeshBuilder()
        hm.add_torus(0.78, 0.038, segs_u=24, segs_v=8, axis="z")
        halo.add_prim(hm, trim_mat)
        hg = MeshBuilder()
        if with_halo_drums:
            for k in range(5):
                a = k * math.tau / 5.0 + math.pi * 0.5
                hg.add_lathe([(0.12, -0.07), (0.14, 0.0), (0.12, 0.07)], segs=10, center=(math.cos(a) * 0.78, math.sin(a) * 0.78, 0.0), rot_deg=(90.0, 0.0, 0.0))
        elif with_floating_blades:
            for k in range(4):
                a = k * math.tau / 4.0 + math.pi * 0.25
                hg.add_blade(0.68, 0.11, 0.03, y_base=-0.15, center=(math.cos(a) * 0.72, math.sin(a) * 0.72, 0.0), rot_deg=(0.0, 0.0, math.degrees(a) - 90.0))
        halo.add_prim(hg, glow_mat)
        body.add_child(halo)

    return _fit_height(root, target_h)


def _build_bamboo_mantis() -> SceneNode:
    root = SceneNode("BambooMantis")
    body = SceneNode("Body")
    root.add_child(body)
    jade_mat = _mat("mantis_jade", "#2B8A5C", roughness=0.38, metallic=0.18)
    leaf_mat = _mat("mantis_leaf", "#76D888", emissive_hex="#40B868", emissive_strength=0.25, roughness=0.45, double_sided=True)
    eye_mat = _mat("mantis_eye", "#FFD24A", emissive_hex="#FFAA22", emissive_strength=1.5)

    # Segmented slender thorax & abdomen
    ab = MeshBuilder()
    sp = catmull_rom_chain([(0.0, 0.62, 0.78), (0.0, 0.72, 0.28), (0.0, 1.15, -0.10), (0.0, 1.56, -0.26)], 5)
    ab.add_tube(sp, [(0.10, 0.10), (0.24, 0.18), (0.11, 0.11), (0.09, 0.10)], segs=10)
    # Triangular mantis head facing -Z
    ab.add_box_beveled((0.28, 0.20, 0.22), (0.0, 1.66, -0.34), rot_deg=(18.0, 0.0, 0.0), bevel=0.04)
    # 4 slender walking legs
    for sx in (-1.0, 1.0):
        for zi, z0 in ((0, -0.02), (1, 0.26)):
            lp = catmull_rom_chain([(sx * 0.12, 0.72, z0), (sx * 0.48, 0.56, z0 + 0.08), (sx * 0.62, 0.0, z0 + 0.22)], 3)
            ab.add_tube(lp, [0.036, 0.026, 0.014], segs=6)
    body.add_prim(ab, jade_mat)

    eyes = MeshBuilder()
    for sx in (-1.0, 1.0):
        eyes.add_sphere(0.068, center=(sx * 0.145, 1.70, -0.40), segs_u=10, segs_v=8)
    body.add_prim(eyes, eye_mat)

    # Sweeping curved emerald scythe forelegs
    for sx, nm in ((-1.0, "ArmL"), (1.0, "ArmR")):
        arm = SceneNode(nm, translation=(sx * 0.16, 1.38, -0.18))
        sc = MeshBuilder()
        arm_pts = catmull_rom_chain([(0.0, 0.0, 0.0), (sx * 0.24, -0.12, -0.28), (sx * 0.34, -0.42, -0.32)], 3)
        sc.add_tube(arm_pts, [0.048, 0.042, 0.032], segs=7)
        arm.add_prim(sc, jade_mat)
        bl = MeshBuilder()
        bl.add_blade(0.95, 0.18, 0.035, taper_start=0.55, y_base=0.0, center=(sx * 0.34, -0.42, -0.34), rot_deg=(-118.0, sx * 12.0, 0.0), curved_x=-sx * 0.16)
        arm.add_prim(bl, leaf_mat)
        body.add_child(arm)

    # Fluttering leaf-veined wings
    wings = MeshBuilder()
    for sx in (-1.0, 1.0):
        wings.add_lotus_petal(0.92, 0.34, curl=0.18, thickness=0.02, center=(sx * 0.10, 1.12, 0.02), rot_deg=(-42.0, sx * 18.0, -sx * 32.0))
    body.add_prim(wings, leaf_mat)
    return _fit_height(root, 1.80)


def _build_blood_fiend() -> SceneNode:
    root = SceneNode("BloodFiend")
    body = SceneNode("Body")
    root.add_child(body)
    robe_mat = _mat("fiend_robe", "#4A1220", roughness=0.72, double_sided=True)
    bone_mat = _mat("fiend_bone", "#DED6CC", roughness=0.55)
    glow_mat = _mat("fiend_glow", "#FF3B56", emissive_hex="#FF1E42", emissive_strength=1.7)

    shroud = MeshBuilder()
    shroud.add_lathe([(0.46, 0.08), (0.34, 0.55), (0.28, 1.05), (0.36, 1.42), (0.18, 1.66)], segs=18, fold_amp=0.20, fold_freq=7)
    body.add_prim(shroud, robe_mat)
    # Bone horn crown & ribs
    bone = MeshBuilder()
    bone.add_sphere(0.18, center=(0.0, 1.66, -0.05), scale=(0.92, 1.08, 0.95), segs_u=12, segs_v=10)
    for sx in (-1.0, 1.0):
        hp = catmull_rom_chain([(sx * 0.12, 1.78, -0.02), (sx * 0.28, 2.02, 0.06), (sx * 0.16, 2.24, 0.04)], 4)
        bone.add_tube(hp, [0.045, 0.030, 0.008], segs=7)
    body.add_prim(bone, bone_mat)

    eyes = MeshBuilder()
    for sx in (-1.0, 1.0):
        eyes.add_box_beveled((0.065, 0.032, 0.025), (sx * 0.068, 1.67, -0.22), rot_deg=(0.0, 0.0, sx * 18.0))
    body.add_prim(eyes, glow_mat)

    for sx, nm in ((-1.0, "ArmL"), (1.0, "ArmR")):
        arm = SceneNode(nm, translation=(sx * 0.34, 1.32, 0.0))
        am = MeshBuilder()
        am.add_tube(catmull_rom_chain([(0.0, 0.0, 0.0), (sx * 0.22, -0.20, -0.24), (sx * 0.20, -0.32, -0.52)], 3), [0.085, 0.10, 0.04], segs=7)
        arm.add_prim(am, robe_mat)
        cl = MeshBuilder()
        for ci in (-1, 0, 1):
            cl.add_blade(0.32, 0.042, 0.02, y_base=0.0, center=(sx * 0.20 + ci * 0.042, -0.32, -0.54), rot_deg=(-90.0, 0.0, ci * 14.0))
        arm.add_prim(cl, glow_mat)
        body.add_child(arm)
    return _fit_height(root, 2.00)


def _build_frost_wraith() -> SceneNode:
    root = SceneNode("FrostWraith")
    body = SceneNode("Body")
    root.add_child(body)
    ice_robe = _mat("frost_robe", "#D8F2FC", emissive_hex="#68B8E8", emissive_strength=0.22, roughness=0.45, double_sided=True)
    ice_mat = _mat("frost_crystal", "#7CE0FF", emissive_hex="#40B8FF", emissive_strength=1.15, metallic=0.25, roughness=0.18)

    robe = MeshBuilder()
    robe.add_lathe([(0.44, 0.10), (0.34, 0.50), (0.24, 1.05), (0.28, 1.40), (0.16, 1.62)], segs=18, fold_amp=0.12, fold_freq=8)
    body.add_prim(robe, ice_robe)

    # Crystalline ice crown & head
    head = MeshBuilder()
    head.add_sphere(0.165, center=(0.0, 1.66, 0.0), segs_u=14, segs_v=10)
    body.add_prim(head, ice_robe)
    crown = MeshBuilder()
    for i in range(5):
        a = (i - 2) * 0.42
        crown.add_blade(0.34 - abs(i - 2) * 0.05, 0.08, 0.035, y_base=1.78, center=(math.sin(a) * 0.15, 0.0, -math.cos(a) * 0.08), rot_deg=(0.0, 0.0, -math.degrees(a) * 0.6))
    for sx in (-1.0, 1.0):
        crown.add_box_beveled((0.06, 0.025, 0.025), (sx * 0.062, 1.67, -0.16))
    body.add_prim(crown, ice_mat)

    halo = SceneNode("Halo", translation=(0.0, 1.25, 0.15))
    hm = MeshBuilder()
    for k in range(6):
        a = k * math.tau / 6.0
        hm.add_blade(0.42, 0.12, 0.05, y_base=-0.21, center=(math.cos(a) * 0.68, math.sin(a) * 0.68, 0.0), rot_deg=(0.0, 0.0, math.degrees(a) - 90.0))
    halo.add_prim(hm, ice_mat)
    body.add_child(halo)
    return _fit_height(root, 2.00)


def generate_all(base_dir: str) -> List[dict]:
    results = []
    specs = [
        ("enemies/ink_wraith.glb", _build_ink_wraith()),
        ("enemies/spirit_wolf.glb", _build_spirit_wolf()),
        ("enemies/thunder_guardian.glb", _build_armored_construct("ThunderGuardian", 2.50, "#464C62", "#C9A246", "#B688FF", weapon="halberd", with_halo_drums=True)),
        ("enemies/bamboo_mantis.glb", _build_bamboo_mantis()),
        ("enemies/sword_puppet.glb", _build_armored_construct("SwordPuppet", 2.10, "#5C4B3B", "#B88446", "#FF9A44", weapon="greatsword", with_floating_blades=True)),
        ("enemies/magma_imp.glb", _build_armored_construct("MagmaImp", 1.90, "#2E2422", "#6A281A", "#FF6820", weapon="fists", horns=True)),
        ("enemies/blood_fiend.glb", _build_blood_fiend()),
        ("enemies/frost_wraith.glb", _build_frost_wraith()),
    ]
    for rel, root in specs:
        out = os.path.join(base_dir, rel)
        results.append(SceneBuilder(root, add_idle_anim=True, anim_node_name="Body").export_glb(out))
    return results
