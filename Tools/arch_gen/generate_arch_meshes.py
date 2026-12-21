#!/usr/bin/env python3
"""
M14 - The Waves UE 5.9 Photorealistic Reconstruction
High-detail procedural 3D architectural & vehicle mesh generator (.glb / glTF 2.0).

Outputs multi-material, UV-mapped, normal-mapped-ready glTF 2.0 binary (.glb) meshes
in standard glTF meter units (Y-up, right-handed) which UE 5.9 Interchange automatically
converts to Z-up centimeters with Nanite support.

Zero external Python dependencies (uses only stdlib: math, struct, json, os, random).
"""

import json
import math
import os
import random
import struct
from typing import Dict, List, Tuple

PROJECT_DIR = os.path.dirname(os.path.dirname(os.path.dirname(os.path.realpath(__file__))))
OUT_ARCH_DIR = os.path.join(PROJECT_DIR, "RawAssets", "Architecture")
OUT_VEH_DIR = os.path.join(PROJECT_DIR, "RawAssets", "Vehicles")

# ---------------------------------------------------------------------------
# PBR Material Palette (slot names preserved on UE5 StaticMesh import)
# ---------------------------------------------------------------------------
MATERIAL_DEFS: Dict[str, dict] = {
    "Concrete": {
        "baseColorFactor": [0.46, 0.47, 0.48, 1.0],
        "metallicFactor": 0.0,
        "roughnessFactor": 0.72,
    },
    "ConcreteWeathered": {
        "baseColorFactor": [0.34, 0.35, 0.34, 1.0],
        "metallicFactor": 0.0,
        "roughnessFactor": 0.68,
    },
    "FacadeCladding": {
        "baseColorFactor": [0.68, 0.71, 0.74, 1.0],
        "metallicFactor": 0.15,
        "roughnessFactor": 0.42,
    },
    "KowloonPlaster": {
        "baseColorFactor": [0.52, 0.50, 0.46, 1.0],
        "metallicFactor": 0.0,
        "roughnessFactor": 0.78,
    },
    "KowloonTile": {
        "baseColorFactor": [0.44, 0.47, 0.45, 1.0],
        "metallicFactor": 0.05,
        "roughnessFactor": 0.48,
    },
    "GlassWindow": {
        "baseColorFactor": [0.10, 0.15, 0.19, 1.0],
        "metallicFactor": 0.15,
        "roughnessFactor": 0.08,
    },
    "GlassBalcony": {
        "baseColorFactor": [0.14, 0.22, 0.26, 1.0],
        "metallicFactor": 0.10,
        "roughnessFactor": 0.10,
    },
    "DarkMetalMullion": {
        "baseColorFactor": [0.14, 0.15, 0.17, 1.0],
        "metallicFactor": 0.82,
        "roughnessFactor": 0.34,
    },
    "SteelCable": {
        "baseColorFactor": [0.38, 0.40, 0.43, 1.0],
        "metallicFactor": 0.88,
        "roughnessFactor": 0.28,
    },
    "CorrugatedMetal": {
        "baseColorFactor": [0.36, 0.33, 0.31, 1.0],
        "metallicFactor": 0.65,
        "roughnessFactor": 0.58,
    },
    "DarkRedSteel": {
        "baseColorFactor": [0.42, 0.09, 0.08, 1.0],
        "metallicFactor": 0.75,
        "roughnessFactor": 0.40,
    },
    "LitInteriorWarm": {
        "baseColorFactor": [0.95, 0.78, 0.52, 1.0],
        "metallicFactor": 0.0,
        "roughnessFactor": 0.40,
        "emissiveFactor": [0.95, 0.68, 0.34],
    },
    "LitInteriorCool": {
        "baseColorFactor": [0.72, 0.86, 0.96, 1.0],
        "metallicFactor": 0.0,
        "roughnessFactor": 0.40,
        "emissiveFactor": [0.55, 0.76, 0.92],
    },
    "HelipadConcrete": {
        "baseColorFactor": [0.28, 0.30, 0.32, 1.0],
        "metallicFactor": 0.0,
        "roughnessFactor": 0.65,
    },
    "AsphaltRoad": {
        "baseColorFactor": [0.16, 0.17, 0.18, 1.0],
        "metallicFactor": 0.0,
        "roughnessFactor": 0.32,
    },
    "InteriorWallPlaster": {
        "baseColorFactor": [0.78, 0.76, 0.73, 1.0],
        "metallicFactor": 0.0,
        "roughnessFactor": 0.82,
    },
    "ApartmentCarpet": {
        "baseColorFactor": [0.18, 0.19, 0.21, 1.0],
        "metallicFactor": 0.0,
        "roughnessFactor": 0.92,
    },
    "CeilingPlaster": {
        "baseColorFactor": [0.84, 0.83, 0.81, 1.0],
        "metallicFactor": 0.0,
        "roughnessFactor": 0.85,
    },
    "BaseboardWood": {
        "baseColorFactor": [0.32, 0.23, 0.16, 1.0],
        "metallicFactor": 0.0,
        "roughnessFactor": 0.52,
    },
    "WindowSillStone": {
        "baseColorFactor": [0.58, 0.57, 0.55, 1.0],
        "metallicFactor": 0.0,
        "roughnessFactor": 0.36,
    },
    "ExteriorConcrete": {
        "baseColorFactor": [0.42, 0.43, 0.44, 1.0],
        "metallicFactor": 0.0,
        "roughnessFactor": 0.72,
    },
    "ShopAwning": {
        "baseColorFactor": [0.18, 0.32, 0.28, 1.0],
        "metallicFactor": 0.05,
        "roughnessFactor": 0.74,
    },
    "ACUnitCasing": {
        "baseColorFactor": [0.64, 0.63, 0.60, 1.0],
        "metallicFactor": 0.25,
        "roughnessFactor": 0.55,
    },
    "LampEmissive": {
        "baseColorFactor": [1.0, 0.90, 0.72, 1.0],
        "metallicFactor": 0.0,
        "roughnessFactor": 0.20,
        "emissiveFactor": [1.0, 0.85, 0.60],
    },
    # Vehicle materials
    "VehiclePaint": {
        "baseColorFactor": [0.22, 0.26, 0.32, 1.0],
        "metallicFactor": 0.72,
        "roughnessFactor": 0.20,
    },
    "VehiclePaintWhite": {
        "baseColorFactor": [0.80, 0.81, 0.82, 1.0],
        "metallicFactor": 0.25,
        "roughnessFactor": 0.28,
    },
    "VehicleGlass": {
        "baseColorFactor": [0.06, 0.09, 0.12, 1.0],
        "metallicFactor": 0.10,
        "roughnessFactor": 0.06,
    },
    "VehicleTrim": {
        "baseColorFactor": [0.10, 0.10, 0.11, 1.0],
        "metallicFactor": 0.20,
        "roughnessFactor": 0.52,
    },
    "TireRubber": {
        "baseColorFactor": [0.07, 0.07, 0.08, 1.0],
        "metallicFactor": 0.0,
        "roughnessFactor": 0.78,
    },
    "WheelAlloy": {
        "baseColorFactor": [0.72, 0.74, 0.76, 1.0],
        "metallicFactor": 0.90,
        "roughnessFactor": 0.22,
    },
    "HeadlightEmissive": {
        "baseColorFactor": [1.0, 0.96, 0.86, 1.0],
        "metallicFactor": 0.0,
        "roughnessFactor": 0.10,
        "emissiveFactor": [1.0, 0.95, 0.82],
    },
    "TaillightEmissive": {
        "baseColorFactor": [0.95, 0.10, 0.08, 1.0],
        "metallicFactor": 0.0,
        "roughnessFactor": 0.15,
        "emissiveFactor": [1.0, 0.08, 0.05],
    },
}


