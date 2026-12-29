"""Spec-compliant glTF 2.0 binary (.glb) builder and parametric 3D modeling library.

Uses only Python 3 standard library. Outputs valid glTF 2.0 .glb files with:
- Embedded PNG textures via bufferViews
- Exact POSITION min/max bounds
- 4-byte aligned bufferViews, 0x20-padded JSON chunk, 0x00-padded BIN chunk
- Optional glTF Idle breathing animation
- Guaranteed outward CCW triangle winding on parametric primitives
"""

from __future__ import annotations

import json
import math
import os
import struct
from dataclasses import dataclass, field
from typing import List, Optional, Sequence, Tuple

Vec3 = Tuple[float, float, float]
Vec2 = Tuple[float, float]
Quat = Tuple[float, float, float, float]
RGBA = Tuple[float, float, float, float]
RGB = Tuple[float, float, float]


# ---------------------------------------------------------------------------
# Vector & matrix helpers
# ---------------------------------------------------------------------------

def v_add(a: Vec3, b: Vec3) -> Vec3:
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def v_sub(a: Vec3, b: Vec3) -> Vec3:
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def vec_scale(a: Vec3, s: float) -> Vec3:
    return (a[0] * s, a[1] * s, a[2] * s)


def v_dot(a: Vec3, b: Vec3) -> float:
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def v_cross(a: Vec3, b: Vec3) -> Vec3:
    return (
        a[1] * b[2] - a[2] * b[1],
        a[2] * b[0] - a[0] * b[2],
        a[0] * b[1] - a[1] * b[0],
    )


def v_len(a: Vec3) -> float:
    return math.sqrt(a[0] * a[0] + a[1] * a[1] + a[2] * a[2])


def v_norm(a: Vec3, fallback: Vec3 = (0.0, 1.0, 0.0)) -> Vec3:
    l = v_len(a)
    if l < 1e-8:
        return fallback
    return (a[0] / l, a[1] / l, a[2] / l)


def v_lerp(a: Vec3, b: Vec3, t: float) -> Vec3:
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


def euler_xyz_to_mat3(rot_deg: Vec3) -> Tuple[Vec3, Vec3, Vec3]:
    """Return 3x3 rotation matrix rows for Euler XYZ degrees (Rz * Ry * Rx)."""
    rx, ry, rz = math.radians(rot_deg[0]), math.radians(rot_deg[1]), math.radians(rot_deg[2])
    cx, sx = math.cos(rx), math.sin(rx)
    cy, sy = math.cos(ry), math.sin(ry)
    cz, sz = math.cos(rz), math.sin(rz)
    # Ry * Rx * ... standard Godot/glTF order: apply X, then Y, then Z
    # R = Rz @ Ry @ Rx
    r00 = cz * cy
    r01 = cz * sy * sx - sz * cx
    r02 = cz * sy * cx + sz * sx
    r10 = sz * cy
    r11 = sz * sy * sx + cz * cx
    r12 = sz * sy * cx - cz * sx
    r20 = -sy
    r21 = cy * sx
    r22 = cy * cx
    return ((r00, r01, r02), (r10, r11, r12), (r20, r21, r22))


def mat3_mul_v(m: Tuple[Vec3, Vec3, Vec3], v: Vec3) -> Vec3:
    return (
        m[0][0] * v[0] + m[0][1] * v[1] + m[0][2] * v[2],
        m[1][0] * v[0] + m[1][1] * v[1] + m[1][2] * v[2],
        m[2][0] * v[0] + m[2][1] * v[1] + m[2][2] * v[2],
    )


def euler_xyz_to_quat(rot_deg: Vec3) -> Quat:
    rx, ry, rz = math.radians(rot_deg[0]) * 0.5, math.radians(rot_deg[1]) * 0.5, math.radians(rot_deg[2]) * 0.5
    cx, sx = math.cos(rx), math.sin(rx)
    cy, sy = math.cos(ry), math.sin(ry)
    cz, sz = math.cos(rz), math.sin(rz)
    return (
        sx * cy * cz - cx * sy * sz,
        cx * sy * cz + sx * cy * sz,
        cx * cy * sz - sx * sy * cz,
        cx * cy * cz + sx * sy * sz,
    )


def hex_to_rgb(h: str) -> RGB:
    h = h.lstrip("#")
    return (int(h[0:2], 16) / 255.0, int(h[2:4], 16) / 255.0, int(h[4:6], 16) / 255.0)


def hex_to_rgba(h: str, a: float = 1.0) -> RGBA:
    r, g, b = hex_to_rgb(h)
    return (r, g, b, a)


def srgb_to_linear_channel(c: float) -> float:
    c = max(0.0, min(1.0, c))
    if c <= 0.04045:
        return c / 12.92
    return ((c + 0.055) / 1.055) ** 2.4


def hex_to_linear_rgba(h: str, a: float = 1.0) -> RGBA:
    r, g, b = hex_to_rgb(h)
    return (srgb_to_linear_channel(r), srgb_to_linear_channel(g), srgb_to_linear_channel(b), a)


def hex_to_linear_rgb(h: str) -> RGB:
    r, g, b = hex_to_rgb(h)
    return (srgb_to_linear_channel(r), srgb_to_linear_channel(g), srgb_to_linear_channel(b))


def catmull_rom_chain(pts: Sequence[Vec3], samples_per_seg: int = 6) -> List[Vec3]:
    """Sample a smooth 3D Catmull-Rom spline through control points."""
    if len(pts) < 2:
        return list(pts)
    ext = [pts[0]] + list(pts) + [pts[-1]]
    out: List[Vec3] = []
    n_seg = len(pts) - 1
    for i in range(n_seg):
        p0, p1, p2, p3 = ext[i], ext[i + 1], ext[i + 2], ext[i + 3]
        steps = samples_per_seg if i < n_seg - 1 else samples_per_seg + 1
        for s in range(steps):
            t = s / float(samples_per_seg)
            t2 = t * t
            t3 = t2 * t
            x = 0.5 * (
                (2.0 * p1[0])
                + (-p0[0] + p2[0]) * t
                + (2.0 * p0[0] - 5.0 * p1[0] + 4.0 * p2[0] - p3[0]) * t2
                + (-p0[0] + 3.0 * p1[0] - 3.0 * p2[0] + p3[0]) * t3
            )
            y = 0.5 * (
                (2.0 * p1[1])
                + (-p0[1] + p2[1]) * t
                + (2.0 * p0[1] - 5.0 * p1[1] + 4.0 * p2[1] - p3[1]) * t2
                + (-p0[1] + 3.0 * p1[1] - 3.0 * p2[1] + p3[1]) * t3
            )
            z = 0.5 * (
                (2.0 * p1[2])
                + (-p0[2] + p2[2]) * t
                + (2.0 * p0[2] - 5.0 * p1[2] + 4.0 * p2[2] - p3[2]) * t2
                + (-p0[2] + 3.0 * p1[2] - 3.0 * p2[2] + p3[2]) * t3
            )
            out.append((x, y, z))
    return out


# ---------------------------------------------------------------------------
# Material & Node structures
# ---------------------------------------------------------------------------

@dataclass
class MaterialSpec:
    name: str
    base_color: RGBA = (1.0, 1.0, 1.0, 1.0)
    base_tex_png: Optional[bytes] = None
    emissive_color: RGB = (0.0, 0.0, 0.0)
    emissive_tex_png: Optional[bytes] = None
    metallic: float = 0.0
    roughness: float = 0.72
    double_sided: bool = False
    alpha_mode: str = "OPAQUE"


# ---------------------------------------------------------------------------
# Parametric MeshBuilder
# ---------------------------------------------------------------------------

