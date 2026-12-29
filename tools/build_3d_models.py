#!/usr/bin/env python3
"""Generate and validate all 31 custom glTF 2.0 (.glb) models for Cloud Sword Chime.

Usage:
    python3 tools/build_3d_models.py
"""

from __future__ import annotations

import os
import sys
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT_DIR))

from tools.model_gen import (
    build_architecture,
    build_bosses,
    build_characters,
    build_enemies,
)
from tools.model_gen.gltf_builder import validate_glb


def main() -> int:
    out_dir = str(ROOT_DIR / "assets" / "models")
    results = []
    results.extend(build_characters.generate_all(out_dir))
    results.extend(build_architecture.generate_all(out_dir))
    results.extend(build_enemies.generate_all(out_dir))
    results.extend(build_bosses.generate_all(out_dir))

    total_bytes = 0
    total_tris = 0
    failures = 0
    print(f"{'MODEL':<46} {'TRIS':>7} {'SIZE_KB':>8} {'HEIGHT':>7} {'NODES':>5} {'TEX':>3}  VALID")
    print("-" * 92)
    for info in results:
        p = info["path"]
        ok, msg = validate_glb(p)
        rel = os.path.relpath(p, str(ROOT_DIR))
        kb = info["bytes"] / 1024.0
        total_bytes += info["bytes"]
        total_tris += info["triangles"]
        status = "OK" if ok else f"FAIL: {msg}"
        if not ok:
            failures += 1
        print(
            f"{rel:<46} {info['triangles']:>7} {kb:>8.1f} {info['height']:>6.2f}m {info['nodes']:>5} {info['textures']:>3}  {status}"
        )

    print("-" * 92)
    print(
        f"Total models: {len(results)} | Triangles: {total_tris:,} | Size: {total_bytes / (1024 * 1024):.2f} MB | Failures: {failures}"
    )
    return 1 if failures > 0 else 0


if __name__ == "__main__":
    raise SystemExit(main())