# ---------------------------------------------------------------------------
# Vector math helpers
# ---------------------------------------------------------------------------
def v_sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def v_add(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def v_scale(a, s):
    return (a[0] * s, a[1] * s, a[2] * s)


def v_cross(a, b):
    return (
        a[1] * b[2] - a[2] * b[1],
        a[2] * b[0] - a[0] * b[2],
        a[0] * b[1] - a[1] * b[0],
    )


def v_dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def v_norm(a):
    l = math.sqrt(a[0] * a[0] + a[1] * a[1] + a[2] * a[2])
    if l < 1e-9:
        return (0.0, 1.0, 0.0)
    return (a[0] / l, a[1] / l, a[2] / l)


# ---------------------------------------------------------------------------
# Multi-material Mesh Builder + Binary glTF 2.0 (.glb) Exporter
# ---------------------------------------------------------------------------
class MeshBuilder:
    def __init__(self, name: str):
        self.name = name
        # mat_name -> {pos: [(x,y,z)], norm: [(x,y,z)], uv: [(u,v)], idx: [int]}
        self.parts: Dict[str, dict] = {}

    def _part(self, mat: str) -> dict:
        if mat not in self.parts:
            self.parts[mat] = {"pos": [], "norm": [], "uv": [], "idx": []}
        return self.parts[mat]

    def add_tri(self, mat: str, p0, p1, p2, uv0=None, uv1=None, uv2=None, n0=None, n1=None, n2=None):
        part = self._part(mat)
        if n0 is None or n1 is None or n2 is None:
            fn = v_norm(v_cross(v_sub(p1, p0), v_sub(p2, p0)))
            n0 = n1 = n2 = fn
        if uv0 is None:
            uv0 = (0.0, 0.0)
            uv1 = (1.0, 0.0)
            uv2 = (1.0, 1.0)
        base = len(part["pos"])
        part["pos"].extend([p0, p1, p2])
        part["norm"].extend([n0, n1, n2])
        part["uv"].extend([uv0, uv1, uv2])
        part["idx"].extend([base, base + 1, base + 2])

    def add_quad(self, mat: str, p0, p1, p2, p3, uv_scale: float = 0.25, uvs=None, normals=None):
        """Add counter-clockwise quad p0->p1->p2->p3 (outward normal = (p1-p0)x(p2-p0))."""
        if normals is None:
            fn = v_norm(v_cross(v_sub(p1, p0), v_sub(p2, p0)))
            n0 = n1 = n2 = n3 = fn
        else:
            n0, n1, n2, n3 = normals
        if uvs is None:
            e1 = v_sub(p1, p0)
            e2 = v_sub(p3, p0)
            w = math.sqrt(v_dot(e1, e1)) * uv_scale
            h = math.sqrt(v_dot(e2, e2)) * uv_scale
            uv0, uv1, uv2, uv3 = (0.0, 0.0), (w, 0.0), (w, h), (0.0, h)
        else:
            uv0, uv1, uv2, uv3 = uvs
        part = self._part(mat)
        base = len(part["pos"])
        part["pos"].extend([p0, p1, p2, p3])
        part["norm"].extend([n0, n1, n2, n3])
        part["uv"].extend([uv0, uv1, uv2, uv3])
        part["idx"].extend([base, base + 1, base + 2, base, base + 2, base + 3])

    def add_box(
        self,
        mat: str,
        x0: float,
        y0: float,
        z0: float,
        x1: float,
        y1: float,
        z1: float,
        uv_scale: float = 0.25,
        skip_faces: Tuple[str, ...] = (),
    ):
        """Axis-aligned box from (x0,y0,z0) to (x1,y1,z1) with outward normals."""
        if x0 > x1:
            x0, x1 = x1, x0
        if y0 > y1:
            y0, y1 = y1, y0
        if z0 > z1:
            z0, z1 = z1, z0
        # 8 corners
        c000 = (x0, y0, z0)
        c100 = (x1, y0, z0)
        c110 = (x1, y1, z0)
        c010 = (x0, y1, z0)
        c001 = (x0, y0, z1)
        c101 = (x1, y0, z1)
        c111 = (x1, y1, z1)
        c011 = (x0, y1, z1)
        if "+z" not in skip_faces:
            self.add_quad(mat, c001, c101, c111, c011, uv_scale)
        if "-z" not in skip_faces:
            self.add_quad(mat, c100, c000, c010, c110, uv_scale)
        if "+x" not in skip_faces:
            self.add_quad(mat, c101, c100, c110, c111, uv_scale)
        if "-x" not in skip_faces:
            self.add_quad(mat, c000, c001, c011, c010, uv_scale)
        if "+y" not in skip_faces:
            self.add_quad(mat, c011, c111, c110, c010, uv_scale)
        if "-y" not in skip_faces:
            self.add_quad(mat, c000, c100, c101, c001, uv_scale)

    def add_prism(
        self,
        mat: str,
        poly_xz: List[Tuple[float, float]],
        y0: float,
        y1: float,
        uv_scale: float = 0.25,
        cap_top: bool = True,
        cap_bottom: bool = True,
        smooth_sides: bool = False,
    ):
        """Extrude a CCW XZ polygon from y0 to y1 (CCW when viewed from +Y means x->z right-handed;
        actually in right-handed Y-up, (p1-p0)x(up) points outward when polygon is CW in (x,z),
        so we accept CCW in standard math (x right, z down -> i.e. angle increasing from +x toward -z).
        We auto-orient based on signed area so outward normals are always guaranteed!"""
        n = len(poly_xz)
        if n < 3:
            return
        # Signed area in (x, z): sum(x_i * z_{i+1} - x_{i+1} * z_i)
        # For outward normal on (p_i -> p_{i+1} -> up), we need cross((dx,0,dz),(0,1,0)) = (-dz, 0, dx)
        # to point outward. That happens when polygon is CW in (x, z) (signed area < 0).
        area2 = 0.0
        for i in range(n):
            x0, z0 = poly_xz[i]
            x1, z1 = poly_xz[(i + 1) % n]
            area2 += x0 * z1 - x1 * z0
        pts = list(poly_xz)
        if area2 > 0:
            pts.reverse()

        # Side quads
        cx = sum(p[0] for p in pts) / n
        cz = sum(p[1] for p in pts) / n
        for i in range(n):
            x0, z0 = pts[i]
            x1, z1 = pts[(i + 1) % n]
            p0 = (x0, y0, z0)
            p1 = (x1, y0, z1)
            p2 = (x1, y1, z1)
            p3 = (x0, y1, z0)
            if smooth_sides:
                n0 = v_norm((x0 - cx, 0.0, z0 - cz))
                n1 = v_norm((x1 - cx, 0.0, z1 - cz))
                self.add_quad(mat, p0, p1, p2, p3, uv_scale, normals=(n0, n1, n1, n0))
            else:
                self.add_quad(mat, p0, p1, p2, p3, uv_scale)

        # Caps (fan from centroid — works for convex & star-shaped polygons)
        if cap_top:
            center = (cx, y1, cz)
            for i in range(n):
                x0, z0 = pts[i]
                x1, z1 = pts[(i + 1) % n]
                # Normal +Y: cross((x1-cx,0,z1-cz), (x0-cx,0,z0-cz)) -> +Y when CW in XZ
                self.add_tri(
                    mat,
                    center,
                    (x1, y1, z1),
                    (x0, y1, z0),
                    (cx * uv_scale, cz * uv_scale),
                    (x1 * uv_scale, z1 * uv_scale),
                    (x0 * uv_scale, z0 * uv_scale),
                    (0.0, 1.0, 0.0),
                    (0.0, 1.0, 0.0),
                    (0.0, 1.0, 0.0),
                )
        if cap_bottom:
            center = (cx, y0, cz)
            for i in range(n):
                x0, z0 = pts[i]
                x1, z1 = pts[(i + 1) % n]
                self.add_tri(
                    mat,
                    center,
                    (x0, y0, z0),
                    (x1, y0, z1),
                    (cx * uv_scale, cz * uv_scale),
                    (x0 * uv_scale, z0 * uv_scale),
                    (x1 * uv_scale, z1 * uv_scale),
                    (0.0, -1.0, 0.0),
                    (0.0, -1.0, 0.0),
                    (0.0, -1.0, 0.0),
                )

    def add_cylinder(
        self,
        mat: str,
        p_start: Tuple[float, float, float],
        p_end: Tuple[float, float, float],
        r0: float,
        r1: float = None,
        segs: int = 12,
        cap_start: bool = True,
        cap_end: bool = True,
        uv_scale: float = 1.0,
    ):
        """Arbitrary-axis smooth cylinder/frustum between p_start and p_end."""
        if r1 is None:
            r1 = r0
        axis = v_sub(p_end, p_start)
        length = math.sqrt(v_dot(axis, axis))
        if length < 1e-6:
            return
        d = v_scale(axis, 1.0 / length)
        ref = (0.0, 1.0, 0.0) if abs(d[1]) < 0.9 else (1.0, 0.0, 0.0)
        u = v_norm(v_cross(d, ref))
        v = v_cross(d, u)

        ring0 = []
        ring1 = []
        norms = []
        for i in range(segs):
            ang = 2.0 * math.pi * i / segs
            ca, sa = math.cos(ang), math.sin(ang)
            radial = v_add(v_scale(u, ca), v_scale(v, sa))
            norms.append(radial)
            ring0.append(v_add(p_start, v_scale(radial, r0)))
            ring1.append(v_add(p_end, v_scale(radial, r1)))

        for i in range(segs):
            j = (i + 1) % segs
            u0 = (i / segs) * 2.0 * math.pi * r0 * uv_scale
            u1 = ((i + 1) / segs) * 2.0 * math.pi * r0 * uv_scale
            v1 = length * uv_scale
            self.add_quad(
                mat,
                ring0[i],
                ring0[j],
                ring1[j],
                ring1[i],
                uvs=((u0, 0.0), (u1, 0.0), (u1, v1), (u0, v1)),
                normals=(norms[i], norms[j], norms[j], norms[i]),
            )

        if cap_start:
            nd = v_scale(d, -1.0)
            for i in range(segs):
                j = (i + 1) % segs
                self.add_tri(mat, p_start, ring0[j], ring0[i], n0=nd, n1=nd, n2=nd)
        if cap_end:
            for i in range(segs):
                j = (i + 1) % segs
                self.add_tri(mat, p_end, ring1[i], ring1[j], n0=d, n1=d, n2=d)

    def stats(self) -> Tuple[int, int, List[str]]:
        verts = sum(len(p["pos"]) for p in self.parts.values())
        tris = sum(len(p["idx"]) // 3 for p in self.parts.values())
        return verts, tris, list(self.parts.keys())

    def export_glb(self, filepath: str):
        os.makedirs(os.path.dirname(filepath), exist_ok=True)
        bin_chunks = bytearray()
        buffer_views = []
        accessors = []
        materials = []
        primitives = []

        def align4():
            rem = len(bin_chunks) % 4
            if rem:
                bin_chunks.extend(b"\x00" * (4 - rem))

        def push_vec3(data: List[Tuple[float, float, float]], compute_minmax=False) -> int:
            align4()
            offset = len(bin_chunks)
            raw = bytearray()
            for x, y, z in data:
                raw.extend(struct.pack("<fff", float(x), float(y), float(z)))
            bin_chunks.extend(raw)
            bv_idx = len(buffer_views)
            buffer_views.append(
                {
                    "buffer": 0,
                    "byteOffset": offset,
                    "byteLength": len(raw),
                    "target": 34962,  # ARRAY_BUFFER
                }
            )
            acc = {
                "bufferView": bv_idx,
                "componentType": 5126,  # FLOAT
                "count": len(data),
                "type": "VEC3",
            }
            if compute_minmax and data:
                acc["min"] = [
                    float(min(p[0] for p in data)),
                    float(min(p[1] for p in data)),
                    float(min(p[2] for p in data)),
                ]
                acc["max"] = [
                    float(max(p[0] for p in data)),
                    float(max(p[1] for p in data)),
                    float(max(p[2] for p in data)),
                ]
            acc_idx = len(accessors)
            accessors.append(acc)
            return acc_idx

        def push_vec2(data: List[Tuple[float, float]]) -> int:
            align4()
            offset = len(bin_chunks)
            raw = bytearray()
            for u, v in data:
                raw.extend(struct.pack("<ff", float(u), float(v)))
            bin_chunks.extend(raw)
            bv_idx = len(buffer_views)
            buffer_views.append(
                {
                    "buffer": 0,
                    "byteOffset": offset,
                    "byteLength": len(raw),
                    "target": 34962,
                }
            )
            acc_idx = len(accessors)
            accessors.append(
                {
                    "bufferView": bv_idx,
                    "componentType": 5126,
                    "count": len(data),
                    "type": "VEC2",
                }
            )
            return acc_idx

        def push_indices(indices: List[int]) -> int:
            align4()
            offset = len(bin_chunks)
            raw = bytearray()
            for idx in indices:
                raw.extend(struct.pack("<I", idx))
            bin_chunks.extend(raw)
            bv_idx = len(buffer_views)
            buffer_views.append(
                {
                    "buffer": 0,
                    "byteOffset": offset,
                    "byteLength": len(raw),
                    "target": 34963,  # ELEMENT_ARRAY_BUFFER
                }
            )
            acc_idx = len(accessors)
            accessors.append(
                {
                    "bufferView": bv_idx,
                    "componentType": 5125,  # UNSIGNED_INT
                    "count": len(indices),
                    "type": "SCALAR",
                    "min": [0],
                    "max": [max(indices) if indices else 0],
                }
            )
            return acc_idx

        for mat_name, part in self.parts.items():
            if not part["idx"]:
                continue
            mdef = MATERIAL_DEFS.get(
                mat_name,
                {"baseColorFactor": [0.5, 0.5, 0.5, 1.0], "metallicFactor": 0.0, "roughnessFactor": 0.7},
            )
            mat_idx = len(materials)
            mat_json = {
                "name": mat_name,
                "pbrMetallicRoughness": {
                    "baseColorFactor": mdef["baseColorFactor"],
                    "metallicFactor": mdef["metallicFactor"],
                    "roughnessFactor": mdef["roughnessFactor"],
                },
                "doubleSided": False,
            }
            if "emissiveFactor" in mdef:
                mat_json["emissiveFactor"] = mdef["emissiveFactor"]
            materials.append(mat_json)

            pos_acc = push_vec3(part["pos"], compute_minmax=True)
            norm_acc = push_vec3(part["norm"], compute_minmax=False)
            uv_acc = push_vec2(part["uv"])
            idx_acc = push_indices(part["idx"])

            primitives.append(
                {
                    "attributes": {
                        "POSITION": pos_acc,
                        "NORMAL": norm_acc,
                        "TEXCOORD_0": uv_acc,
                    },
                    "indices": idx_acc,
                    "material": mat_idx,
                    "mode": 4,  # TRIANGLES
                }
            )

        align4()
        gltf = {
            "asset": {"version": "2.0", "generator": "TheWaves-M14-ArchGen"},
            "scene": 0,
            "scenes": [{"name": self.name, "nodes": [0]}],
            "nodes": [{"name": self.name, "mesh": 0}],
            "meshes": [{"name": self.name, "primitives": primitives}],
            "materials": materials,
            "accessors": accessors,
            "bufferViews": buffer_views,
            "buffers": [{"byteLength": len(bin_chunks)}],
        }
        json_bytes = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
        while len(json_bytes) % 4 != 0:
            json_bytes += b" "

        total_len = 12 + 8 + len(json_bytes) + 8 + len(bin_chunks)
        header = struct.pack("<III", 0x46546C67, 2, total_len)  # 'glTF', v2
        json_hdr = struct.pack("<II", len(json_bytes), 0x4E4F534A)  # 'JSON'
        bin_hdr = struct.pack("<II", len(bin_chunks), 0x004E4942)  # 'BIN\0'

        with open(filepath, "wb") as f:
            f.write(header)
            f.write(json_hdr)
            f.write(json_bytes)
            f.write(bin_hdr)
            f.write(bin_chunks)


# ---------------------------------------------------------------------------
# Architectural Geometry Helpers
# ---------------------------------------------------------------------------
def chamfered_rect_xz(hx: float, hz: float, c: float) -> List[Tuple[float, float]]:
    """8-vertex chamfered rectangle in XZ plane."""
    return [
        (-hx + c, -hz),
        (hx - c, -hz),
        (hx, -hz + c),
        (hx, hz - c),
        (hx - c, hz),
        (-hx + c, hz),
        (-hx, hz - c),
        (-hx, -hz + c),
    ]


def rounded_rect_xz(hx: float, hz: float, r: float, corner_segs: int = 4) -> List[Tuple[float, float]]:
    """Rounded rectangle polygon in XZ plane (for vintage Hong Kong Tong Lau corners)."""
    pts = []
    centers = [
        (hx - r, hz - r, 0.0, math.pi * 0.5),
        (-hx + r, hz - r, math.pi * 0.5, math.pi),
        (-hx + r, -hz + r, math.pi, math.pi * 1.5),
        (hx - r, -hz + r, math.pi * 1.5, math.pi * 2.0),
    ]
    for cx, cz, a0, a1 in centers:
        for s in range(corner_segs + 1):
            a = a0 + (a1 - a0) * (s / corner_segs)
            pts.append((cx + math.cos(a) * r, cz + math.sin(a) * r))
    return pts


def add_recessed_facade_strip(
    mb: MeshBuilder,
    rng: random.Random,
    face: str,
    span_min: float,
    span_max: float,
    face_coord: float,
    y_bot: float,
    y_top: float,
    num_bays: int,
    recess_depth: float = 0.28,
    mullion_w: float = 0.14,
    mullion_d: float = 0.18,
    spandrel_h: float = 0.58,
    wall_mat: str = "Concrete",
    glass_mat: str = "GlassWindow",
    mullion_mat: str = "DarkMetalMullion",
    lit_prob: float = 0.34,
    add_sunshade: bool = False,
    add_balcony_prob: float = 0.0,
    add_ac_prob: float = 0.0,
):
    """
    Build genuine 3D recessed window bays, mullions, spandrels, optional balconies/sunshades/AC cages
    along one side of a building tier ('+z', '-z', '+x', '-x').
    """
    span = span_max - span_min
    bay_w = span / max(1, num_bays)
    win_y0 = y_bot + spandrel_h
    win_y1 = y_top - 0.18
    if win_y1 <= win_y0 + 0.3:
        return

    def box_on_face(mat, s0, s1, d0, d1, yy0, yy1, uv=0.25):
        """d0..d1 measured outward from face_coord (negative = recessed inward)."""
        if face == "+z":
            mb.add_box(mat, s0, yy0, face_coord + d0, s1, yy1, face_coord + d1, uv)
        elif face == "-z":
            mb.add_box(mat, s0, yy0, face_coord - d1, s1, yy1, face_coord - d0, uv)
        elif face == "+x":
            mb.add_box(mat, face_coord + d0, yy0, s0, face_coord + d1, yy1, s1, uv)
        elif face == "-x":
            mb.add_box(mat, face_coord - d1, yy0, s0, face_coord - d0, yy1, s1, uv)

    # Spandrel band below windows & lintel band above
    box_on_face(wall_mat, span_min, span_max, -recess_depth, 0.04, y_bot, win_y0)
    box_on_face(wall_mat, span_min, span_max, -recess_depth, 0.04, win_y1, y_top)

    # Vertical mullions & recessed glass bays
    for b in range(num_bays + 1):
        s = span_min + b * bay_w
        box_on_face(
            mullion_mat,
            s - mullion_w * 0.5,
            s + mullion_w * 0.5,
            -recess_depth,
            mullion_d,
            y_bot,
            y_top,
            uv=0.5,
        )

    for b in range(num_bays):
        s0 = span_min + b * bay_w + mullion_w * 0.5
        s1 = span_min + (b + 1) * bay_w - mullion_w * 0.5
        if s1 <= s0 + 0.1:
            continue

        # Recessed window glass or glowing dusk interior
        is_lit = rng.random() < lit_prob
        if is_lit:
            lit_mat = "LitInteriorWarm" if rng.random() < 0.68 else "LitInteriorCool"
            # Slight inner glow backing
            box_on_face(lit_mat, s0, s1, -recess_depth - 0.04, -recess_depth + 0.03, win_y0, win_y1, uv=0.5)
        else:
            box_on_face(glass_mat, s0, s1, -recess_depth - 0.02, -recess_depth + 0.04, win_y0, win_y1, uv=0.5)

        # Horizontal transom bar inside window bay
        transom_y = win_y0 + (win_y1 - win_y0) * 0.72
        box_on_face(mullion_mat, s0, s1, -recess_depth, -recess_depth + 0.14, transom_y - 0.04, transom_y + 0.04, uv=0.5)

        # Concrete sunshade eyebrow (for Kowloon tenements)
        if add_sunshade:
            box_on_face(wall_mat, s0 - 0.08, s1 + 0.08, 0.0, 0.55, win_y1 - 0.04, win_y1 + 0.12, uv=0.35)

        # Projecting residential glass balcony
        if add_balcony_prob > 0.0 and rng.random() < add_balcony_prob:
            bal_d = 1.15
            # Concrete balcony slab
            box_on_face(wall_mat, s0 - 0.05, s1 + 0.05, 0.0, bal_d, y_bot - 0.04, y_bot + 0.18, uv=0.3)
            # Glass balustrade front & sides
            box_on_face("GlassBalcony", s0, s1, bal_d - 0.08, bal_d - 0.02, y_bot + 0.18, y_bot + 1.15, uv=0.5)
            box_on_face("GlassBalcony", s0, s0 + 0.06, 0.02, bal_d - 0.02, y_bot + 0.18, y_bot + 1.15, uv=0.5)
            box_on_face("GlassBalcony", s1 - 0.06, s1, 0.02, bal_d - 0.02, y_bot + 0.18, y_bot + 1.15, uv=0.5)
            # Dark metal top handrail
            box_on_face(mullion_mat, s0 - 0.03, s1 + 0.03, bal_d - 0.10, bal_d, y_bot + 1.14, y_bot + 1.22, uv=0.5)

        # Exterior 3D AC condenser box + cage
        if add_ac_prob > 0.0 and rng.random() < add_ac_prob:
            ac_w = min(0.85, (s1 - s0) * 0.45)
            ac_s0 = s0 + 0.10
            ac_s1 = ac_s0 + ac_w
            # Steel L-brackets & condenser unit
            box_on_face(mullion_mat, ac_s0 - 0.04, ac_s1 + 0.04, 0.0, 0.46, win_y0 - 0.14, win_y0 - 0.08, uv=0.5)
            box_on_face("ACUnitCasing", ac_s0, ac_s1, 0.04, 0.44, win_y0 - 0.08, win_y0 + 0.46, uv=0.6)
            # Dark fan grille face on front of AC
            box_on_face(mullion_mat, ac_s0 + 0.12, ac_s1 - 0.12, 0.43, 0.47, win_y0 + 0.04, win_y0 + 0.36, uv=0.6)


# ---------------------------------------------------------------------------
# A. 4 Modern Coastal Asian Skyscraper Archetypes
# ---------------------------------------------------------------------------
def build_skyscraper_hk_stepped() -> MeshBuilder:
    mb = MeshBuilder("SM_Skyscraper_HK_Stepped")
    rng = random.Random(1401)

    # 1. Ground-floor colonnade lobby (y=0..6.4)
    # Recessed lobby core
    mb.add_box("GlassWindow", -10.5, 0.0, -9.5, 10.5, 6.4, 9.5, uv_scale=0.25)
    mb.add_box("LitInteriorWarm", -10.2, 0.4, -9.2, 10.2, 5.8, 9.2, uv_scale=0.25)
    # Perimeter chamfered colonnade piers
    for x in (-12.5, -6.25, 0.0, 6.25, 12.5):
        for z in (-11.5, 11.5):
            mb.add_box("Concrete", x - 0.75, 0.0, z - 0.75, x + 0.75, 6.4, z + 0.75)
    for z in (-5.75, 0.0, 5.75):
        for x in (-12.5, 12.5):
            mb.add_box("Concrete", x - 0.75, 0.0, z - 0.75, x + 0.75, 6.4, z + 0.75)
    # Entrance canopy on -Z and +Z
    mb.add_box("DarkMetalMullion", -6.5, 4.8, -14.2, 6.5, 5.2, -11.5)
    mb.add_box("GlassBalcony", -6.2, 5.15, -14.0, 6.2, 5.25, -11.5)

    # 2. Podium (y=6.4..18.4, 3 floors)
    mb.add_prism("Concrete", chamfered_rect_xz(12.8, 11.8, 1.4), 6.4, 18.4)
    for fl in range(3):
        y0 = 6.4 + fl * 4.0
        y1 = y0 + 4.0
        # Slab fin
        mb.add_prism("FacadeCladding", chamfered_rect_xz(13.2, 12.2, 1.4), y0, y0 + 0.35)
        for face, coord, smin, smax, nb in [
            ("+z", 11.8, -11.2, 11.2, 8),
            ("-z", -11.8, -11.2, 11.2, 8),
            ("+x", 12.8, -10.2, 10.2, 7),
            ("-x", -12.8, -10.2, 10.2, 7),
        ]:
            add_recessed_facade_strip(
                mb, rng, face, smin, smax, coord, y0 + 0.35, y1, nb,
                recess_depth=0.32, wall_mat="FacadeCladding", lit_prob=0.45
            )

    # 3. Main chamfered shaft (y=18.4..79.6, 17 floors @ 3.6m)
    hx, hz, ch = 11.2, 10.2, 2.0
    mb.add_prism("Concrete", chamfered_rect_xz(hx - 0.4, hz - 0.4, ch), 18.4, 79.6)
    for fl in range(17):
        y0 = 18.4 + fl * 3.6
        y1 = y0 + 3.6
        # Projecting floor slab fin
        mb.add_prism("FacadeCladding", chamfered_rect_xz(hx + 0.42, hz + 0.42, ch), y0, y0 + 0.28)
        for face, coord, smin, smax, nb in [
            ("+z", hz, -hx + ch, hx - ch, 7),
            ("-z", -hz, -hx + ch, hx - ch, 7),
            ("+x", hx, -hz + ch, hz - ch, 6),
            ("-x", -hx, -hz + ch, hz - ch, 6),
        ]:
            add_recessed_facade_strip(
                mb, rng, face, smin, smax, coord, y0 + 0.28, y1, nb,
                recess_depth=0.30, wall_mat="FacadeCladding", lit_prob=0.35,
                add_balcony_prob=0.22 if fl % 2 == 0 else 0.0,
            )

    # 4. Upper setback shaft (y=79.6..108.4, 8 floors @ 3.6m)
    hx2, hz2, ch2 = 8.8, 8.0, 1.6
    mb.add_prism("Concrete", chamfered_rect_xz(hx2 - 0.35, hz2 - 0.35, ch2), 79.6, 108.4)
    # Setback terrace parapet
    mb.add_prism("DarkMetalMullion", chamfered_rect_xz(hx + 0.1, hz + 0.1, ch), 79.6, 80.7)
    for fl in range(8):
        y0 = 79.6 + fl * 3.6
        y1 = y0 + 3.6
        mb.add_prism("FacadeCladding", chamfered_rect_xz(hx2 + 0.35, hz2 + 0.35, ch2), y0, y0 + 0.26)
        for face, coord, smin, smax, nb in [
            ("+z", hz2, -hx2 + ch2, hx2 - ch2, 5),
            ("-z", -hz2, -hx2 + ch2, hx2 - ch2, 5),
            ("+x", hx2, -hz2 + ch2, hz2 - ch2, 5),
            ("-x", -hx2, -hz2 + ch2, hz2 - ch2, 5),
        ]:
            add_recessed_facade_strip(
                mb, rng, face, smin, smax, coord, y0 + 0.26, y1, nb,
                recess_depth=0.28, wall_mat="FacadeCladding", lit_prob=0.32,
            )

    # 5. Mechanical Crown (y=108.4..116.5) with louvered vertical fins + helipad + spire
    mb.add_prism("ConcreteWeathered", chamfered_rect_xz(7.6, 6.8, 1.2), 108.4, 114.2)
    # Vertical louver blades around crown
    for x in [-7.2 + i * 1.2 for i in range(13)]:
        mb.add_box("DarkMetalMullion", x - 0.08, 108.4, 7.6, x + 0.08, 116.2, 8.1)
        mb.add_box("DarkMetalMullion", x - 0.08, 108.4, -8.1, x + 0.08, 116.2, -7.6)
    for z in [-6.4 + i * 1.2 for i in range(11)]:
        mb.add_box("DarkMetalMullion", 8.4, 108.4, z - 0.08, 8.9, 116.2, z + 0.08)
        mb.add_box("DarkMetalMullion", -8.9, 108.4, z - 0.08, -8.4, 116.2, z + 0.08)
    # Crown top rim
    mb.add_prism("FacadeCladding", chamfered_rect_xz(8.9, 8.1, 1.4), 116.0, 116.6)
    # Raised octagonal helipad
    mb.add_prism("HelipadConcrete", chamfered_rect_xz(5.5, 5.5, 1.8), 116.6, 117.4)
    # Antenna mast
    mb.add_cylinder("SteelCable", (4.8, 116.6, 4.2), (4.8, 128.0, 4.2), 0.28, 0.06, segs=10)
    return mb


def build_skyscraper_sg_cantilever() -> MeshBuilder:
    mb = MeshBuilder("SM_Skyscraper_SG_Cantilever")
    rng = random.Random(1402)

    # Podium lobby (y=0..6.0)
    mb.add_box("GlassWindow", -10.5, 0.0, -10.5, 10.5, 6.0, 10.5)
    for x in (-11.6, -5.8, 0.0, 5.8, 11.6):
        for z in (-11.6, 11.6):
            mb.add_box("Concrete", x - 0.65, 0.0, z - 0.65, x + 0.65, 6.0, z + 0.65)
    mb.add_box("Concrete", -12.0, 5.6, -12.0, 12.0, 6.2, 12.0)

    # Lower shaft (y=6.2..49.4, 12 floors @ 3.6m)
    hx, hz = 11.4, 11.4
    mb.add_box("Concrete", -hx + 0.4, 6.2, -hz + 0.4, hx - 0.4, 49.4, hz - 0.4)
    for fl in range(12):
        y0 = 6.2 + fl * 3.6
        y1 = y0 + 3.6
        # Horizontal brise-soleil sun-breaker ledges
        mb.add_box("FacadeCladding", -hx - 0.55, y0, -hz - 0.55, hx + 0.55, y0 + 0.24, hz + 0.55)
        for face, coord, smin, smax, nb in [
            ("+z", hz, -hx + 0.8, hx - 0.8, 7),
            ("-z", -hz, -hx + 0.8, hx - 0.8, 7),
            ("+x", hx, -hz + 0.8, hz - 0.8, 7),
            ("-x", -hx, -hz + 0.8, hz - 0.8, 7),
        ]:
            add_recessed_facade_strip(
                mb, rng, face, smin, smax, coord, y0 + 0.24, y1, nb,
                recess_depth=0.32, wall_mat="Concrete", lit_prob=0.38,
                add_balcony_prob=0.18,
            )

    # Sky-Garden Notch (y=49.4..57.4) with central core + diagonal braces + planter ledges
    mb.add_box("ConcreteWeathered", -6.2, 49.4, -6.2, 6.2, 57.4, 6.2)
    mb.add_box("GlassWindow", -6.4, 50.0, -6.4, 6.4, 56.8, 6.4)
    # 4 corner structural diagrid columns
    for sx in (-1, 1):
        for sz in (-1, 1):
            p0 = (sx * 10.6, 49.4, sz * 10.6)
            p1 = (sx * 10.6, 57.4, sz * 10.6)
            mb.add_cylinder("DarkMetalMullion", p0, p1, 0.55, 0.55, segs=10)
            mb.add_cylinder("DarkMetalMullion", (sx * 10.6, 49.4, sz * 10.6), (sx * 6.0, 57.4, sz * 10.6), 0.25, 0.25, segs=8)
    # Sky-garden planter box rim
    mb.add_box("Concrete", -11.6, 49.4, -11.6, 11.6, 50.6, -10.8)
    mb.add_box("Concrete", -11.6, 49.4, 10.8, 11.6, 50.6, 11.6)

    # Upper cantilevered shaft (y=57.4..93.4, 10 floors @ 3.6m, shifted slightly for modern silhouette)
    mb.add_box("Concrete", -11.8, 57.4, -10.8, 11.8, 93.4, 10.8)
    for fl in range(10):
        y0 = 57.4 + fl * 3.6
        y1 = y0 + 3.6
        mb.add_box("FacadeCladding", -12.3, y0, -11.3, 12.3, y0 + 0.26, 11.3)
        for face, coord, smin, smax, nb in [
            ("+z", 11.0, -11.0, 11.0, 7),
            ("-z", -11.0, -11.0, 11.0, 7),
            ("+x", 12.0, -10.0, 10.0, 6),
            ("-x", -12.0, -10.0, 10.0, 6),
        ]:
            add_recessed_facade_strip(
                mb, rng, face, smin, smax, coord, y0 + 0.26, y1, nb,
                recess_depth=0.30, wall_mat="FacadeCladding", lit_prob=0.36,
            )

    # Rooftop mechanical crown & twin masts (y=93.4..99.0)
    mb.add_box("DarkMetalMullion", -10.8, 93.4, -9.8, 10.8, 98.2, 9.8)
    mb.add_box("FacadeCladding", -12.2, 97.6, -11.2, 12.2, 98.4, 11.2)
    mb.add_cylinder("SteelCable", (-5.5, 98.4, 0.0), (-5.5, 108.0, 0.0), 0.22, 0.05, segs=8)
    mb.add_cylinder("SteelCable", (5.5, 98.4, 0.0), (5.5, 105.0, 0.0), 0.22, 0.05, segs=8)
    return mb


def build_skyscraper_coastal_twinblade() -> MeshBuilder:
    mb = MeshBuilder("SM_Skyscraper_Coastal_TwinBlade")
    rng = random.Random(1403)

    # Central spine core (y=0..124)
    mb.add_box("ConcreteWeathered", -4.5, 0.0, -6.5, 4.5, 124.0, 6.5)

    # Two sleek chamfered blades: Left (-14.5..-3.5, h=134m) & Right (+3.5..+14.5, h=112m)
    blades = [
        (-14.5, -3.5, 134.0, 35),
        (3.5, 14.5, 112.0, 29),
    ]
    for x0, x1, h_top, floors in blades:
        cx = (x0 + x1) * 0.5
        hx = (x1 - x0) * 0.5
        hz = 9.2
        mb.add_box("Concrete", x0 + 0.35, 0.0, -hz + 0.35, x1 - 0.35, h_top, hz - 0.35)
        # Tall vertical curtain wall fins running full height
        for fx in [x0 + i * (hx * 2.0 / 4.0) for i in range(5)]:
            mb.add_box("DarkMetalMullion", fx - 0.12, 0.0, hz - 0.05, fx + 0.12, h_top + 2.5, hz + 0.42)
            mb.add_box("DarkMetalMullion", fx - 0.12, 0.0, -hz - 0.42, fx + 0.12, h_top + 2.5, -hz + 0.05)

        fl_h = h_top / floors
        for fl in range(floors):
            y0 = fl * fl_h
            y1 = y0 + fl_h
            # Horizontal spandrel
            mb.add_box("FacadeCladding", x0 - 0.15, y0, -hz - 0.15, x1 + 0.15, y0 + 0.32, hz + 0.15)
            # Only add detailed windows on every floor (fast & clean)
            add_recessed_facade_strip(
                mb, rng, "+z", x0 + 0.3, x1 - 0.3, hz, y0 + 0.32, y1, 4,
                recess_depth=0.24, wall_mat="FacadeCladding", lit_prob=0.40
            )
            add_recessed_facade_strip(
                mb, rng, "-z", x0 + 0.3, x1 - 0.3, -hz, y0 + 0.32, y1, 4,
                recess_depth=0.24, wall_mat="FacadeCladding", lit_prob=0.40
            )
            outer_face = "-x" if cx < 0 else "+x"
            outer_coord = x0 if cx < 0 else x1
            add_recessed_facade_strip(
                mb, rng, outer_face, -hz + 0.4, hz - 0.4, outer_coord, y0 + 0.32, y1, 5,
                recess_depth=0.24, wall_mat="FacadeCladding", lit_prob=0.36
            )

    # Crowned spire & rooftop maintenance gantry
    mb.add_box("DarkMetalMullion", -14.2, 134.0, -8.8, -3.8, 137.5, 8.8)
    mb.add_cylinder("SteelCable", (-9.0, 137.5, 0.0), (-9.0, 152.0, 0.0), 0.35, 0.06, segs=10)
    return mb


def build_skyscraper_midrise_modern() -> MeshBuilder:
    """Modern coastal white/grey residential tower (matches towers across the highway)."""
    mb = MeshBuilder("SM_Skyscraper_MidRise_Modern")
    rng = random.Random(1404)

    # Ground colonnade (y=0..4.8)
    mb.add_box("GlassWindow", -9.2, 0.0, -7.2, 9.2, 4.8, 7.2)
    for x in (-10.6, -5.3, 0.0, 5.3, 10.6):
        for z in (-8.6, 8.6):
            mb.add_box("FacadeCladding", x - 0.55, 0.0, z - 0.55, x + 0.55, 4.8, z + 0.55)

    # Articulated notched massing (16 floors @ 3.4m, y=4.8..59.2)
    # Central core + 2 projecting wings so silhouette is richly articulated, never a box!
    mb.add_box("FacadeCladding", -10.6, 4.8, -8.4, 10.6, 59.2, 8.4)
    # Projecting bay pilasters at corners
    for sx in (-1, 1):
        for sz in (-1, 1):
            mb.add_box("Concrete", sx * 8.6 - 2.3, 4.8, sz * 7.2 - 1.6, sx * 8.6 + 2.3, 60.5, sz * 7.2 + 1.6)

    for fl in range(16):
        y0 = 4.8 + fl * 3.4
        y1 = y0 + 3.4
        mb.add_box("FacadeCladding", -11.0, y0, -8.8, 11.0, y0 + 0.24, 8.8)
        for face, coord, smin, smax, nb in [
            ("+z", 8.5, -8.4, 8.4, 5),
            ("-z", -8.5, -8.4, 8.4, 5),
            ("+x", 10.7, -6.4, 6.4, 4),
            ("-x", -10.7, -6.4, 6.4, 4),
        ]:
            add_recessed_facade_strip(
                mb, rng, face, smin, smax, coord, y0 + 0.24, y1, nb,
                recess_depth=0.28, wall_mat="FacadeCladding", lit_prob=0.38,
                add_balcony_prob=0.45,
            )

    # Rooftop parapet + water tank enclosure + pergola beams
    mb.add_box("Concrete", -11.0, 59.2, -8.8, 11.0, 60.6, -8.2)
    mb.add_box("Concrete", -11.0, 59.2, 8.2, 11.0, 60.6, 8.8)
    mb.add_box("Concrete", -11.0, 59.2, -8.2, -10.4, 60.6, 8.2)
    mb.add_box("Concrete", 10.4, 59.2, -8.2, 11.0, 60.6, 8.2)
    mb.add_box("ConcreteWeathered", -4.2, 59.2, -3.8, 4.2, 63.4, 3.8)
    for x in (-7.5, -5.0, 5.0, 7.5):
        mb.add_box("DarkMetalMullion", x - 0.15, 62.6, -6.0, x + 0.15, 63.0, 6.0)
    return mb


# ---------------------------------------------------------------------------
# B. 3 Vintage Kowloon Tenement / Shophouse Archetypes
# ---------------------------------------------------------------------------
def build_kowloon_tenement_corner() -> MeshBuilder:
    """Signature Hong Kong Tong Lau with rounded corners, AC cages, sunshades, drainpipes, rooftop shed."""
    mb = MeshBuilder("SM_Kowloon_Tenement_Corner")
    rng = random.Random(1405)

    hx, hz, rad = 9.0, 8.0, 2.2
    # Ground-floor shopfront arcade (y=0..4.4)
    mb.add_prism("KowloonPlaster", rounded_rect_xz(hx - 1.2, hz - 1.2, 1.4, 4), 0.0, 4.4, smooth_sides=True)
    # Shopfront recessed windows & metal roller shutters
    mb.add_box("LitInteriorWarm", -6.5, 0.4, hz - 1.25, 6.5, 3.6, hz - 1.05)
    mb.add_box("CorrugatedMetal", -6.5, 0.0, -hz + 1.05, 6.5, 3.6, -hz + 1.25)
    # Perimeter tiled arcade columns
    for x in (-8.2, -4.1, 0.0, 4.1, 8.2):
        for z in (-7.2, 7.2):
            mb.add_box("KowloonTile", x - 0.42, 0.0, z - 0.42, x + 0.42, 4.4, z + 0.42)
    # Projecting corrugated street awning
    mb.add_box("ShopAwning", -9.2, 3.7, 7.4, 9.2, 4.05, 9.5)
    mb.add_box("ShopAwning", -9.2, 3.7, -9.5, 9.2, 4.05, -7.4)

    # 9 residential storeys (y=4.4..33.2 @ 3.2m) with rounded Tong Lau corners!
    mb.add_prism("KowloonPlaster", rounded_rect_xz(hx, hz, rad, 4), 4.4, 33.2, smooth_sides=True)
    for fl in range(9):
        y0 = 4.4 + fl * 3.2
        y1 = y0 + 3.2
        # Projecting horizontal concrete stringcourse band
        mb.add_prism("ConcreteWeathered", rounded_rect_xz(hx + 0.22, hz + 0.22, rad, 4), y0, y0 + 0.22, smooth_sides=True)
        for face, coord, smin, smax, nb in [
            ("+z", hz, -hx + rad, hx - rad, 5),
            ("-z", -hz, -hx + rad, hx - rad, 5),
            ("+x", hx, -hz + rad, hz - rad, 4),
            ("-x", -hx, -hz + rad, hz - rad, 4),
        ]:
            add_recessed_facade_strip(
                mb, rng, face, smin, smax, coord, y0 + 0.22, y1, nb,
                recess_depth=0.26, wall_mat="KowloonPlaster", lit_prob=0.34,
                add_sunshade=True, add_ac_prob=0.58,
            )

    # Vertical exterior drainpipes running floor-to-roof
    for px, pz in [(-6.6, hz + 0.16), (6.6, hz + 0.16), (-6.6, -hz - 0.16), (hx + 0.16, 4.8)]:
        mb.add_cylinder("DarkMetalMullion", (px, 0.0, pz), (px, 33.2, pz), 0.11, 0.11, segs=8)

    # Rooftop parapet + stairwell bulkhead + corrugated illegal rooftop shed + water tank
    mb.add_prism("ConcreteWeathered", rounded_rect_xz(hx + 0.12, hz + 0.12, rad, 4), 33.2, 34.4, smooth_sides=True)
    mb.add_box("ConcreteWeathered", 2.2, 33.2, 2.0, 6.8, 36.4, 6.2)
    mb.add_box("DarkMetalMullion", 2.0, 33.2, 3.2, 2.25, 35.4, 4.4)  # stairwell door
    # Corrugated metal rooftop shed
    mb.add_box("CorrugatedMetal", -6.5, 33.2, -5.5, 0.5, 35.8, -0.5)
    mb.add_box("CorrugatedMetal", -6.8, 35.7, -5.8, 0.8, 36.0, -0.2)
    # Rooftop water tank on legs
    mb.add_cylinder("CorrugatedMetal", (-4.5, 34.6, 3.8), (-4.5, 36.8, 3.8), 1.35, 1.35, segs=12)
    for dx in (-1.0, 1.0):
        for dz in (-1.0, 1.0):
            mb.add_box("DarkMetalMullion", -4.5 + dx - 0.08, 33.2, 3.8 + dz - 0.08, -4.5 + dx + 0.08, 34.6, 3.8 + dz + 0.08)
    return mb


def build_kowloon_tenement_midblock() -> MeshBuilder:
    mb = MeshBuilder("SM_Kowloon_Tenement_MidBlock")
    rng = random.Random(1406)

    hx, hz = 8.0, 7.0
    # Ground-floor commercial podium (y=0..4.2)
    mb.add_box("KowloonTile", -hx, 0.0, -hz, hx, 4.2, hz)
    mb.add_box("ShopAwning", -hx - 0.2, 3.5, hz, hx + 0.2, 3.85, hz + 1.8)
    mb.add_box("ShopAwning", -hx - 0.2, 3.5, -hz - 1.8, hx + 0.2, 3.85, -hz)

    # 12 storeys (y=4.2..42.6 @ 3.2m) with central recessed lightwell notch on +Z/-Z
    mb.add_box("KowloonTile", -hx + 0.25, 4.2, -hz + 0.25, hx - 0.25, 42.6, hz - 0.25)
    # Side wing projections creating deep vertical relief
    mb.add_box("KowloonPlaster", -hx - 0.45, 4.2, -hz - 0.35, -3.2, 42.6, hz + 0.35)
    mb.add_box("KowloonPlaster", 3.2, 4.2, -hz - 0.35, hx + 0.45, 42.6, hz + 0.35)

    for fl in range(12):
        y0 = 4.2 + fl * 3.2
        y1 = y0 + 3.2
        mb.add_box("ConcreteWeathered", -hx - 0.6, y0, -hz - 0.5, hx + 0.6, y0 + 0.22, hz + 0.5)
        for face, coord, smin, smax, nb in [
            ("+z", hz + 0.35, -hx, -3.4, 2),
            ("+z", hz + 0.35, 3.4, hx, 2),
            ("-z", -hz - 0.35, -hx, -3.4, 2),
            ("-z", -hz - 0.35, 3.4, hx, 2),
            ("+x", hx + 0.45, -hz + 0.5, hz - 0.5, 4),
            ("-x", -hx - 0.45, -hz + 0.5, hz - 0.5, 4),
        ]:
            add_recessed_facade_strip(
                mb, rng, face, smin, smax, coord, y0 + 0.22, y1, nb,
                recess_depth=0.26, wall_mat="KowloonPlaster", lit_prob=0.36,
                add_sunshade=True, add_ac_prob=0.65,
            )

    # External drainpipes
    for px in (-2.9, 2.9):
        mb.add_cylinder("DarkMetalMullion", (px, 0.0, hz + 0.1), (px, 42.6, hz + 0.1), 0.10, 0.10, segs=8)
        mb.add_cylinder("DarkMetalMullion", (px, 0.0, -hz - 0.1), (px, 42.6, -hz - 0.1), 0.10, 0.10, segs=8)

    # Rooftop parapet + dual bulkheads + corrugated penthouse
    mb.add_box("ConcreteWeathered", -hx - 0.5, 42.6, -hz - 0.4, hx + 0.5, 43.8, -hz + 0.1)
    mb.add_box("ConcreteWeathered", -hx - 0.5, 42.6, hz - 0.1, hx + 0.5, 43.8, hz + 0.4)
    mb.add_box("ConcreteWeathered", -7.2, 42.6, 1.5, -3.2, 45.8, 5.8)
    mb.add_box("CorrugatedMetal", 1.0, 42.6, -5.2, 7.0, 45.2, 0.5)
    return mb


def build_kowloon_shophouse_low() -> MeshBuilder:
    mb = MeshBuilder("SM_Kowloon_Shophouse_Low")
    rng = random.Random(1407)

    hx, hz = 7.0, 6.0
    # Ground colonnade + shop awning
    mb.add_box("KowloonPlaster", -hx + 1.0, 0.0, -hz + 1.0, hx - 1.0, 4.0, hz - 1.0)
    mb.add_box("LitInteriorWarm", -5.2, 0.4, hz - 1.05, 5.2, 3.2, hz - 0.90)
    for x in (-6.5, -2.2, 2.2, 6.5):
        for z in (-5.5, 5.5):
            mb.add_box("KowloonTile", x - 0.38, 0.0, z - 0.38, x + 0.38, 4.0, z + 0.38)
    mb.add_box("ShopAwning", -7.2, 3.4, 5.6, 7.2, 3.72, 7.6)

    # 5 upper storeys (y=4.0..20.0 @ 3.2m)
    mb.add_prism("KowloonPlaster", chamfered_rect_xz(hx, hz, 0.8), 4.0, 20.0)
    for fl in range(5):
        y0 = 4.0 + fl * 3.2
        y1 = y0 + 3.2
        mb.add_prism("ConcreteWeathered", chamfered_rect_xz(hx + 0.18, hz + 0.18, 0.8), y0, y0 + 0.20)
        for face, coord, smin, smax, nb in [
            ("+z", hz, -hx + 1.0, hx - 1.0, 4),
            ("-z", -hz, -hx + 1.0, hx - 1.0, 4),
            ("+x", hx, -hz + 1.0, hz - 1.0, 3),
            ("-x", -hx, -hz + 1.0, hz - 1.0, 3),
        ]:
            add_recessed_facade_strip(
                mb, rng, face, smin, smax, coord, y0 + 0.20, y1, nb,
                recess_depth=0.25, wall_mat="KowloonPlaster", lit_prob=0.40,
                add_sunshade=True, add_ac_prob=0.55,
            )

    # Rooftop parapet & corrugated shed
    mb.add_prism("ConcreteWeathered", chamfered_rect_xz(hx + 0.1, hz + 0.1, 0.8), 20.0, 21.1)
    mb.add_box("CorrugatedMetal", -4.5, 20.0, -3.5, 2.5, 22.4, 1.5)
    return mb


# ---------------------------------------------------------------------------
# C. Hero Structures: Apartment Shell, Kowloon Rooftop, Cable-Stayed Bridge
# ---------------------------------------------------------------------------
def build_hero_apartment_shell() -> MeshBuilder:
    """
    Matches WORLD_LAYOUT.md:
    Interior X and Z each -3.0 to +3.0, carpet at y=0.0 (world 33.0m), ceiling at y=3.0 (world 36.0m).
    Solid rear wall at -X, panoramic 3-bay aluminum window walls at +X, +Z, -Z (open bays for wet glass).
    """
    mb = MeshBuilder("SM_Hero_Apartment_Shell")

    # Floor slab & dark carpet surface
    mb.add_box("ExteriorConcrete", -3.4, -0.35, -3.4, 3.4, -0.02, 3.4)
    mb.add_box("ApartmentCarpet", -3.02, -0.02, -3.02, 3.02, 0.0, 3.02, uv_scale=0.5)

    # Ceiling slab & plaster soffit
    mb.add_box("ExteriorConcrete", -3.4, 3.02, -3.4, 3.4, 3.45, 3.4)
    mb.add_box("CeilingPlaster", -3.02, 2.98, -3.02, 3.02, 3.02, 3.02, uv_scale=0.4)

    # Solid rear wall at -X (x=-3.35..-3.0) with recessed architectural niche
    mb.add_box("ExteriorConcrete", -3.38, -0.35, -3.38, -3.10, 3.45, 3.38)
    mb.add_box("InteriorWallPlaster", -3.10, 0.0, -3.02, -3.00, 3.00, -1.2)
    mb.add_box("InteriorWallPlaster", -3.10, 0.0, 1.2, -3.00, 3.00, 3.02)
    mb.add_box("InteriorWallPlaster", -3.10, 0.0, -1.2, -3.00, 0.85, 1.2)
    mb.add_box("InteriorWallPlaster", -3.10, 2.45, -1.2, -3.00, 3.00, 1.2)
    mb.add_box("InteriorWallPlaster", -3.12, 0.85, -1.2, -3.08, 2.45, 1.2)  # niche back

    # Baseboard & ceiling crown molding along rear wall
    mb.add_box("BaseboardWood", -3.00, 0.0, -3.00, -2.96, 0.13, 3.00, uv_scale=0.8)
    mb.add_box("CeilingPlaster", -3.00, 2.86, -3.00, -2.88, 2.98, 3.00, uv_scale=0.6)

    # Structural corner columns (4 corners)
    for sx in (-1, 1):
        for sz in (-1, 1):
            cx, cz = sx * 3.12, sz * 3.12
            mb.add_box("ExteriorConcrete", cx - 0.24, -0.35, cz - 0.24, cx + 0.24, 3.45, cz + 0.24)
            # Interior corner trim
            mb.add_box("InteriorWallPlaster", sx * 2.94 - 0.08, 0.0, sz * 2.94 - 0.08, sx * 2.94 + 0.08, 3.00, sz * 2.94 + 0.08)

    # Detailed 3-bay aluminum window walls on +X, +Z, -Z (leaving glazing bays OPEN for M_TheWaves_ApartmentGlass)
    def add_window_wall(axis: str, sign: int):
        # Window sill (stone, 0.08m high, 0.28m deep) & bottom/top aluminum tracks
        if axis == "x":
            x_in, x_out = sign * 2.88, sign * 3.16
            x_f0, x_f1 = sign * 2.98, sign * 3.08
            mb.add_box("WindowSillStone", min(x_in, x_out), 0.0, -2.96, max(x_in, x_out), 0.09, 2.96, uv_scale=0.6)
            mb.add_box("DarkMetalMullion", min(x_f0, x_f1), 0.09, -2.96, max(x_f0, x_f1), 0.15, 2.96)
            mb.add_box("DarkMetalMullion", min(x_f0, x_f1), 2.90, -2.96, max(x_f0, x_f1), 2.98, 2.96)
            # Horizontal transom bar at y=2.36m
            # 3-bay vertical mullions (at -2.92, -0.98, +0.98, +2.92)
            for mz in (-2.92, -0.98, 0.98, 2.92):
                mb.add_box("DarkMetalMullion", min(x_f0, x_f1) - 0.02, 0.09, mz - 0.045, max(x_f0, x_f1) + 0.02, 2.98, mz + 0.045)
            # Ceiling curtain track rail
            tx = sign * 2.74
            mb.add_box("DarkMetalMullion", tx - 0.025, 2.94, -2.85, tx + 0.025, 2.98, 2.85)
        else:
            z_in, z_out = sign * 2.88, sign * 3.16
            z_f0, z_f1 = sign * 2.98, sign * 3.08
            mb.add_box("WindowSillStone", -2.96, 0.0, min(z_in, z_out), 2.96, 0.09, max(z_in, z_out), uv_scale=0.6)
            mb.add_box("DarkMetalMullion", -2.96, 0.09, min(z_f0, z_f1), 2.96, 0.15, max(z_f0, z_f1))
            mb.add_box("DarkMetalMullion", -2.96, 2.90, min(z_f0, z_f1), 2.96, 2.98, max(z_f0, z_f1))
            for mx in (-2.92, -0.98, 0.98, 2.92):
                mb.add_box("DarkMetalMullion", mx - 0.045, 0.09, min(z_f0, z_f1) - 0.02, mx + 0.045, 2.98, max(z_f0, z_f1) + 0.02)
            tz = sign * 2.74
            mb.add_box("DarkMetalMullion", -2.85, 2.94, tz - 0.025, 2.85, 2.98, tz + 0.025)

    add_window_wall("x", 1)
    add_window_wall("z", 1)
    add_window_wall("z", -1)

    # Exterior host tower shaft below apartment (y=-33.0..-0.35) so the apartment sits atop a real building!
    mb.add_box("ExteriorConcrete", -3.4, -33.0, -3.4, 3.4, -0.35, 3.4)
    return mb


def build_hero_kowloon_rooftop() -> MeshBuilder:
    """
    Matches WORLD_LAYOUT.md:
    16.4m x 20.0m deck (X: -8.2..+8.2, Z: -10.0..+10.0), deck top at y=0.0.
    Beveled weathered concrete parapet with coping stones, scupper drains, stairwell door bulkhead,
    water tank frame, and signature shortened dark-red steel access ladder.
    """
    mb = MeshBuilder("SM_Hero_Kowloon_Rooftop")
    rng = random.Random(1408)

    hx, hz = 8.2, 10.0
    # Deck slab + weathered building shaft below (y=-33.9..0.0)
    # Leave a visible guarded shaft beside the stair bulkhead.
    sx0, sx1, sz0, sz1 = 0.25, 1.65, 1.20, 3.25
    for x0, x1, z0, z1 in ((-hx, sx0, -hz, hz), (sx1, hx, -hz, hz),
                           (sx0, sx1, -hz, sz0), (sx0, sx1, sz1, hz)):
        mb.add_box("ConcreteWeathered", x0, -0.45, z0, x1, 0.0, z1, uv_scale=0.25)
    mb.add_box("ConcreteWeathered", sx0, -2.95, sz0, sx1, -2.82, sz1)
    for x in (sx0, sx1):
        mb.add_box("Concrete", x - 0.10, -2.85, sz0, x + 0.10, 0.18, sz1)
    for z in (sz0, sz1):
        mb.add_box("Concrete", sx0 - 0.10, -2.85, z - 0.10, sx1 + 0.10, 0.18, z + 0.10)
    mb.add_box("KowloonPlaster", -hx + 0.15, -33.9, -hz + 0.15, hx - 0.15, -0.45, hz - 0.15, uv_scale=0.2)
    # Add recessed windows & AC boxes on the upper 3 floors of the host building below the roof
    for fl in range(3):
        y1 = -0.8 - fl * 3.2
        y0 = y1 - 3.2
        for face, coord, smin, smax, nb in [
            ("-z", -hz + 0.15, -hx + 0.8, hx - 0.8, 5),
            ("+z", hz - 0.15, -hx + 0.8, hx - 0.8, 5),
            ("+x", hx - 0.15, -hz + 1.0, hz - 1.0, 6),
            ("-x", -hx + 0.15, -hz + 1.0, hz - 1.0, 6),
        ]:
            add_recessed_facade_strip(
                mb, rng, face, smin, smax, coord, y0, y1, nb,
                recess_depth=0.24, wall_mat="KowloonPlaster", lit_prob=0.35,
                add_sunshade=True, add_ac_prob=0.5,
            )

    # Beveled weathered concrete parapet (h=1.12m, t=0.36m) + overhanging coping stones (w=0.44m)
    pt = 0.36
    ph = 1.12
    # North (-Z) and South (+Z) parapets with scupper drain cutouts near corners
    for sz in (-1, 1):
        z0 = sz * (hz - pt) if sz > 0 else -hz
        z1 = hz if sz > 0 else -hz + pt
        # Main parapet segments leaving 0.5m scupper notches at x=-6.6 and x=+6.6 (y=0..0.18)
        mb.add_box("ConcreteWeathered", -hx, 0.18, z0, hx, ph, z1, uv_scale=0.4)
        mb.add_box("ConcreteWeathered", -hx, 0.0, z0, -6.9, 0.18, z1, uv_scale=0.4)
        mb.add_box("ConcreteWeathered", -6.3, 0.0, z0, 6.3, 0.18, z1, uv_scale=0.4)
        mb.add_box("ConcreteWeathered", 6.9, 0.0, z0, hx, 0.18, z1, uv_scale=0.4)
        # Coping stone cap
        mb.add_box("Concrete", -hx - 0.05, ph, z0 - 0.04, hx + 0.05, ph + 0.10, z1 + 0.04, uv_scale=0.5)

    # West (-X) and East (+X) parapets
    for sx in (-1, 1):
        x0 = sx * (hx - pt) if sx > 0 else -hx
        x1 = hx if sx > 0 else -hx + pt
        mb.add_box("ConcreteWeathered", x0, 0.0, -hz + pt, x1, ph, hz - pt, uv_scale=0.4)
        mb.add_box("Concrete", x0 - 0.04, ph, -hz + pt, x1 + 0.04, ph + 0.10, hz - pt, uv_scale=0.5)

    # Southeast stairwell door bulkhead (x=3.0..7.7, z=3.8..9.5, h=2.9m)
    mb.add_box("ConcreteWeathered", 3.0, 0.0, 3.8, 7.7, 2.85, 9.5, uv_scale=0.35)
    # Overhanging roof slab on bulkhead
    mb.add_box("Concrete", 2.75, 2.85, 3.55, 7.95, 3.08, 9.75, uv_scale=0.4)
    # Recessed dark steel access door on -Z face of bulkhead
    mb.add_box("DarkMetalMullion", 4.1, 0.0, 3.72, 5.4, 2.22, 3.85, uv_scale=0.8)
    mb.add_box("Concrete", 3.9, 2.22, 3.25, 5.6, 2.38, 3.85, uv_scale=0.5)  # door rain hood
    # Louvered vent grille on -X face of bulkhead
    mb.add_box("DarkMetalMullion", 2.94, 1.85, 6.2, 3.04, 2.45, 7.4, uv_scale=0.8)

    # Dark-red access ladder. Keep all rungs below the deck and the grab rails low.
    for x in (0.56, 1.34):
        mb.add_cylinder("DarkRedSteel", (x, -2.77, 3.02), (x, 0.54, 3.02), 0.052, 0.052, segs=12)
    for r in range(11):
        y = -2.65 + r * 0.28
        mb.add_cylinder("DarkRedSteel", (0.56, y, 3.02), (1.34, y, 3.02), 0.034, 0.034, segs=12)

    # Raised steel-frame water tank on west-south deck (x=-6.8..-4.2, z=5.2..8.0)
    tx, tz = -5.5, 6.6
    for dx in (-1.05, 1.05):
        for dz in (-1.05, 1.05):
            mb.add_box("DarkMetalMullion", tx + dx - 0.08, 0.0, tz + dz - 0.08, tx + dx + 0.08, 1.65, tz + dz + 0.08)
    mb.add_box("DarkMetalMullion", tx - 1.2, 1.58, tz - 1.2, tx + 1.2, 1.72, tz + 1.2)
    mb.add_cylinder("CorrugatedMetal", (tx, 1.72, tz), (tx, 3.75, tz), 1.12, 1.12, segs=16)
    mb.add_cylinder("DarkMetalMullion", (tx, 3.75, tz), (tx, 3.92, tz), 1.16, 0.95, segs=16)
    # Downward feed pipe
    mb.add_cylinder("DarkMetalMullion", (tx + 1.15, 0.0, tz - 0.4), (tx + 1.15, 2.2, tz - 0.4), 0.07, 0.07, segs=8)

    # Low concrete equipment plinths for AC units along west edge
    mb.add_box("Concrete", -7.5, 0.0, 0.4, -5.8, 0.22, 4.2, uv_scale=0.5)
    return mb


def build_bridge_cable_stayed() -> MeshBuilder:
    """
    84m span cable-stayed coastal river bridge (X: -42..+42, Z: -7.2..+7.2, deck top y=0.0).
    Twin concrete/steel H-frame pylons, 28 diagonal stay cables, girder deck, guardrails, lamp posts.
    """
    mb = MeshBuilder("SM_Bridge_CableStayed")

    span_h = 42.0
    deck_w = 6.8
    # Main asphalt roadway & steel box-girder deck
    mb.add_box("AsphaltRoad", -span_h, -0.15, -5.2, span_h, 0.0, 5.2, uv_scale=0.2)
    mb.add_box("Concrete", -span_h, -1.45, -deck_w, span_h, -0.15, deck_w, uv_scale=0.2)
    # Raised pedestrian sidewalks & Jersey barriers
    for sz in (-1, 1):
        z_in = sz * 5.2
        z_out = sz * deck_w
        mb.add_box("ConcreteWeathered", -span_h, -0.15, min(z_in, z_out), span_h, 0.22, max(z_in, z_out), uv_scale=0.3)
        # Concrete curb barrier
        zb0, zb1 = sz * 5.05, sz * 5.38
        mb.add_box("Concrete", -span_h, 0.0, min(zb0, zb1), span_h, 0.78, max(zb0, zb1), uv_scale=0.35)
        # Outer steel guardrails (top & mid horizontal rails + posts every 4m)
        gr_z = sz * (deck_w - 0.15)
        mb.add_box("DarkMetalMullion", -span_h, 1.12, gr_z - 0.05, span_h, 1.20, gr_z + 0.05)
        mb.add_box("DarkMetalMullion", -span_h, 0.65, gr_z - 0.04, span_h, 0.72, gr_z + 0.04)
        for px in range(-40, 42, 4):
            mb.add_box("DarkMetalMullion", px - 0.05, 0.22, gr_z - 0.05, px + 0.05, 1.20, gr_z + 0.05)

    # End concrete abutments
    for sx in (-1, 1):
        ax0 = sx * span_h - (2.4 if sx > 0 else 0.0)
        ax1 = sx * span_h + (0.0 if sx > 0 else 2.4)
        mb.add_box("ConcreteWeathered", ax0, -14.0, -deck_w - 0.8, ax1, -0.15, deck_w + 0.8)

    # Twin H-frame pylons at x=-20 and x=+20 (y=-14..+30m)
    for px in (-20.0, 20.0):
        for sz in (-1, 1):
            pz = sz * (deck_w + 0.85)
            # Lower concrete pier below deck
            mb.add_box("ConcreteWeathered", px - 1.4, -14.0, pz - 1.3, px + 1.4, 0.0, pz + 1.3)
            # Upper tapered pylon leg
            leg_poly = [(px + x, pz + z) for (x, z) in chamfered_rect_xz(1.15, 1.05, 0.22)]
            mb.add_prism("Concrete", leg_poly, 0.0, 18.0)
            leg_top = [(px + x, pz + z) for (x, z) in chamfered_rect_xz(0.88, 0.82, 0.18)]
            mb.add_prism("FacadeCladding", leg_top, 18.0, 30.5)
            # Steel pylon cap
            mb.add_box("DarkMetalMullion", px - 0.95, 30.5, pz - 0.9, px + 0.95, 31.2, pz + 0.9)

        # Horizontal cross-beams linking the twin legs
        mb.add_box("Concrete", px - 0.85, 14.5, -deck_w, px + 0.85, 16.2, deck_w)
        mb.add_box("FacadeCladding", px - 0.72, 27.5, -deck_w, px + 0.72, 29.0, deck_w)

        # Diagonal steel stay cables fanning symmetrically to both sides of each pylon
        for sz in (-1, 1):
            pz = sz * (deck_w + 0.55)
            deck_z = sz * (deck_w - 0.18)
            for k in range(1, 6):
                top_y = 20.5 + k * 1.85
                dx = k * 3.8
                # Inward span cable
                mb.add_cylinder("SteelCable", (px, top_y, pz), (px - dx, -0.2, deck_z), 0.075, 0.075, segs=6)
                # Outward span cable
                mb.add_cylinder("SteelCable", (px, top_y, pz), (px + dx, -0.2, deck_z), 0.075, 0.075, segs=6)

    # Bridge lamp posts along both sides (every 16m)
    for lx in (-32.0, -12.0, 0.0, 12.0, 32.0):
        for sz in (-1, 1):
            lz = sz * (deck_w - 0.25)
            mb.add_cylinder("DarkMetalMullion", (lx, 0.22, lz), (lx, 7.6, lz), 0.10, 0.07, segs=8)
            # Cantilever arm over roadway
            arm_end_z = lz - sz * 1.65
            mb.add_cylinder("DarkMetalMullion", (lx, 7.55, lz), (lx, 7.85, arm_end_z), 0.06, 0.05, segs=6)
            # Luminaire housing & emissive lens
            mb.add_box("DarkMetalMullion", lx - 0.18, 7.82, min(arm_end_z - 0.25, arm_end_z + 0.25), lx + 0.18, 7.98, max(arm_end_z - 0.25, arm_end_z + 0.25))
            mb.add_box("LampEmissive", lx - 0.14, 7.77, arm_end_z - 0.20, lx + 0.14, 7.83, arm_end_z + 0.20)

    return mb


# ---------------------------------------------------------------------------
# D. 3 Realistic Lofted Vehicle Meshes (Sedan, SUV, Delivery Van)
# ---------------------------------------------------------------------------
def build_fleet(kind):
    """Rounded sill, waist, greenhouse and roof sections. +X is forward."""
    van, suv = kind=='DeliveryVan', kind=='SUV'
    m=MeshBuilder('SM_Vehicle_'+kind)
    paint,trim,glass,alloy='VehiclePaint','VehicleTrim','VehicleGlass','WheelAlloy'
    l,w,b,h,r=(2.67,1.00,1.15,2.20,.37) if van else ((2.31,.95,1.08,1.74,.37) if suv else (2.34,.90,.96,1.47,.325))
    rear,front=(-2.61,1.81) if van else ((-2.16,1.19) if suv else (-1.80,1.13))
    roofback,roofnose=(-2.57,1.16) if van else ((-1.93,.47) if suv else (-1.10,.38))
    belt=w-.075
    top=w-(.12 if van else .215)
    def box(mat,x,y,z,a,d,c):
        m.add_box(mat,x-a/2,y-d/2,z-c/2,x+a/2,y+d/2,z+c/2)
    def beam(mat,p,q,t):
        m.add_cylinder(mat,p,q,t,t,segs=8)
    def ring(y,x0,x1,width,corner):
        return [(x+(x0+x1)/2,y,z) for x,z in rounded_rect_xz((x1-x0)/2,width,corner,6)]
    def skin(mat,a,c):
        for j in range(len(a)):
            m.add_quad(mat,a[j-1],c[j-1],c[j],a[j])
    levels=[(.165,-l+.10,l-.13,w-.09,.33),(.29,-l,l,w-.04,.39),
            (.41,-l,l,w-.01,.375),(b-.21,-l+.05,l-.07,w,.32),
            (b-.09,-l+.10,l-.23,w-.018,.35),(b,-l+.18,l-.67,belt,.28)]
    rows=[ring(*v) for v in levels]
    for i in range(len(rows)-1): skin(trim if i==0 else paint,rows[i],rows[i+1])
    c=ring(b+.018,rear,front,belt,.17)
    d=ring(h-.072,roofback,roofnose,top,.19)
    skin(paint,rows[-1],c)
    skin(glass,c,d)
    e=ring(h-.025,roofback+.055,roofnose-.055,top-.05,.19)
    skin(paint,d,e)
    m.add_prism(paint,[(x,z) for x,_,z in e],h-.025,h)
    box(trim,0,.21,0,2*l-.4,.09,1.56)
    for side in (-1,1):
        for x0,x1,t in [(rear+.13,roofback+.12,.079),(front-.13,roofnose-.13,.052),(-.31,-.36,.051)]:
            beam(trim if x0==-.31 else paint,(x0,b,side*belt),(x1,h-.05,side*top),t)
        if van:
            box(paint,-1.39,(h+b)/2,side*.916,2.31,h-b,.07)
            box(trim,-1.39,b+.12,side*.956,2.1,.032,.02)
            box(paint,-l+.063,(h+b)/2,side*.39,.12,h-b,.76)
            box(trim,-l+.001,(h+b)/2,0,.018,h-b,.024)
        if suv:
            box(alloy,-.68,h+.035,side*.56,1.92,.07,.055)
        box(alloy,(rear+front)/2,b,side*belt,front-rear,.03,.045)
        box(trim,0,.31,side*(w-.025),2.35,.088,.065)
        for x in (-1.04,-.19):
            box(alloy,x,b-.154,side*w,.185,.036,.045)
        for seam in (-.31,front-.28):
            box(trim,seam,(b+.32)/2,side*(w-.012),.014,b-.34,.029)
        box(trim,.01,.41,side*w,2.05,.032,.023)
        box(alloy,.01,.447,side*w,2.04,.018,.021)
        # Roof drip rails and dark glass seals.
        beam(trim,(roofback+.15,h-.069,side*top),(roofnose-.12,h-.069,side*top),.024)
        beam(trim,(rear+.13,b+.049,side*belt),(front-.12,b+.049,side*belt),.022)
        if not van:
            beam(trim,(rear+.14,b+.04,side*(belt-.052)),(roofback+.12,h-.061,side*(top-.064)),.027)
            box(trim,-l+.066,b-.145,side*.435,.046,.031,.74)
        box(trim,-l-.026,.28,side*.532,.072,.083,.246)
        box('TaillightEmissive',-l-.065,.28,side*.532,.016,.03,.172)
        box(trim,front-.37,b+.08,side*w,.15,.065,.27)
        box(paint,front-.37,b+.142,side*(w+.1),.143,.117,.212)
        box(glass,front-.448,b+.14,side*(w+.1),.02,.084,.18)
        for x in (-l*.63,l*.63):
            z=side*(w+.026)
            m.add_cylinder('TireRubber',(x,r,z-side*.26),(x,r,z),r,r,segs=32)
            m.add_cylinder(trim,(x,r,z),(x,r,z+.012*side),r*.73,r*.73,segs=24)
            for k in range(10):
                a=math.pi*k/5
                beam(alloy,(x,r,z+.023*side),(x+r*.68*math.cos(a),r+r*.68*math.sin(a),z+.023*side),.018)
            beam(alloy,(x,r,z),(x,r,z+.05*side),.078)
            for k in range(18):
                def arc(j):
                    ang=math.pi*j/18
                    return (x+(r+.034)*math.cos(ang),r+(r+.034)*math.sin(ang),side*(w+.012))
                beam(trim,arc(k),arc(k+1),.024)
        for direction in (-1,1):
            x=direction*(l-.052)
            y=b-.225 if direction<0 else b-.32
            box(trim,x,y,side*.607,.151,.172,.422)
            box('TaillightEmissive' if direction<0 else 'HeadlightEmissive',x+direction*.082,y+.018,side*.607,.03,.068,.36)
            box(alloy,x+direction*.083,y-.046,side*.607,.028,.024,.26)
        box(trim,side*l,.31,0,.064,.125,1.51)
        box(alloy,side*(l+.045),.448,0,.025,.13,.435)
        box(trim,side*(l+.062),.448,0,.015,.038,.293)
    box(trim,-l+.011,.47,0,.054,.207,.577)
    box(alloy,-l-.024,.565,0,.042,.023,.62)
    box(alloy,-l+.023,b-.227,0,.047,.056,.113)
    for side in (-1,1):
        for k in range(5):
            box(trim,side*(l+.061),.45,(k-2)*.065,.015,.086,.019)
    if not van:
        box('TaillightEmissive',roofback-.016,h-.088,0,.045,.031,.44)
    box(trim,l-.025,b-.337,0,.132,.235,.792)
    for k in range(4): box(alloy,l+.045,b-.41+.047*k,0,.015,.014,.761)
    return m


def build_vehicle_sedan(): return build_fleet('Sedan')
def build_vehicle_suv(): return build_fleet('SUV')
def build_vehicle_delivery_van(): return build_fleet('DeliveryVan')


def main():
    os.makedirs(OUT_ARCH_DIR, exist_ok=True)
    os.makedirs(OUT_VEH_DIR, exist_ok=True)

    arch_builders = [
        build_skyscraper_hk_stepped,
        build_skyscraper_sg_cantilever,
        build_skyscraper_coastal_twinblade,
        build_skyscraper_midrise_modern,
        build_kowloon_tenement_corner,
        build_kowloon_tenement_midblock,
        build_kowloon_shophouse_low,
        build_hero_apartment_shell,
        build_hero_kowloon_rooftop,
        build_bridge_cable_stayed,
    ]
    veh_builders = [
        build_vehicle_sedan,
        build_vehicle_suv,
        build_vehicle_delivery_van,
    ]

    total_tris = 0
    manifest = {"architecture": [], "vehicles": []}

    for fn in arch_builders:
        mb = fn()
        out_path = os.path.join(OUT_ARCH_DIR, f"{mb.name}.glb")
        mb.export_glb(out_path)
        verts, tris, mats = mb.stats()
        total_tris += tris
        size_kb = os.path.getsize(out_path) / 1024.0
        manifest["architecture"].append(
            {"name": mb.name, "path": out_path, "verts": verts, "tris": tris, "materials": mats, "size_kb": round(size_kb, 1)}
        )
        print(f"[ARCH] {mb.name:36s} | {verts:7d} verts | {tris:7d} tris | {len(mats):2d} mats | {size_kb:7.1f} KB")

    for fn in veh_builders:
        mb = fn()
        out_path = os.path.join(OUT_VEH_DIR, f"{mb.name}.glb")
        mb.export_glb(out_path)
        verts, tris, mats = mb.stats()
        total_tris += tris
        size_kb = os.path.getsize(out_path) / 1024.0
        manifest["vehicles"].append(
            {"name": mb.name, "path": out_path, "verts": verts, "tris": tris, "materials": mats, "size_kb": round(size_kb, 1)}
        )
        print(f"[VEH ] {mb.name:36s} | {verts:7d} verts | {tris:7d} tris | {len(mats):2d} mats | {size_kb:7.1f} KB")

    manifest_path = os.path.join(OUT_ARCH_DIR, "generated_mesh_manifest.json")
    with open(manifest_path, "w") as f:
        json.dump(manifest, f, indent=2)

    print(f"\nGenerated {len(arch_builders)} architecture + {len(veh_builders)} vehicle .glb meshes ({total_tris:,} total tris).")
    print(f"Manifest written to {manifest_path}")


if __name__ == "__main__":
    main()