class MeshBuilder:
    def __init__(self) -> None:
        self.positions: List[Vec3] = []
        self.normals: List[Vec3] = []
        self.uvs: List[Vec2] = []
        self.indices: List[int] = []

    def vertex_count(self) -> int:
        return len(self.positions)

    def triangle_count(self) -> int:
        return len(self.indices) // 3

    def _add_vert(self, p: Vec3, n: Vec3 = (0.0, 1.0, 0.0), uv: Vec2 = (0.0, 0.0)) -> int:
        idx = len(self.positions)
        self.positions.append(p)
        self.normals.append(n)
        self.uvs.append(uv)
        return idx

    def _add_tri(self, i0: int, i1: int, i2: int, desired_normal: Optional[Vec3] = None) -> None:
        if i0 == i1 or i1 == i2 or i0 == i2:
            return
        if desired_normal is not None:
            p0, p1, p2 = self.positions[i0], self.positions[i1], self.positions[i2]
            gn = v_cross(v_sub(p1, p0), v_sub(p2, p0))
            if v_dot(gn, desired_normal) < 0.0:
                i1, i2 = i2, i1
        self.indices.extend((i0, i1, i2))

    def compute_normals(self, smooth: bool = True) -> "MeshBuilder":
        if not self.positions or not self.indices:
            return self
        if not smooth:
            # Split triangles for flat shading
            new_p: List[Vec3] = []
            new_n: List[Vec3] = []
            new_uv: List[Vec2] = []
            new_idx: List[int] = []
            for k in range(0, len(self.indices), 3):
                a, b, c = self.indices[k], self.indices[k + 1], self.indices[k + 2]
                pa, pb, pc = self.positions[a], self.positions[b], self.positions[c]
                fn = v_norm(v_cross(v_sub(pb, pa), v_sub(pc, pa)))
                base = len(new_p)
                new_p.extend((pa, pb, pc))
                new_n.extend((fn, fn, fn))
                new_uv.extend((self.uvs[a], self.uvs[b], self.uvs[c]))
                new_idx.extend((base, base + 1, base + 2))
            self.positions, self.normals, self.uvs, self.indices = new_p, new_n, new_uv, new_idx
            return self

        accum = [[0.0, 0.0, 0.0] for _ in self.positions]
        for k in range(0, len(self.indices), 3):
            a, b, c = self.indices[k], self.indices[k + 1], self.indices[k + 2]
            pa, pb, pc = self.positions[a], self.positions[b], self.positions[c]
            fn = v_cross(v_sub(pb, pa), v_sub(pc, pa))
            for idx in (a, b, c):
                accum[idx][0] += fn[0]
                accum[idx][1] += fn[1]
                accum[idx][2] += fn[2]
        self.normals = [v_norm((nx, ny, nz)) for nx, ny, nz in accum]
        return self

    def merge(self, other: "MeshBuilder") -> "MeshBuilder":
        offset = len(self.positions)
        self.positions.extend(other.positions)
        self.normals.extend(other.normals)
        self.uvs.extend(other.uvs)
        self.indices.extend(i + offset for i in other.indices)
        return self

    def transform(
        self,
        translate: Vec3 = (0.0, 0.0, 0.0),
        rot_deg: Vec3 = (0.0, 0.0, 0.0),
        scale: Vec3 | float = (1.0, 1.0, 1.0),
    ) -> "MeshBuilder":
        sx, sy, sz = (scale, scale, scale) if isinstance(scale, (int, float)) else scale
        has_rot = rot_deg != (0.0, 0.0, 0.0)
        m = euler_xyz_to_mat3(rot_deg) if has_rot else None
        inv_sx = 1.0 / sx if abs(sx) > 1e-8 else 1.0
        inv_sy = 1.0 / sy if abs(sy) > 1e-8 else 1.0
        inv_sz = 1.0 / sz if abs(sz) > 1e-8 else 1.0

        new_pos: List[Vec3] = []
        new_nrm: List[Vec3] = []
        for p, n in zip(self.positions, self.normals):
            sp = (p[0] * sx, p[1] * sy, p[2] * sz)
            sn = (n[0] * inv_sx, n[1] * inv_sy, n[2] * inv_sz)
            if m is not None:
                sp = mat3_mul_v(m, sp)
                sn = mat3_mul_v(m, sn)
            new_pos.append(v_add(sp, translate))
            new_nrm.append(v_norm(sn))
        self.positions = new_pos
        self.normals = new_nrm
        if sx * sy * sz < 0.0:
            for k in range(0, len(self.indices), 3):
                self.indices[k + 1], self.indices[k + 2] = self.indices[k + 2], self.indices[k + 1]
        return self

    def add_quad(
        self,
        p0: Vec3,
        p1: Vec3,
        p2: Vec3,
        p3: Vec3,
        uvs: Sequence[Vec2] = ((0.0, 1.0), (1.0, 1.0), (1.0, 0.0), (0.0, 0.0)),
        desired_normal: Optional[Vec3] = None,
    ) -> "MeshBuilder":
        fn = v_norm(v_cross(v_sub(p1, p0), v_sub(p2, p0)))
        if desired_normal is not None and v_dot(fn, desired_normal) < 0.0:
            fn = desired_normal
        i0 = self._add_vert(p0, fn, uvs[0])
        i1 = self._add_vert(p1, fn, uvs[1])
        i2 = self._add_vert(p2, fn, uvs[2])
        i3 = self._add_vert(p3, fn, uvs[3])
        self._add_tri(i0, i1, i2, desired_normal)
        self._add_tri(i0, i2, i3, desired_normal)
        return self

    def add_box_beveled(
        self,
        size: Vec3,
        center: Vec3 = (0.0, 0.0, 0.0),
        rot_deg: Vec3 = (0.0, 0.0, 0.0),
        bevel: float = 0.0,
        uv_scale: float = 1.0,
    ) -> "MeshBuilder":
        sub = MeshBuilder()
        hx, hy, hz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5
        if bevel > 0.0005:
            b = min(bevel, hx * 0.35, hy * 0.35, hz * 0.35)
            # Construct chamfered box using 3 stacked rings + top/bottom inset quads
            ix, iy, iz = hx - b, hy - b, hz - b
            # Helper corners
            faces = [
                # +Z
                ((-ix, -iy, hz), (ix, -iy, hz), (ix, iy, hz), (-ix, iy, hz), (0, 0, 1)),
                # -Z
                ((ix, -iy, -hz), (-ix, -iy, -hz), (-ix, iy, -hz), (ix, iy, -hz), (0, 0, -1)),
                # +X
                ((hx, -iy, iz), (hx, -iy, -iz), (hx, iy, -iz), (hx, iy, iz), (1, 0, 0)),
                # -X
                ((-hx, -iy, -iz), (-hx, -iy, iz), (-hx, iy, iz), (-hx, iy, -iz), (-1, 0, 0)),
                # +Y
                ((-ix, hy, iz), (ix, hy, iz), (ix, hy, -iz), (-ix, hy, -iz), (0, 1, 0)),
                # -Y
                ((-ix, -hy, -iz), (ix, -hy, -iz), (ix, -hy, iz), (-ix, -hy, iz), (0, -1, 0)),
            ]
            for p0, p1, p2, p3, nm in faces:
                sub.add_quad(p0, p1, p2, p3, ((0, uv_scale), (uv_scale, uv_scale), (uv_scale, 0), (0, 0)), nm)
            # 12 chamfer edges
            edges = [
                # Top 4 edges
                ((-ix, iy, hz), (ix, iy, hz), (ix, hy, iz), (-ix, hy, iz), (0, 0.7, 0.7)),
                ((ix, iy, -hz), (-ix, iy, -hz), (-ix, hy, -iz), (ix, hy, -iz), (0, 0.7, -0.7)),
                ((hx, iy, iz), (hx, iy, -iz), (ix, hy, -iz), (ix, hy, iz), (0.7, 0.7, 0)),
                ((-hx, iy, -iz), (-hx, iy, iz), (-ix, hy, iz), (-ix, hy, -iz), (-0.7, 0.7, 0)),
                # Bottom 4 edges
                ((ix, -iy, hz), (-ix, -iy, hz), (-ix, -hy, iz), (ix, -hy, iz), (0, -0.7, 0.7)),
                ((-ix, -iy, -hz), (ix, -iy, -hz), (ix, -hy, -iz), (-ix, -hy, -iz), (0, -0.7, -0.7)),
                ((hx, -iy, -iz), (hx, -iy, iz), (ix, -hy, iz), (ix, -hy, -iz), (0.7, -0.7, 0)),
                ((-hx, -iy, iz), (-hx, -iy, -iz), (-ix, -hy, -iz), (-ix, -hy, iz), (-0.7, -0.7, 0)),
                # Vertical 4 edges
                ((ix, -iy, hz), (hx, -iy, iz), (hx, iy, iz), (ix, iy, hz), (0.7, 0, 0.7)),
                ((hx, -iy, -iz), (ix, -iy, -hz), (ix, iy, -hz), (hx, iy, -iz), (0.7, 0, -0.7)),
                ((-ix, -iy, -hz), (-hx, -iy, -iz), (-hx, iy, -iz), (-ix, iy, -hz), (-0.7, 0, -0.7)),
                ((-hx, -iy, iz), (-ix, -iy, hz), (-ix, iy, hz), (-hx, iy, iz), (-0.7, 0, 0.7)),
            ]
            for p0, p1, p2, p3, nm in edges:
                sub.add_quad(p0, p1, p2, p3, ((0, 0.5), (0.5, 0.5), (0.5, 0), (0, 0)), nm)
            # 8 corner triangles
            for sx in (-1, 1):
                for sy in (-1, 1):
                    for sz in (-1, 1):
                        a = (sx * ix, sy * hy, sz * iz)
                        b = (sx * hx, sy * iy, sz * iz)
                        c = (sx * ix, sy * iy, sz * hz)
                        ia = sub._add_vert(a, v_norm((sx, sy, sz)), (0.5, 0.5))
                        ib = sub._add_vert(b, v_norm((sx, sy, sz)), (0.5, 0.5))
                        ic = sub._add_vert(c, v_norm((sx, sy, sz)), (0.5, 0.5))
                        sub._add_tri(ia, ib, ic, v_norm((sx, sy, sz)))
        else:
            faces = [
                ((-hx, -hy, hz), (hx, -hy, hz), (hx, hy, hz), (-hx, hy, hz), (0, 0, 1)),
                ((hx, -hy, -hz), (-hx, -hy, -hz), (-hx, hy, -hz), (hx, hy, -hz), (0, 0, -1)),
                ((hx, -hy, hz), (hx, -hy, -hz), (hx, hy, -hz), (hx, hy, hz), (1, 0, 0)),
                ((-hx, -hy, -hz), (-hx, -hy, hz), (-hx, hy, hz), (-hx, hy, -hz), (-1, 0, 0)),
                ((-hx, hy, hz), (hx, hy, hz), (hx, hy, -hz), (-hx, hy, -hz), (0, 1, 0)),
                ((-hx, -hy, -hz), (hx, -hy, -hz), (hx, -hy, hz), (-hx, -hy, hz), (0, -1, 0)),
            ]
            for p0, p1, p2, p3, nm in faces:
                sub.add_quad(p0, p1, p2, p3, ((0, uv_scale), (uv_scale, uv_scale), (uv_scale, 0), (0, 0)), nm)
        sub.transform(center, rot_deg, 1.0)
        self.merge(sub)
        return self

    def add_lathe(
        self,
        profile_ry: Sequence[Tuple[float, float]],
        segs: int = 20,
        fold_amp: float = 0.0,
        fold_freq: int = 0,
        u_scale: float = 1.0,
        v_scale: float = 1.0,
        cap_bot: bool = True,
        cap_top: bool = True,
        y_offset: float = 0.0,
        center: Vec3 = (0.0, 0.0, 0.0),
        rot_deg: Vec3 = (0.0, 0.0, 0.0),
        ellipse_x: float = 1.0,
        ellipse_z: float = 1.0,
        uv_front_neg_z: bool = False,
        smooth: bool = True,
    ) -> "MeshBuilder":
        """Revolve (radius, y) profile around Y axis with optional sinusoidal cloth pleating."""
        if len(profile_ry) < 2:
            return self
        sub = MeshBuilder()
        rings = len(profile_ry)
        # Compute arc-length V parameterization
        arc = [0.0]
        for i in range(1, rings):
            dr = profile_ry[i][0] - profile_ry[i - 1][0]
            dy = profile_ry[i][1] - profile_ry[i - 1][1]
            arc.append(arc[-1] + math.hypot(dr, dy))
        total_arc = max(arc[-1], 1e-5)

        grid: List[List[int]] = []
        for i, (r0, y0) in enumerate(profile_ry):
            row: List[int] = []
            # glTF V=0 is top of image, V=1 is bottom
            v_coord = (1.0 - arc[i] / total_arc) * v_scale
            for j in range(segs + 1):
                if uv_front_neg_z:
                    # j=0 is +Z, j=segs/2 is -Z centered at u=0.5 (viewer left +X -> u<0.5, viewer right -X -> u>0.5)
                    u_frac = j / float(segs)
                    theta = math.pi * 0.5 - u_frac * math.tau
                    # Check: u_frac=0 -> theta=+pi/2 -> x=0,z=+1; u_frac=0.5 -> theta=-pi/2 -> x=0,z=-1
                    # u_frac=0.25 -> theta=0 -> x=+1,z=0 (viewer left!); u_frac=0.75 -> theta=-pi -> x=-1,z=0 (viewer right!)
                    cos_t, sin_t = math.cos(theta), math.sin(theta)
                else:
                    u_frac = j / float(segs)
                    theta = u_frac * math.tau
                    cos_t, sin_t = math.cos(theta), math.sin(theta)
                r = r0
                if fold_amp > 0.0 and fold_freq > 0:
                    # Stronger pleating near lower skirt (fade gently near top if desired)
                    r *= 1.0 + fold_amp * math.cos(fold_freq * theta)
                x = r * cos_t * ellipse_x
                z = r * sin_t * ellipse_z
                y = y0 + y_offset
                out_n = v_norm((cos_t / max(ellipse_x, 0.1), 0.0, sin_t / max(ellipse_z, 0.1)))
                row.append(sub._add_vert((x, y, z), out_n, (u_frac * u_scale, v_coord)))
            grid.append(row)

        for i in range(rings - 1):
            r_mid = 0.5 * (profile_ry[i][0] + profile_ry[i + 1][0])
            for j in range(segs):
                a = grid[i][j]
                b = grid[i + 1][j]
                c = grid[i + 1][j + 1]
                d = grid[i][j + 1]
                sum_p = v_add(v_add(sub.positions[a], sub.positions[b]), v_add(sub.positions[c], sub.positions[d]))
                mid_p = (sum_p[0] * 0.25, sum_p[1] * 0.25, sum_p[2] * 0.25)
                out_dir = v_norm((mid_p[0], 0.0, mid_p[2]), (0.0, 1.0, 0.0))
                if r_mid < 1e-4:
                    continue
                sub._add_tri(a, b, c, out_dir)
                sub._add_tri(a, c, d, out_dir)

        if cap_bot and profile_ry[0][0] > 1e-4:
            yb = profile_ry[0][1] + y_offset
            ci = sub._add_vert((0.0, yb, 0.0), (0.0, -1.0, 0.0), (0.5, 1.0))
            for j in range(segs):
                sub._add_tri(ci, grid[0][j], grid[0][j + 1], (0.0, -1.0, 0.0))

        if cap_top and profile_ry[-1][0] > 1e-4:
            yt = profile_ry[-1][1] + y_offset
            ci = sub._add_vert((0.0, yt, 0.0), (0.0, 1.0, 0.0), (0.5, 0.0))
            for j in range(segs):
                sub._add_tri(ci, grid[-1][j + 1], grid[-1][j], (0.0, 1.0, 0.0))

        sub.compute_normals(smooth=smooth)
        sub.transform(center, rot_deg, 1.0)
        self.merge(sub)
        return self

    def add_sphere(
        self,
        radius: float,
        center: Vec3 = (0.0, 0.0, 0.0),
        scale: Vec3 = (1.0, 1.0, 1.0),
        segs_u: int = 16,
        segs_v: int = 12,
        rot_deg: Vec3 = (0.0, 0.0, 0.0),
    ) -> "MeshBuilder":
        prof = []
        for i in range(segs_v + 1):
            phi = -math.pi * 0.5 + math.pi * (i / float(segs_v))
            r = max(0.001, math.cos(phi) * radius)
            y = math.sin(phi) * radius
            prof.append((r, y))
        sub = MeshBuilder()
        sub.add_lathe(prof, segs=segs_u, cap_bot=False, cap_top=False, ellipse_x=scale[0], ellipse_z=scale[2])
        sub.transform((0.0, 0.0, 0.0), (0.0, 0.0, 0.0), (1.0, scale[1], 1.0))
        sub.transform(center, rot_deg, 1.0)
        self.merge(sub)
        return self

    def add_sculpted_head(
        self,
        rx: float = 0.145,
        ry: float = 0.165,
        rz: float = 0.148,
        center: Vec3 = (0.0, 0.0, 0.0),
        segs_u: int = 26,
        segs_v: int = 20,
    ) -> "MeshBuilder":
        """Stylized anime/Xianxia sculpted head facing -Z with distortion-free front UV projection."""
        sub = MeshBuilder()
        grid: List[List[int]] = []
        for iv in range(segs_v + 1):
            vt = iv / float(segs_v)  # 0=top, 1=chin
            phi = math.pi * 0.5 - vt * math.pi  # +pi/2 (top) -> -pi/2 (bottom)
            cos_p = math.cos(phi)
            sin_p = math.sin(phi)
            # Sculpted taper: narrow delicate chin, full cranium & soft cheeks
            chin_factor = 1.0
            if sin_p < 0.0:
                chin_factor = 1.0 - 0.34 * ((-sin_p) ** 1.45)
            elif sin_p > 0.35:
                chin_factor = 1.0 + 0.05 * math.sin((sin_p - 0.35) / 0.65 * math.pi)
            row: List[int] = []
            for iu in range(segs_u + 1):
                ut = iu / float(segs_u)
                # Center front face (-Z) at ut=0.5, viewer left (+X) -> ut<0.5, viewer right (-X) -> ut>0.5
                # theta=0 at -Z; positive theta rotates toward +X (viewer left)
                theta = (0.5 - ut) * math.tau
                sin_t = math.sin(theta)
                cos_t = math.cos(theta)
                x = rx * cos_p * sin_t * chin_factor
                y = ry * sin_p
                z = -rz * cos_p * cos_t * (0.94 + 0.06 * chin_factor)
                # Subtle anime cheek fullness and delicate nose bridge on front (-Z)
                if cos_t > 0.3:
                    # Slight flatness across face plane + tiny nose ridge
                    front_w = (cos_t - 0.3) / 0.7
                    eye_band = math.exp(-((sin_p - 0.04) / 0.28) ** 2)
                    z += rz * 0.04 * front_w * eye_band
                    nose = math.exp(-((sin_t) / 0.14) ** 2) * math.exp(-((sin_p + 0.10) / 0.12) ** 2)
                    z -= rz * 0.09 * nose * front_w
                # Chin tip pull slightly forward
                if sin_p < -0.55 and cos_t > 0.0:
                    z -= rz * 0.06 * cos_t * ((-sin_p - 0.55) / 0.45)
                # Map front hemisphere (-pi/2 .. +pi/2) cleanly onto u=[0.14, 0.86], back wraps edges
                if cos_t >= -0.05:
                    u_uv = 0.5 - (x / max(rx * 1.15, 0.01)) * 0.38
                else:
                    u_uv = 0.04 if sin_t >= 0.0 else 0.96
                u_uv = max(0.01, min(0.99, u_uv))
                v_uv = max(0.01, min(0.99, 0.5 - (y / max(ry * 1.04, 0.01)) * 0.46))
                n = v_norm((x / max(rx * rx, 1e-5), y / max(ry * ry, 1e-5), z / max(rz * rz, 1e-5)))
                row.append(sub._add_vert((x, y, z), n, (u_uv, v_uv)))
            grid.append(row)

        for iv in range(segs_v):
            for iu in range(segs_u):
                a = grid[iv][iu]
                b = grid[iv + 1][iu]
                c = grid[iv + 1][iu + 1]
                d = grid[iv][iu + 1]
                mid = vec_scale(
                    v_add(v_add(sub.positions[a], sub.positions[b]), v_add(sub.positions[c], sub.positions[d])),
                    0.25,
                )
                out_d = v_norm(mid)
                if iv > 0:
                    sub._add_tri(a, b, d, out_d)
                if iv < segs_v - 1:
                    sub._add_tri(b, c, d, out_d)

        sub.compute_normals(smooth=True)
        sub.transform(center)
        self.merge(sub)
        return self

    def add_tube(
        self,
        spine_pts: Sequence[Vec3],
        radii_xy: Sequence[Tuple[float, float]] | Sequence[float] | float,
        segs: int = 12,
        cap_start: bool = True,
        cap_end: bool = True,
        fin_height: float = 0.0,
        u_scale: float = 1.0,
        v_scale: float = 1.0,
        twist_rad: float = 0.0,
    ) -> "MeshBuilder":
        """Sweep elliptical cross-section along 3D spine using parallel-transport (Bishop) frames."""
        n = len(spine_pts)
        if n < 2:
            return self
        sub = MeshBuilder()

        def get_r(idx: int) -> Tuple[float, float]:
            if isinstance(radii_xy, (int, float)):
                return (float(radii_xy), float(radii_xy))
            t = idx / float(max(1, n - 1))
            fidx = t * (len(radii_xy) - 1)
            i0 = int(fidx)
            i1 = min(i0 + 1, len(radii_xy) - 1)
            frac = fidx - i0
            a = radii_xy[i0]
            b = radii_xy[i1]
            ax, ay = (float(a), float(a)) if isinstance(a, (int, float)) else (float(a[0]), float(a[1]))
            bx, by = (float(b), float(b)) if isinstance(b, (int, float)) else (float(b[0]), float(b[1]))
            return (ax + (bx - ax) * frac, ay + (by - ay) * frac)

        # Tangents
        tangents: List[Vec3] = []
        for i in range(n):
            if i == 0:
                t = v_sub(spine_pts[1], spine_pts[0])
            elif i == n - 1:
                t = v_sub(spine_pts[-1], spine_pts[-2])
            else:
                t = v_sub(spine_pts[i + 1], spine_pts[i - 1])
            tangents.append(v_norm(t, (0.0, 1.0, 0.0)))

        # Initial frame
        up_ref = (0.0, 1.0, 0.0) if abs(v_dot(tangents[0], (0.0, 1.0, 0.0))) < 0.92 else (1.0, 0.0, 0.0)
        normal = v_norm(v_cross(up_ref, tangents[0]), (1.0, 0.0, 0.0))
        binormal = v_norm(v_cross(tangents[0], normal), (0.0, 1.0, 0.0))

        # Arc lengths
        arc = [0.0]
        for i in range(1, n):
            arc.append(arc[-1] + v_len(v_sub(spine_pts[i], spine_pts[i - 1])))
        total_arc = max(arc[-1], 1e-5)

        rings: List[List[int]] = []
        ring_normals: List[Tuple[Vec3, Vec3]] = []
        for i in range(n):
            t_cur = tangents[i]
            if i > 0:
                # Parallel transport previous normal onto plane perpendicular to t_cur
                proj = v_sub(normal, vec_scale(t_cur, v_dot(normal, t_cur)))
                if v_len(proj) > 1e-6:
                    normal = v_norm(proj)
                binormal = v_norm(v_cross(t_cur, normal))
            ring_normals.append((normal, binormal))

            rx, ry = get_r(i)
            v_uv = (arc[i] / total_arc) * v_scale
            tw = twist_rad * (arc[i] / total_arc)
            ctw, stw = math.cos(tw), math.sin(tw)
            n_rot = v_add(vec_scale(normal, ctw), vec_scale(binormal, stw))
            b_rot = v_add(vec_scale(normal, -stw), vec_scale(binormal, ctw))

            row: List[int] = []
            for j in range(segs + 1):
                u_frac = j / float(segs)
                ang = u_frac * math.tau
                ca, sa = math.cos(ang), math.sin(ang)
                r_mod_x = rx
                r_mod_y = ry
                if fin_height > 0.0 and sa > 0.65:
                    # Extrude sharp dorsal ridge along +binormal
                    ridge = ((sa - 0.65) / 0.35) ** 2
                    r_mod_y += fin_height * ridge * (0.6 + 0.4 * math.sin(arc[i] * 8.0))
                offset = v_add(vec_scale(n_rot, ca * r_mod_x), vec_scale(b_rot, sa * r_mod_y))
                p = v_add(spine_pts[i], offset)
                out_n = v_norm(offset, b_rot)
                row.append(sub._add_vert(p, out_n, (u_frac * u_scale, v_uv)))
            rings.append(row)

        for i in range(n - 1):
            sp_mid = v_lerp(spine_pts[i], spine_pts[i + 1], 0.5)
            for j in range(segs):
                a, b, c, d = rings[i][j], rings[i + 1][j], rings[i + 1][j + 1], rings[i][j + 1]
                mid = vec_scale(
                    v_add(v_add(sub.positions[a], sub.positions[b]), v_add(sub.positions[c], sub.positions[d])),
                    0.25,
                )
                out_d = v_norm(v_sub(mid, sp_mid), (0.0, 1.0, 0.0))
                sub._add_tri(a, b, c, out_d)
                sub._add_tri(a, c, d, out_d)

        if cap_start:
            ci = sub._add_vert(spine_pts[0], vec_scale(tangents[0], -1.0), (0.5, 0.0))
            t_back = vec_scale(tangents[0], -1.0)
            for j in range(segs):
                sub._add_tri(ci, rings[0][j + 1], rings[0][j], t_back)
        if cap_end:
            ci = sub._add_vert(spine_pts[-1], tangents[-1], (0.5, 1.0))
            for j in range(segs):
                sub._add_tri(ci, rings[-1][j], rings[-1][j + 1], tangents[-1])

        sub.compute_normals(smooth=True)
        self.merge(sub)
        return self

    def add_torus(
        self,
        major_r: float,
        minor_r: float,
        segs_u: int = 28,
        segs_v: int = 10,
        axis: str = "z",
        center: Vec3 = (0.0, 0.0, 0.0),
        rot_deg: Vec3 = (0.0, 0.0, 0.0),
    ) -> "MeshBuilder":
        sub = MeshBuilder()
        grid: List[List[int]] = []
        for i in range(segs_u + 1):
            u = (i / float(segs_u)) * math.tau
            cu, su = math.cos(u), math.sin(u)
            row: List[int] = []
            for j in range(segs_v + 1):
                v = (j / float(segs_v)) * math.tau
                cv, sv = math.cos(v), math.sin(v)
                rr = major_r + minor_r * cv
                px, py, pz = rr * cu, rr * su, minor_r * sv
                nx, ny, nz = cv * cu, cv * su, sv
                if axis == "y":
                    px, py, pz = rr * cu, minor_r * sv, rr * su
                    nx, ny, nz = cv * cu, sv, cv * su
                elif axis == "x":
                    px, py, pz = minor_r * sv, rr * cu, rr * su
                    nx, ny, nz = sv, cv * cu, cv * su
                row.append(sub._add_vert((px, py, pz), (nx, ny, nz), (i / float(segs_u), j / float(segs_v))))
            grid.append(row)
        for i in range(segs_u):
            for j in range(segs_v):
                a, b, c, d = grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]
                out_d = v_norm(v_add(sub.normals[a], sub.normals[c]))
                sub._add_tri(a, b, c, out_d)
                sub._add_tri(a, c, d, out_d)
        sub.transform(center, rot_deg)
        self.merge(sub)
        return self

    def add_blade(
        self,
        length: float,
        width: float,
        thickness: float,
        taper_start: float = 0.70,
        y_base: float = 0.0,
        center: Vec3 = (0.0, 0.0, 0.0),
        rot_deg: Vec3 = (0.0, 0.0, 0.0),
        curved_x: float = 0.0,
    ) -> "MeshBuilder":
        """Diamond cross-section Chinese straight sword / greatsword blade with needle tip."""
        sub = MeshBuilder()
        stations = [0.0, 0.25, 0.50, taper_start, taper_start + (1.0 - taper_start) * 0.5, 0.94, 1.0]
        rings: List[List[int]] = []
        for s in stations:
            y = y_base + s * length
            if s <= taper_start:
                w = width * (1.0 - 0.14 * (s / max(taper_start, 0.01)))
                th = thickness * (1.0 - 0.18 * (s / max(taper_start, 0.01)))
            else:
                k = (s - taper_start) / max(1.0 - taper_start, 0.01)
                w = width * 0.86 * (1.0 - k * 0.98)
                th = thickness * 0.82 * (1.0 - k * 0.95)
            cx = curved_x * (s * s)
            hw, ht = max(0.001, w * 0.5), max(0.001, th * 0.5)
            # 4 diamond vertices: left edge, front spine, right edge, back spine
            pts = [
                (cx - hw, y, 0.0),
                (cx, y, -ht),
                (cx + hw, y, 0.0),
                (cx, y, ht),
            ]
            # UV: u maps across blade width (center spine u=0.5), v=0 at tip, v=1 at base
            uvs_s = [(0.0, 1.0 - s), (0.5, 1.0 - s), (1.0, 1.0 - s), (0.5, 1.0 - s)]
            row = [sub._add_vert(pts[k], (0.0, 0.0, -1.0), uvs_s[k]) for k in range(4)]
            rings.append(row)

        out_dirs = [(-0.7, 0.0, -0.7), (0.7, 0.0, -0.7), (0.7, 0.0, 0.7), (-0.7, 0.0, 0.7)]
        for i in range(len(rings) - 1):
            for k in range(4):
                kn = (k + 1) % 4
                sub._add_tri(rings[i][k], rings[i + 1][k], rings[i + 1][kn], out_dirs[k])
                sub._add_tri(rings[i][k], rings[i + 1][kn], rings[i][kn], out_dirs[k])
        # Base cap
        bi = sub._add_vert((0.0, y_base, 0.0), (0.0, -1.0, 0.0), (0.5, 1.0))
        for k in range(4):
            kn = (k + 1) % 4
            sub._add_tri(bi, rings[0][k], rings[0][kn], (0.0, -1.0, 0.0))

        sub.compute_normals(smooth=False)
        sub.transform(center, rot_deg)
        self.merge(sub)
        return self

    def add_lotus_petal(
        self,
        length: float,
        width: float,
        curl: float = 0.25,
        thickness: float = 0.025,
        center: Vec3 = (0.0, 0.0, 0.0),
        rot_deg: Vec3 = (0.0, 0.0, 0.0),
    ) -> "MeshBuilder":
        """Cupped 3D curved lotus petal extending upward (+Y) and curving outward (+Z)."""
        sub = MeshBuilder()
        nu, nv = 6, 8
        top_grid: List[List[int]] = []
        bot_grid: List[List[int]] = []
        for iv in range(nv + 1):
            t = iv / float(nv)
            # Pointed broad lotus silhouette
            w = width * math.sin(math.pow(t, 0.72) * math.pi)
            y = t * length
            z_spine = curl * (t * t) * length
            t_row: List[int] = []
            b_row: List[int] = []
            for iu in range(nu + 1):
                s = (iu / float(nu)) * 2.0 - 1.0  # -1..1
                x = s * w * 0.5
                cup = (s * s) * 0.18 * w
                z = z_spine - cup
                uv = (iu / float(nu), 1.0 - t)
                t_row.append(sub._add_vert((x, y, z - thickness * 0.5), (0.0, 0.0, -1.0), uv))
                b_row.append(sub._add_vert((x, y, z + thickness * 0.5), (0.0, 0.0, 1.0), uv))
            top_grid.append(t_row)
            bot_grid.append(b_row)
        for iv in range(nv):
            for iu in range(nu):
                sub._add_tri(top_grid[iv][iu], top_grid[iv + 1][iu], top_grid[iv + 1][iu + 1], (0.0, 0.0, -1.0))
                sub._add_tri(top_grid[iv][iu], top_grid[iv + 1][iu + 1], top_grid[iv][iu + 1], (0.0, 0.0, -1.0))
                sub._add_tri(bot_grid[iv][iu], bot_grid[iv + 1][iu + 1], bot_grid[iv + 1][iu], (0.0, 0.0, 1.0))
                sub._add_tri(bot_grid[iv][iu], bot_grid[iv][iu + 1], bot_grid[iv + 1][iu + 1], (0.0, 0.0, 1.0))
        # Stitch side edges
        for iv in range(nv):
            sub._add_tri(top_grid[iv][0], bot_grid[iv][0], bot_grid[iv + 1][0], (-1.0, 0.0, 0.0))
            sub._add_tri(top_grid[iv][0], bot_grid[iv + 1][0], top_grid[iv + 1][0], (-1.0, 0.0, 0.0))
            sub._add_tri(top_grid[iv][nu], top_grid[iv + 1][nu], bot_grid[iv + 1][nu], (1.0, 0.0, 0.0))
            sub._add_tri(top_grid[iv][nu], bot_grid[iv + 1][nu], bot_grid[iv][nu], (1.0, 0.0, 0.0))
        sub.compute_normals(smooth=True)
        sub.transform(center, rot_deg)
        self.merge(sub)
        return self

    def add_curved_roof(
        self,
        width: float,
        depth: float,
        height: float,
        droop: float = 0.28,
        corner_lift: float = 0.42,
        thickness: float = 0.22,
        grid_x: int = 16,
        grid_z: int = 12,
        uv_scale_x: float = 4.0,
        uv_scale_z: float = 2.0,
        y_base: float = 0.0,
    ) -> "MeshBuilder":
        """Song-Yuan curved hip-and-gable roof (歇山顶) with catenary droop & upturned flying eaves (飞檐翘角)."""
        sub = MeshBuilder()
        hw, hd = width * 0.5, depth * 0.5
        # Short ridge spans along X
        ridge_hx = max(0.25, hw - hd * 0.72)

        def eval_y(x: float, z: float) -> float:
            ax, az = abs(x), abs(z)
            # Distance from center ridge line along X
            dx_ridge = max(0.0, ax - ridge_hx)
            # Normalized distance to eave edge along Z (0 at ridge, 1 at eave)
            tz = az / max(hd, 0.01)
            tx = dx_ridge / max(hw - ridge_hx, 0.01) if hw > ridge_hx else 0.0
            t = max(tz, tx * 0.94)
            t = max(0.0, min(1.0, t))
            # Catenary droop (concave Song-Yuan curve 举折)
            slope = (1.0 - t) ** (1.0 + droop * 2.2)
            y = height * slope
            # Flying corner lift (飞檐翘角) strongest near both X and Z outer corners
            cx = max(0.0, (ax / max(hw, 0.01) - 0.52) / 0.48)
            cz = max(0.0, (az / max(hd, 0.01) - 0.42) / 0.58)
            lift = corner_lift * (cx ** 1.8) * (cz ** 1.6) * height * 0.85
            # Gentle rib undulation for ceramic tile courses
            rib = 0.045 * abs(math.cos(x * 3.8)) * (1.0 - 0.35 * (1.0 - t))
            return y_base + y + lift + rib

        top_g: List[List[int]] = []
        bot_g: List[List[int]] = []
        for iz in range(grid_z + 1):
            fz = iz / float(grid_z)
            z = -hd + fz * depth
            t_row: List[int] = []
            b_row: List[int] = []
            for ix in range(grid_x + 1):
                fx = ix / float(grid_x)
                x = -hw + fx * width
                y = eval_y(x, z)
                uv = (fx * uv_scale_x, fz * uv_scale_z)
                t_row.append(sub._add_vert((x, y, z), (0.0, 1.0, 0.0), uv))
                b_row.append(sub._add_vert((x, y - thickness, z), (0.0, -1.0, 0.0), uv))
            top_g.append(t_row)
            bot_g.append(b_row)

        for iz in range(grid_z):
            for ix in range(grid_x):
                sub._add_tri(top_g[iz][ix], top_g[iz + 1][ix], top_g[iz + 1][ix + 1], (0.0, 1.0, 0.0))
                sub._add_tri(top_g[iz][ix], top_g[iz + 1][ix + 1], top_g[iz][ix + 1], (0.0, 1.0, 0.0))
                sub._add_tri(bot_g[iz][ix], bot_g[iz + 1][ix + 1], bot_g[iz + 1][ix], (0.0, -1.0, 0.0))
                sub._add_tri(bot_g[iz][ix], bot_g[iz][ix + 1], bot_g[iz + 1][ix + 1], (0.0, -1.0, 0.0))

        # Fascia trim edges around all 4 eaves
        for ix in range(grid_x):
            # -Z eave
            sub._add_tri(top_g[0][ix], top_g[0][ix + 1], bot_g[0][ix + 1], (0.0, 0.0, -1.0))
            sub._add_tri(top_g[0][ix], bot_g[0][ix + 1], bot_g[0][ix], (0.0, 0.0, -1.0))
            # +Z eave
            sub._add_tri(top_g[grid_z][ix], bot_g[grid_z][ix + 1], top_g[grid_z][ix + 1], (0.0, 0.0, 1.0))
            sub._add_tri(top_g[grid_z][ix], bot_g[grid_z][ix], bot_g[grid_z][ix + 1], (0.0, 0.0, 1.0))
        for iz in range(grid_z):
            # -X eave
            sub._add_tri(top_g[iz][0], bot_g[iz + 1][0], top_g[iz + 1][0], (-1.0, 0.0, 0.0))
            sub._add_tri(top_g[iz][0], bot_g[iz][0], bot_g[iz + 1][0], (-1.0, 0.0, 0.0))
            # +X eave
            sub._add_tri(top_g[iz][grid_x], top_g[iz + 1][grid_x], bot_g[iz + 1][grid_x], (1.0, 0.0, 0.0))
            sub._add_tri(top_g[iz][grid_x], bot_g[iz + 1][grid_x], bot_g[iz][grid_x], (1.0, 0.0, 0.0))

        sub.compute_normals(smooth=True)
        self.merge(sub)
        return self

    def add_roof_ridges(
        self,
        width: float,
        depth: float,
        height: float,
        droop: float = 0.28,
        corner_lift: float = 0.42,
        y_base: float = 0.0,
        ridge_r: float = 0.16,
    ) -> "MeshBuilder":
        """Build main ridge beam, upturned chiwen dragon finials, and 4 curved hip ridges."""
        hw, hd = width * 0.5, depth * 0.5
        ridge_hx = max(0.25, hw - hd * 0.72)

        def eval_y(x: float, z: float) -> float:
            ax, az = abs(x), abs(z)
            dx_ridge = max(0.0, ax - ridge_hx)
            tz = az / max(hd, 0.01)
            tx = dx_ridge / max(hw - ridge_hx, 0.01) if hw > ridge_hx else 0.0
            t = max(0.0, min(1.0, max(tz, tx * 0.94)))
            y = height * ((1.0 - t) ** (1.0 + droop * 2.2))
            cx = max(0.0, (ax / max(hw, 0.01) - 0.52) / 0.48)
            cz = max(0.0, (az / max(hd, 0.01) - 0.42) / 0.58)
            return y_base + y + corner_lift * (cx ** 1.8) * (cz ** 1.6) * height * 0.85

        # Main ridge along X with slightly arched ends
        main_pts = [
            (-ridge_hx - 0.22, y_base + height + ridge_r * 2.4, 0.0),
            (-ridge_hx, y_base + height + ridge_r * 0.8, 0.0),
            (0.0, y_base + height + ridge_r * 0.55, 0.0),
            (ridge_hx, y_base + height + ridge_r * 0.8, 0.0),
            (ridge_hx + 0.22, y_base + height + ridge_r * 2.4, 0.0),
        ]
        self.add_tube(catmull_rom_chain(main_pts, 4), ridge_r, segs=8)
        # Upturned dragon finials (螭吻)
        for sx in (-1.0, 1.0):
            fin_pts = [
                (sx * (ridge_hx + 0.05), y_base + height + 0.1, 0.0),
                (sx * (ridge_hx + 0.18), y_base + height + ridge_r * 4.2, 0.0),
                (sx * (ridge_hx - 0.05), y_base + height + ridge_r * 5.8, 0.0),
            ]
            self.add_tube(catmull_rom_chain(fin_pts, 4), [ridge_r * 1.15, ridge_r * 0.85, ridge_r * 0.35], segs=8)
        # 4 curved hip ridges down to upturned corners
        for sx in (-1.0, 1.0):
            for sz in (-1.0, 1.0):
                pts = []
                for k in range(6):
                    t = k / 5.0
                    px = sx * (ridge_hx + (hw - ridge_hx) * t)
                    pz = sz * (hd * t)
                    py = eval_y(px, pz) + ridge_r * 0.55
                    pts.append((px, py, pz))
                # Corner finial curl
                pts.append((sx * (hw + 0.18), eval_y(sx * hw, sz * hd) + ridge_r * 2.1, sz * (hd + 0.16)))
                self.add_tube(catmull_rom_chain(pts, 3), [ridge_r * 0.82, ridge_r * 0.65, ridge_r * 0.42], segs=7)
        return self

    def add_dougong_row(
        self,
        width: float,
        z_pos: float,
        y_pos: float,
        count: int = 7,
        scale: float = 1.0,
    ) -> "MeshBuilder":
        """Layered Song-Yuan wooden eave bracket clusters (斗拱)."""
        for i in range(count):
            t = i / float(max(1, count - 1))
            x = -width * 0.5 + t * width
            self.add_box_beveled((0.28 * scale, 0.18 * scale, 0.28 * scale), (x, y_pos, z_pos))
            self.add_box_beveled((0.62 * scale, 0.12 * scale, 0.36 * scale), (x, y_pos + 0.15 * scale, z_pos))
            self.add_box_beveled((0.92 * scale, 0.12 * scale, 0.48 * scale), (x, y_pos + 0.28 * scale, z_pos))
        return self

    def bounds(self) -> Tuple[Vec3, Vec3]:
        if not self.positions:
            return ((0.0, 0.0, 0.0), (0.0, 0.0, 0.0))
        xs = [p[0] for p in self.positions]
        ys = [p[1] for p in self.positions]
        zs = [p[2] for p in self.positions]
        return ((min(xs), min(ys), min(zs)), (max(xs), max(ys), max(zs)))


