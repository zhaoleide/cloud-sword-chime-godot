"""Painterly cel-shaded PNG texture generators for Cloud Sword Chime 3D models.

Uses Pillow (PIL) + system Noto CJK fonts to produce crisp anime faces,
embroidered Hanfu robes, scalloped dragon scales, Chinese lamellar armor,
glazed ceramic roof tiles, lattice glow windows, and gilded calligraphy plaques.
"""

from __future__ import annotations

import io
import math
import os
from typing import Optional, Tuple

from PIL import Image, ImageDraw, ImageFilter, ImageFont

FONT_CANDIDATES = [
    "/usr/share/fonts/opentype/noto/NotoSerifCJK-Regular.ttc",
    "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc",
    "/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc",
]


def _load_cjk_font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    for path in FONT_CANDIDATES:
        if os.path.exists(path):
            try:
                return ImageFont.truetype(path, size=size, index=0)
            except Exception:
                continue
    return ImageFont.load_default()


def _hex(h: str, a: int = 255) -> Tuple[int, int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def _mix(c1: Tuple[int, int, int], c2: Tuple[int, int, int], t: float) -> Tuple[int, int, int]:
    t = max(0.0, min(1.0, t))
    return (
        int(c1[0] + (c2[0] - c1[0]) * t),
        int(c1[1] + (c2[1] - c1[1]) * t),
        int(c1[2] + (c2[2] - c1[2]) * t),
    )


def _to_png(img: Image.Image) -> bytes:
    buf = io.BytesIO()
    img.save(buf, format="PNG", optimize=True)
    return buf.getvalue()


def make_anime_face_tex(
    skin_hex: str = "#F7E1CC",
    eye_hex: str = "#226F70",
    brow_hex: str = "#1F262E",
    style: str = "hero",
    size: int = 384,
) -> bytes:
    """Paint a crisp stylized Xianxia anime face centered for add_sculpted_head() front UVs."""
    skin = _hex(skin_hex)[:3]
    eye = _hex(eye_hex)[:3]
    brow = _hex(brow_hex)[:3]
    img = Image.new("RGBA", (size, size), (*skin, 255))
    d = ImageDraw.Draw(img, "RGBA")

    # Subtle painterly face shading (soft warm blush & forehead gradient)
    shadow_skin = _mix(skin, (195, 138, 122), 0.25)
    blush = _mix(skin, (238, 126, 122), 0.36 if style == "fairy" else 0.20)
    for y in range(int(size * 0.68), size):
        t = (y - size * 0.68) / (size * 0.32)
        col = (*_mix(skin, shadow_skin, t * 0.35), 255)
        d.line([(0, y), (size, y)], fill=col)

    # Cheeks & soft eyelid shadows via proper alpha compositing (keeps base alpha = 255!)
    ov = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    do = ImageDraw.Draw(ov, "RGBA")
    for side in (-1, 1):
        cx = int(size * (0.5 + side * 0.165))
        cy = int(size * 0.56)
        rx, ry = int(size * 0.068), int(size * 0.032)
        do.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=(*blush, 95))
    img = Image.alpha_composite(img, ov)
    d = ImageDraw.Draw(img, "RGBA")

    # Anime eyes positioned at v≈0.44..0.52, u≈0.36 / 0.64
    eye_y = int(size * 0.455)
    eye_w = int(size * 0.088)
    eye_h = int(size * (0.060 if style == "fairy" else 0.050))
    ov_lid = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    dol = ImageDraw.Draw(ov_lid, "RGBA")
    for side in (-1, 1):
        cx = int(size * (0.5 + side * 0.132))
        dol.ellipse([cx - eye_w, eye_y - eye_h - 4, cx + eye_w, eye_y + int(eye_h * 0.55)], fill=(*shadow_skin, 110))
    img = Image.alpha_composite(img, ov_lid)
    d = ImageDraw.Draw(img, "RGBA")
    for side in (-1, 1):
        cx = int(size * (0.5 + side * 0.132))
        # Crisp white sclera
        d.ellipse([cx - eye_w, eye_y - int(eye_h * 0.85), cx + eye_w, eye_y + int(eye_h * 0.88)], fill=(252, 252, 255, 255))
        # Vertical-gradient almond iris
        ir_w = int(eye_w * 0.62)
        ir_h = int(eye_h * 0.88)
        top_iris = _mix(eye, (14, 18, 28), 0.55)
        bot_iris = _mix(eye, (220, 255, 248), 0.45)
        for ry in range(-ir_h, ir_h + 1):
            t = (ry + ir_h) / max(1, 2 * ir_h)
            span = int(ir_w * math.sqrt(max(0.0, 1.0 - (ry / max(1.0, float(ir_h))) ** 2)))
            col = _mix(top_iris, bot_iris, t ** 1.2)
            d.line([(cx - span, eye_y + ry), (cx + span, eye_y + ry)], fill=(*col, 255))
        # Dark pupil
        pw, ph = int(ir_w * 0.42), int(ir_h * 0.44)
        d.ellipse([cx - pw, eye_y - ph, cx + pw, eye_y + ph], fill=(16, 20, 28, 255))
        # Crisp twin catchlights
        hl1 = int(size * 0.017)
        d.ellipse([cx - int(ir_w * 0.52), eye_y - int(ir_h * 0.52), cx - int(ir_w * 0.52) + hl1 * 2, eye_y - int(ir_h * 0.52) + hl1 * 2], fill=(255, 255, 255, 255))
        hl2 = max(2, int(size * 0.008))
        d.ellipse([cx + int(ir_w * 0.24), eye_y + int(ir_h * 0.22), cx + int(ir_w * 0.24) + hl2 * 2, eye_y + int(ir_h * 0.22) + hl2 * 2], fill=(255, 255, 255, 255))
        # Bold tapered upper eyelash arch
        lash_pts = [
            (cx - side * int(eye_w * 0.92), eye_y + int(eye_h * 0.12)),
            (cx - side * int(eye_w * 0.45), eye_y - int(eye_h * 0.85)),
            (cx + side * int(eye_w * 0.35), eye_y - int(eye_h * 0.95)),
            (cx + side * int(eye_w * 1.18), eye_y - int(eye_h * 0.28)),
        ]
        d.line(lash_pts, fill=(22, 18, 24, 255), width=max(4, int(size * 0.018)))
        # Subtle lower lid accent
        d.line([
            (cx - side * int(eye_w * 0.5), eye_y + int(eye_h * 0.84)),
            (cx + side * int(eye_w * 0.5), eye_y + int(eye_h * 0.80)),
        ], fill=(*_mix(skin, shadow_skin, 0.7), 255), width=max(2, int(size * 0.006)))
        # Eyebrows
        brow_y = eye_y - int(eye_h * 1.55)
        brow_w = max(3, int(size * (0.018 if style == "smith" else 0.011)))
        tilt = -int(eye_h * 0.28) if style in ("hero", "smith") else int(eye_h * 0.08)
        d.line([
            (cx - side * int(eye_w * 0.9), brow_y + tilt),
            (cx + side * int(eye_w * 0.25), brow_y - int(eye_h * 0.22)),
            (cx + side * int(eye_w * 1.05), brow_y - tilt * 0.3),
        ], fill=(*brow, 255), width=brow_w)

    # Elder smile/wisdom lines
    if style == "elder":
        for side in (-1, 1):
            cx = int(size * (0.5 + side * 0.23))
            d.line([(cx, eye_y + 2), (cx + side * 12, eye_y + 9)], fill=(*_mix(skin, shadow_skin, 0.75), 255), width=2)
            d.line([(cx, eye_y + 10), (cx + side * 10, eye_y + 16)], fill=(*_mix(skin, shadow_skin, 0.65), 255), width=2)

    # Forehead ornaments
    if style == "fairy":
        # Crimson lotus huadian mark (花钿)
        fx, fy = size // 2, int(size * 0.305)
        d.polygon([(fx, fy - 14), (fx + 7, fy), (fx, fy + 10), (fx - 7, fy)], fill=(208, 48, 62, 255))
        d.polygon([(fx - 13, fy + 4), (fx - 4, fy - 4), (fx - 2, fy + 6)], fill=(224, 68, 78, 255))
        d.polygon([(fx + 13, fy + 4), (fx + 4, fy - 4), (fx + 2, fy + 6)], fill=(224, 68, 78, 255))
    elif style == "envoy":
        fx, fy = size // 2, int(size * 0.30)
        d.polygon([(fx, fy - 14), (fx + 6, fy), (fx, fy + 14), (fx - 6, fy)], fill=(235, 190, 74, 255))
        d.ellipse([fx - 3, fy - 3, fx + 3, fy + 3], fill=(255, 250, 210, 255))

    # Smith light stubble shading via alpha composite
    if style == "smith":
        ov_st = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        ImageDraw.Draw(ov_st, "RGBA").ellipse([int(size * 0.34), int(size * 0.62), int(size * 0.66), int(size * 0.80)], fill=(45, 38, 34, 48))
        img = Image.alpha_composite(img, ov_st)
        d = ImageDraw.Draw(img, "RGBA")

    # Delicate anime nose shadow + mouth
    nx, ny = size // 2, int(size * 0.565)
    d.polygon([(nx - 4, ny + 4), (nx + 4, ny - 6), (nx + 7, ny + 6)], fill=(*_mix(skin, shadow_skin, 0.72), 255))
    my = int(size * 0.655)
    if style == "fairy":
        d.ellipse([nx - 14, my - 5, nx + 14, my + 7], fill=(220, 108, 106, 255))
        d.line([(nx - 15, my + 1), (nx, my + 4), (nx + 15, my + 1)], fill=(152, 62, 62, 255), width=2)
    else:
        d.line([(nx - 18, my), (nx, my + 3), (nx + 18, my)], fill=(142, 78, 68, 255), width=3)

    return _to_png(img.convert("RGB"))