# ---------------------------------------------------------------------------
# Scene Tree & GLB Binary Writer
# ---------------------------------------------------------------------------

@dataclass
class SceneNode:
    name: str
    translation: Vec3 = (0.0, 0.0, 0.0)
    rotation_deg: Vec3 = (0.0, 0.0, 0.0)
    scale: Vec3 = (1.0, 1.0, 1.0)
    primitives: List[Tuple[MeshBuilder, MaterialSpec]] = field(default_factory=list)
    children: List["SceneNode"] = field(default_factory=list)

    def add_prim(self, mesh: MeshBuilder, mat: MaterialSpec) -> "SceneNode":
        if mesh.triangle_count() > 0:
            self.primitives.append((mesh, mat))
        return self

    def add_child(self, child: "SceneNode") -> "SceneNode":
        self.children.append(child)
        return child


class SceneBuilder:
    def __init__(self, root: SceneNode, add_idle_anim: bool = False, anim_node_name: str = "Body") -> None:
        self.root = root
        self.add_idle_anim = add_idle_anim
        self.anim_node_name = anim_node_name

    def export_glb(self, out_path: str) -> dict:
        os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
        bin_buf = bytearray()
        buffer_views: List[dict] = []
        accessors: List[dict] = []
        images: List[dict] = []
        textures: List[dict] = []
        materials: List[dict] = []
        meshes: List[dict] = []
        nodes: List[dict] = []

        mat_cache: dict = {}
        tex_cache: dict = {}
        total_tris = 0
        node_index_by_name: dict = {}
        node_base_pos: dict = {}

        def pad4_bin() -> None:
            rem = len(bin_buf) % 4
            if rem:
                bin_buf.extend(b"\x00" * (4 - rem))

        def add_buffer_view(data: bytes, target: Optional[int] = None) -> int:
            pad4_bin()
            offset = len(bin_buf)
            bin_buf.extend(data)
            bv: dict = {"buffer": 0, "byteOffset": offset, "byteLength": len(data)}
            if target is not None:
                bv["target"] = target
            idx = len(buffer_views)
            buffer_views.append(bv)
            return idx

        def get_texture_idx(png_bytes: bytes) -> int:
            key = hash(png_bytes)
            if key in tex_cache:
                return tex_cache[key]
            bv_idx = add_buffer_view(png_bytes)
            img_idx = len(images)
            images.append({"bufferView": bv_idx, "mimeType": "image/png"})
            tex_idx = len(textures)
            textures.append({"source": img_idx, "sampler": 0})
            tex_cache[key] = tex_idx
            return tex_idx

        def get_material_idx(spec: MaterialSpec) -> int:
            if spec.name in mat_cache:
                return mat_cache[spec.name]
            pbr: dict = {
                "baseColorFactor": [round(c, 5) for c in spec.base_color],
                "metallicFactor": round(spec.metallic, 4),
                "roughnessFactor": round(spec.roughness, 4),
            }
            if spec.base_tex_png is not None:
                pbr["baseColorTexture"] = {"index": get_texture_idx(spec.base_tex_png)}
            mat_dict: dict = {"name": spec.name, "pbrMetallicRoughness": pbr}
            if any(c > 0.001 for c in spec.emissive_color) or spec.emissive_tex_png is not None:
                ec = spec.emissive_color if any(c > 0.001 for c in spec.emissive_color) else (1.0, 1.0, 1.0)
                mat_dict["emissiveFactor"] = [round(min(1.0, c), 5) for c in ec]
                max_e = max(ec)
                if max_e > 1.01:
                    mat_dict["extensions"] = {"KHR_materials_emissive_strength": {"emissiveStrength": round(max_e, 3)}}
                if spec.emissive_tex_png is not None:
                    mat_dict["emissiveTexture"] = {"index": get_texture_idx(spec.emissive_tex_png)}
            if spec.double_sided:
                mat_dict["doubleSided"] = True
            if spec.alpha_mode != "OPAQUE":
                mat_dict["alphaMode"] = spec.alpha_mode
            idx = len(materials)
            materials.append(mat_dict)
            mat_cache[spec.name] = idx
            return idx

        def add_vec3_accessor(vals: Sequence[Vec3], compute_bounds: bool = True) -> int:
            data = bytearray()
            for v in vals:
                data.extend(struct.pack("<fff", float(v[0]), float(v[1]), float(v[2])))
            bv_idx = add_buffer_view(bytes(data), 34962)
            acc: dict = {
                "bufferView": bv_idx,
                "componentType": 5126,
                "count": len(vals),
                "type": "VEC3",
            }
            if compute_bounds and vals:
                acc["min"] = [min(v[i] for v in vals) for i in range(3)]
                acc["max"] = [max(v[i] for v in vals) for i in range(3)]
            idx = len(accessors)
            accessors.append(acc)
            return idx

        def add_vec2_accessor(vals: Sequence[Vec2]) -> int:
            data = bytearray()
            for v in vals:
                data.extend(struct.pack("<ff", float(v[0]), float(v[1])))
            bv_idx = add_buffer_view(bytes(data), 34962)
            idx = len(accessors)
            accessors.append({
                "bufferView": bv_idx,
                "componentType": 5126,
                "count": len(vals),
                "type": "VEC2",
            })
            return idx

        def add_scalar_float_accessor(vals: Sequence[float]) -> int:
            data = bytearray()
            for v in vals:
                data.extend(struct.pack("<f", float(v)))
            bv_idx = add_buffer_view(bytes(data))
            idx = len(accessors)
            accessors.append({
                "bufferView": bv_idx,
                "componentType": 5126,
                "count": len(vals),
                "type": "SCALAR",
                "min": [min(vals)],
                "max": [max(vals)],
            })
            return idx

        def add_index_accessor(indices: Sequence[int]) -> int:
            data = bytearray()
            for i in indices:
                data.extend(struct.pack("<I", int(i)))
            bv_idx = add_buffer_view(bytes(data), 34963)
            idx = len(accessors)
            accessors.append({
                "bufferView": bv_idx,
                "componentType": 5125,
                "count": len(indices),
                "type": "SCALAR",
                "min": [min(indices)],
                "max": [max(indices)],
            })
            return idx

        def visit_node(node: SceneNode) -> int:
            nonlocal total_tris
            n_idx = len(nodes)
            nd: dict = {"name": node.name}
            nodes.append(nd)
            node_index_by_name[node.name] = n_idx
            node_base_pos[node.name] = node.translation
            if node.translation != (0.0, 0.0, 0.0):
                nd["translation"] = [round(c, 5) for c in node.translation]
            if node.rotation_deg != (0.0, 0.0, 0.0):
                q = euler_xyz_to_quat(node.rotation_deg)
                nd["rotation"] = [round(c, 6) for c in q]
            if node.scale != (1.0, 1.0, 1.0):
                nd["scale"] = [round(c, 5) for c in node.scale]

            if node.primitives:
                prims = []
                for mesh, mat in node.primitives:
                    pos_acc = add_vec3_accessor(mesh.positions, True)
                    nrm_acc = add_vec3_accessor(mesh.normals, False)
                    uv_acc = add_vec2_accessor(mesh.uvs)
                    idx_acc = add_index_accessor(mesh.indices)
                    mat_idx = get_material_idx(mat)
                    total_tris += mesh.triangle_count()
                    prims.append({
                        "attributes": {"POSITION": pos_acc, "NORMAL": nrm_acc, "TEXCOORD_0": uv_acc},
                        "indices": idx_acc,
                        "material": mat_idx,
                    })
                m_idx = len(meshes)
                meshes.append({"name": node.name + "_Mesh", "primitives": prims})
                nd["mesh"] = m_idx

            if node.children:
                nd["children"] = [visit_node(ch) for ch in node.children]
            return n_idx

        root_idx = visit_node(self.root)

        gltf: dict = {
            "asset": {"version": "2.0", "generator": "CloudSwordChime ModelGen 1.0"},
            "scene": 0,
            "scenes": [{"name": self.root.name, "nodes": [root_idx]}],
            "nodes": nodes,
            "meshes": meshes,
            "materials": materials,
            "accessors": accessors,
            "bufferViews": buffer_views,
            "buffers": [],
        }
        if textures:
            gltf["samplers"] = [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}]
            gltf["textures"] = textures
            gltf["images"] = images

        # Optional gentle idle animation clip (compatible with Godot AnimationPlayer & external viewers)
        if self.add_idle_anim and self.anim_node_name in node_index_by_name:
            t_acc = add_scalar_float_accessor([0.0, 1.0, 2.0])
            bp = node_base_pos[self.anim_node_name]
            p_acc = add_vec3_accessor([(bp[0], bp[1], bp[2]), (bp[0], bp[1] + 0.035, bp[2]), (bp[0], bp[1], bp[2])], True)
            gltf["animations"] = [{
                "name": "Idle",
                "samplers": [{"input": t_acc, "output": p_acc, "interpolation": "LINEAR"}],
                "channels": [{"sampler": 0, "target": {"node": node_index_by_name[self.anim_node_name], "path": "translation"}}],
            }]

        # Track extensions used
        if any("extensions" in m for m in materials):
            gltf["extensionsUsed"] = ["KHR_materials_emissive_strength"]

        pad4_bin()
        gltf["buffers"] = [{"byteLength": len(bin_buf)}]

        json_bytes = json.dumps(gltf, separators=(",", ":"), ensure_ascii=True).encode("utf-8")
        json_pad = (4 - (len(json_bytes) % 4)) % 4
        json_chunk = json_bytes + (b" " * json_pad)

        total_len = 12 + 8 + len(json_chunk) + 8 + len(bin_buf)
        with open(out_path, "wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, total_len))
            f.write(struct.pack("<II", len(json_chunk), 0x4E4F534A))
            f.write(json_chunk)
            f.write(struct.pack("<II", len(bin_buf), 0x004E4942))
            f.write(bin_buf)

        # Compute overall world AABB height approximation
        min_y, max_y = _compute_tree_y_bounds(self.root, (0.0, 0.0, 0.0))
        return {
            "path": out_path,
            "bytes": total_len,
            "triangles": total_tris,
            "height": round(max_y - min_y, 3),
            "min_y": round(min_y, 3),
            "max_y": round(max_y, 3),
            "nodes": len(nodes),
            "textures": len(textures),
        }


def _compute_tree_y_bounds(node: SceneNode, parent_offset: Vec3) -> Tuple[float, float]:
    cur_off = v_add(parent_offset, node.translation)
    lo, hi = 1e9, -1e9
    for mesh, _ in node.primitives:
        if mesh.positions:
            mn, mx = mesh.bounds()
            lo = min(lo, mn[1] * node.scale[1] + cur_off[1])
            hi = max(hi, mx[1] * node.scale[1] + cur_off[1])
    for ch in node.children:
        clo, chi = _compute_tree_y_bounds(ch, cur_off)
        lo = min(lo, clo)
        hi = max(hi, chi)
    if lo > hi:
        return (0.0, 0.0)
    return (lo, hi)


def validate_glb(path: str) -> Tuple[bool, str]:
    """Verify GLB header, chunk alignment, JSON parseability, accessor bounds, and mesh presence."""
    if not os.path.exists(path):
        return False, "File missing"
    raw = open(path, "rb").read()
    if len(raw) < 28:
        return False, "File too small"
    magic, version, length = struct.unpack("<III", raw[:12])
    if magic != 0x46546C67:
        return False, f"Bad magic: {hex(magic)}"
    if version != 2:
        return False, f"Unsupported glTF version: {version}"
    if length != len(raw):
        return False, f"Header length {length} != actual {len(raw)}"
    j_len, j_type = struct.unpack("<II", raw[12:20])
    if j_type != 0x4E4F534A or j_len % 4 != 0:
        return False, "Invalid JSON chunk header/alignment"
    j_bytes = raw[20:20 + j_len]
    try:
        doc = json.loads(j_bytes.decode("utf-8").rstrip(" "))
    except Exception as e:
        return False, f"JSON parse error: {e}"
    bin_off = 20 + j_len
    b_len, b_type = struct.unpack("<II", raw[bin_off:bin_off + 8])
    if b_type != 0x004E4942 or b_len % 4 != 0:
        return False, "Invalid BIN chunk header/alignment"
    if bin_off + 8 + b_len != len(raw):
        return False, "BIN chunk exceeds file bounds"
    if not doc.get("meshes"):
        return False, "No meshes in GLB"
    for ai, acc in enumerate(doc.get("accessors", [])):
        if acc.get("type") == "VEC3" and "min" in acc:
            if len(acc["min"]) != 3 or len(acc["max"]) != 3:
                return False, f"Accessor {ai} invalid bounds"
    for bvi, bv in enumerate(doc.get("bufferViews", [])):
        if bv["byteOffset"] % 4 != 0:
            return False, f"BufferView {bvi} unaligned offset {bv['byteOffset']}"
        if bv["byteOffset"] + bv["byteLength"] > b_len:
            return False, f"BufferView {bvi} exceeds BIN length"
    return True, "OK"