def make_robe_tex(
    base_hex: str,
    trim_hex: str,
    gold_hex: str = "#DFB34B",
    motif: str = "cloud",
    size: int = 384,
) -> bytes:
    """Paint traditional Hanfu silk fabric with ink-wash gradient, golden borders, and cloud/lotus motifs."""
    base = _hex(base_hex)[:3]
    trim = _hex(trim_hex)[:3]
    gold = _hex(gold_hex)[:3]
    dark_base = _mix(base, trim, 0.34)
    img = Image.new("RGBA", (size, size), (*base, 255))
    d = ImageDraw.Draw(img, "RGBA")

    # Vertical ink-wash gradient (darker toward lower hem)
    for y in range(size):
        t = (y / float(size)) ** 1.35
        col = _mix(base, dark_base, t * 0.68)
        d.line([(0, y), (size, y)], fill=(*col, 255))

    # Subtle vertical silk fold shading via alpha_composite (NEVER overwrite base alpha!)
    ov = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    do = ImageDraw.Draw(ov, "RGBA")
    for x in range(0, size, 2):
        wave = 0.5 + 0.5 * math.sin(x / float(size) * math.tau * 8.0)
        shade = int(wave * 24)
        do.line([(x, 0), (x, size)], fill=(255, 255, 255, shade), width=2)
    img = Image.alpha_composite(img, ov)
    d = ImageDraw.Draw(img, "RGBA")

    # Top trim collar band & lower hem brocade band
    d.rectangle([0, 0, size, int(size * 0.08)], fill=(*trim, 255))
    d.rectangle([0, int(size * 0.08), size, int(size * 0.105)], fill=(*gold, 255))
    d.rectangle([0, int(size * 0.84), size, size], fill=(*trim, 255))
    d.rectangle([0, int(size * 0.815), size, int(size * 0.842)], fill=(*gold, 255))
    d.rectangle([0, int(size * 0.945), size, int(size * 0.962)], fill=(*gold, 255))

    # Repeating motif along lower hem & scattered waist area
    step = size // 4
    for i in range(4):
        cx = int((i + 0.5) * step)
        cy = int(size * 0.89)
        if motif in ("cloud", "imperial", "constellation"):
            d.arc([cx - 26, cy - 12, cx + 8, cy + 16], 180, 380, fill=(*gold, 255), width=4)
            d.arc([cx - 4, cy - 18, cx + 28, cy + 14], 160, 360, fill=(*gold, 255), width=4)
            d.ellipse([cx - 8, cy - 2, cx + 12, cy + 10], outline=(*gold, 255), width=2)
        elif motif == "lotus":
            for a in (-35, 0, 35):
                ox = int(math.sin(math.radians(a)) * 16)
                d.ellipse([cx + ox - 8, cy - 14, cx + ox + 8, cy + 12], fill=(*gold, 255))
        elif motif == "crane":
            d.polygon([(cx - 18, cy), (cx + 2, cy - 14), (cx + 18, cy + 4), (cx, cy + 6)], fill=(*gold, 255))
        elif motif == "forge":
            d.rectangle([cx - 16, cy - 8, cx + 16, cy + 8], outline=(*gold, 255), width=3)
            d.line([(cx - 10, cy), (cx + 10, cy)], fill=(*gold, 255), width=3)
        elif motif == "ink_wash":
            ov_i = Image.new("RGBA", (size, size), (0, 0, 0, 0))
            ImageDraw.Draw(ov_i, "RGBA").ellipse([cx - 24, cy - 10, cx + 24, cy + 10], fill=(*trim, 140))
            img = Image.alpha_composite(img, ov_i)
            d = ImageDraw.Draw(img, "RGBA")
            d.arc([cx - 18, cy - 14, cx + 18, cy + 14], 0, 180, fill=(*gold, 255), width=3)

    if motif == "constellation":
        ov_c = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        dc = ImageDraw.Draw(ov_c, "RGBA")
        pts = [(int(size * (0.12 + 0.19 * i)), int(size * (0.35 + 0.12 * math.sin(i * 1.7)))) for i in range(5)]
        dc.line(pts, fill=(*gold, 195), width=2)
        for px, py in pts:
            dc.ellipse([px - 4, py - 4, px + 4, py + 4], fill=(255, 248, 200, 255))
        img = Image.alpha_composite(img, ov_c)
    elif motif == "ink_wash":
        ov_m = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        m_pts = [(0, int(size * 0.72))]
        for i in range(9):
            m_pts.append((int(i * size / 8), int(size * (0.58 - 0.14 * abs(math.sin(i * 1.1))))))
        m_pts.append((size, int(size * 0.72)))
        ImageDraw.Draw(ov_m, "RGBA").polygon(m_pts, fill=(*_mix(base, trim, 0.55), 130))
        img = Image.alpha_composite(img, ov_m)

    return _to_png(img.convert("RGB"))


def make_scale_tex(
    primary_hex: str,
    secondary_hex: str,
    accent_hex: str,
    size: int = 256,
) -> Tuple[bytes, bytes]:
    """Generate scalloped overlapping Eastern dragon scales + companion emissive vein map."""
    p = _hex(primary_hex)[:3]
    s = _hex(secondary_hex)[:3]
    a = _hex(accent_hex)[:3]
    img = Image.new("RGBA", (size, size), (*s, 255))
    emi = Image.new("RGBA", (size, size), (0, 0, 0, 255))
    d = ImageDraw.Draw(img, "RGBA")
    de = ImageDraw.Draw(emi, "RGBA")

    cols, rows = 8, 8
    cw, rh = size // cols, size // rows
    for ry in range(rows + 2):
        ox = (cw // 2) if (ry % 2 == 1) else 0
        for cx in range(-1, cols + 2):
            px = cx * cw + ox
            py = ry * rh - rh // 2
            d.ellipse([px - cw // 2, py - rh // 2, px + cw // 2, py + rh], fill=(*p, 255), outline=(*s, 255), width=2)
            # Cel highlight crescent
            d.arc([px - cw // 3, py - rh // 3, px + cw // 3, py + rh // 2], 200, 340, fill=(*_mix(p, (255, 255, 255), 0.35), 255), width=2)
            # Subtle glowing rim vein
            de.arc([px - cw // 2 + 2, py - rh // 2 + 2, px + cw // 2 - 2, py + rh - 2], 25, 155, fill=(*a, 255), width=2)
    return _to_png(img.convert("RGB")), _to_png(emi.convert("RGB"))


def make_armor_tex(
    metal_hex: str,
    trim_hex: str,
    glow_hex: str = "#FFD464",
    size: int = 256,
) -> Tuple[bytes, bytes]:
    """Generate layered lamellar Chinese shanwenjia (山文甲) armor + emissive rune mask."""
    m = _hex(metal_hex)[:3]
    t = _hex(trim_hex)[:3]
    g = _hex(glow_hex)[:3]
    dark = _mix(m, (15, 18, 22), 0.45)
    img = Image.new("RGBA", (size, size), (*dark, 255))
    emi = Image.new("RGBA", (size, size), (0, 0, 0, 255))
    d = ImageDraw.Draw(img, "RGBA")
    de = ImageDraw.Draw(emi, "RGBA")

    cols, rows = 6, 6
    cw, rh = size // cols, size // rows
    for ry in range(rows + 1):
        ox = cw // 2 if ry % 2 else 0
        for cx in range(-1, cols + 1):
            px = cx * cw + ox
            py = ry * rh
            pts = [
                (px, py - rh // 2),
                (px + cw // 2, py),
                (px, py + rh // 2),
                (px - cw // 2, py),
            ]
            d.polygon(pts, fill=(*m, 255), outline=(*t, 255))
            d.line([(px - cw // 3, py - 2), (px, py - rh // 3), (px + cw // 3, py - 2)], fill=(*_mix(m, (255, 255, 255), 0.42), 255), width=2)
    # Central decorative rune band
    d.rectangle([0, size // 2 - 10, size, size // 2 + 10], fill=(*t, 255))
    for i in range(6):
        rx = int((i + 0.5) * size / 6)
        de.ellipse([rx - 5, size // 2 - 5, rx + 5, size // 2 + 5], fill=(*g, 255))
        d.ellipse([rx - 4, size // 2 - 4, rx + 4, size // 2 + 4], fill=(*g, 255))
    return _to_png(img.convert("RGB")), _to_png(emi.convert("RGB"))


def make_roof_tile_tex(tile_hex: str = "#186A6B", ridge_hex: str = "#0E4244", size: int = 256) -> bytes:
    """Fluted glazed cylindrical ceramic roof tiles (筒瓦)."""
    t = _hex(tile_hex)[:3]
    r = _hex(ridge_hex)[:3]
    hi = _mix(t, (230, 250, 245), 0.28)
    img = Image.new("RGBA", (size, size), (*t, 255))
    d = ImageDraw.Draw(img, "RGBA")
    cols = 12
    cw = size / float(cols)
    for c in range(cols):
        x0 = int(c * cw)
        x1 = int((c + 1) * cw)
        mid = (x0 + x1) // 2
        d.rectangle([x0, 0, x1, size], fill=(*r, 255))
        d.rectangle([x0 + 2, 0, x1 - 2, size], fill=(*t, 255))
        d.rectangle([mid - 2, 0, mid + 2, size], fill=(*hi, 255))
    # Horizontal overlapping tile courses
    rows = 8
    rh = size / float(rows)
    for rr in range(rows):
        y = int(rr * rh)
        d.line([(0, y), (size, y)], fill=(*_mix(t, r, 0.85), 255), width=3)
        d.line([(0, y + 3), (size, y + 3)], fill=(*_mix(t, hi, 0.45), 255), width=2)
    return _to_png(img.convert("RGB"))


def make_lattice_window_tex(wood_hex: str = "#6B2A1E", glow_hex: str = "#FFE19B", size: int = 256) -> Tuple[bytes, bytes]:
    """Traditional Chinese wooden lattice muntins (格扇窗棂) over warm glowing paper."""
    w = _hex(wood_hex)[:3]
    g = _hex(glow_hex)[:3]
    img = Image.new("RGBA", (size, size), (*g, 255))
    emi = Image.new("RGBA", (size, size), (*g, 255))
    d = ImageDraw.Draw(img, "RGBA")
    de = ImageDraw.Draw(emi, "RGBA")

    # Subtle paper glow gradient
    for y in range(size):
        t = abs((y / float(size)) - 0.5) * 2.0
        col = _mix(g, _mix(g, (220, 145, 70), 0.35), t)
        d.line([(0, y), (size, y)], fill=(*col, 255))
        de.line([(0, y), (size, y)], fill=(*col, 255))

    # Outer wooden frame
    bw = 18
    d.rectangle([0, 0, size, bw], fill=(*w, 255))
    d.rectangle([0, size - bw, size, size], fill=(*w, 255))
    d.rectangle([0, 0, bw, size], fill=(*w, 255))
    d.rectangle([size - bw, 0, size, size], fill=(*w, 255))
    de.rectangle([0, 0, size, bw], fill=(0, 0, 0, 255))
    de.rectangle([0, size - bw, size, size], fill=(0, 0, 0, 255))
    de.rectangle([0, 0, bw, size], fill=(0, 0, 0, 255))
    de.rectangle([size - bw, 0, size, size], fill=(0, 0, 0, 255))

    # Inner lattice grid
    for i in range(1, 4):
        p = int(i * size / 4)
        d.rectangle([p - 5, 0, p + 5, size], fill=(*w, 255))
        d.rectangle([0, p - 5, size, p + 5], fill=(*w, 255))
        de.rectangle([p - 5, 0, p + 5, size], fill=(0, 0, 0, 255))
        de.rectangle([0, p - 5, size, p + 5], fill=(0, 0, 0, 255))
    # Corner diamond muntins
    c = size // 2
    d.polygon([(c, 36), (size - 36, c), (c, size - 36), (36, c)], outline=(*w, 255), width=8)
    de.polygon([(c, 36), (size - 36, c), (c, size - 36), (36, c)], outline=(0, 0, 0, 255), width=8)
    return _to_png(img.convert("RGB")), _to_png(emi.convert("RGB"))


def make_plaque_tex(
    text: str,
    bg_hex: str = "#1C2A2E",
    gold_hex: str = "#F0CA60",
    border_hex: str = "#C89B38",
    width: int = 512,
    height: int = 160,
) -> bytes:
    """Lacquered wooden plaque with gilded border and crisp centered Songti calligraphy."""
    bg = _hex(bg_hex)[:3]
    gold = _hex(gold_hex)[:3]
    border = _hex(border_hex)[:3]
    img = Image.new("RGBA", (width, height), (*bg, 255))
    d = ImageDraw.Draw(img, "RGBA")

    # Wood lacquer vignette
    d.rectangle([8, 8, width - 9, height - 9], outline=(*border, 255), width=10)
    d.rectangle([20, 20, width - 21, height - 21], outline=(*gold, 255), width=3)
    for cx, cy in ((28, 28), (width - 28, 28), (28, height - 28), (width - 28, height - 28)):
        d.ellipse([cx - 8, cy - 8, cx + 8, cy + 8], fill=(*gold, 255))

    font_size = int(height * 0.56)
    font = _load_cjk_font(font_size)
    bbox = d.textbbox((0, 0), text, font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    tx = (width - tw) // 2 - bbox[0]
    ty = (height - th) // 2 - bbox[1]
    # Soft dark drop shadow + crisp gilded lettering
    d.text((tx + 3, ty + 3), text, font=font, fill=(10, 8, 6, 255))
    d.text((tx, ty), text, font=font, fill=(*gold, 255))
    return _to_png(img.convert("RGB"))


def make_marble_tex(base_hex: str = "#ECE8DC", vein_hex: str = "#C7C2B4", size: int = 256) -> bytes:
    """Carved white jade / marble plinth stone."""
    b = _hex(base_hex)[:3]
    v = _hex(vein_hex)[:3]
    img = Image.new("RGBA", (size, size), (*b, 255))
    d = ImageDraw.Draw(img, "RGBA")
    for y in range(0, size, 64):
        d.line([(0, y), (size, y)], fill=(*_mix(b, v, 0.72), 255), width=3)
        ox = 32 if (y // 64) % 2 else 0
        for x in range(ox, size, 64):
            d.line([(x, y), (x, y + 64)], fill=(*_mix(b, v, 0.62), 255), width=2)
    # Subtle painterly stone veins
    for i in range(6):
        pts = [(int(size * k / 5), int(size * ((i * 0.17 + 0.08 * math.sin(k + i)) % 1.0))) for k in range(6)]
        d.line(pts, fill=(*_mix(b, v, 0.38), 255), width=2)
    return _to_png(img.convert("RGB"))


def make_blade_tex(blade_hex: str = "#9CF2E8", rune_hex: str = "#E6FFFC", size: int = 256) -> Tuple[bytes, bytes]:
    """Steel/jade sword blade texture with glowing central fuller rune strip."""
    b = _hex(blade_hex)[:3]
    edge = _mix(b, (255, 255, 255), 0.55)
    core = _mix(b, (22, 62, 68), 0.35)
    r = _hex(rune_hex)[:3]
    img = Image.new("RGBA", (size, size), (*b, 255))
    emi = Image.new("RGBA", (size, size), (0, 0, 0, 255))
    d = ImageDraw.Draw(img, "RGBA")
    de = ImageDraw.Draw(emi, "RGBA")
    for x in range(size):
        dist = abs((x / float(size)) - 0.5) * 2.0  # 0 at center spine, 1 at edge
        col = _mix(core, edge, dist ** 0.75)
        d.line([(x, 0), (x, size)], fill=(*col, 255))
    # Central glowing fuller rune strip
    d.rectangle([size // 2 - 10, 24, size // 2 + 10, size - 24], fill=(*r, 255))
    de.rectangle([size // 2 - 8, 30, size // 2 + 8, size - 30], fill=(*r, 255))
    for y in range(44, size - 44, 34):
        d.polygon([(size // 2, y - 9), (size // 2 + 12, y), (size // 2, y + 9), (size // 2 - 12, y)], fill=(255, 255, 255, 255))
        de.polygon([(size // 2, y - 9), (size // 2 + 12, y), (size // 2, y + 9), (size // 2 - 12, y)], fill=(*r, 255))
    return _to_png(img.convert("RGB")), _to_png(emi.convert("RGB"))


def make_fur_tex(base_hex: str = "#2F8A8C", tip_hex: str = "#A8FAF0", size: int = 256) -> bytes:
    """Stylized cel-shaded wolf fur strokes."""
    b = _hex(base_hex)[:3]
    t = _hex(tip_hex)[:3]
    dark = _mix(b, (18, 28, 36), 0.45)
    img = Image.new("RGBA", (size, size), (*b, 255))
    d = ImageDraw.Draw(img, "RGBA")
    for y in range(0, size, 16):
        ox = 12 if (y // 16) % 2 else 0
        for x in range(ox, size, 24):
            d.polygon([(x, y), (x + 12, y + 26), (x + 24, y)], fill=(*_mix(b, dark, ((x + y) % 48) / 80.0), 255))
            d.line([(x + 6, y + 4), (x + 12, y + 22)], fill=(*_mix(b, t, 0.48), 255), width=2)
    return _to_png(img.convert("RGB"))
