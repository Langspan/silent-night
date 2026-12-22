#!/usr/bin/env python3
"""Provenance scanner for untrusted .glb and .gltf downloads.

Safe to run in isolated Python mode (`python3 -I`) on untrusted files: reads only the
glTF JSON metadata chunk and never executes anything inside the file. Lists asset
metadata, node, mesh, material, texture, and image names, flags known commercial-game
rip markers, warns on Godot's '*_vehicle' import pitfall, and optionally checks an
uploader name against a rejected-uploader list.

Usage:
    python3 -I tools/blender/gltf_provenance_scan.py <model.glb|model.gltf> [...]
    python3 -I tools/blender/gltf_provenance_scan.py --json <model.glb>
    python3 -I tools/blender/gltf_provenance_scan.py --uploader <name> --rejected <file> <model.glb>

Exit codes:
    0  clean (no rip markers or rejected uploaders flagged)
    1  usage or file parse error
    2  one or more rip markers or rejected uploaders flagged
"""

import argparse
import json
from pathlib import Path
import re
import struct
import sys

GLB_MAGIC = b"glTF"
GLB_JSON_CHUNK = 0x4E4F534A

# (rule_id, compiled_regex, explanation)
RIP_MARKERS: list[tuple[str, re.Pattern[str], str]] = [
    (
        "arma_rv_suffix",
        re.compile(r"(?:^|[_\-/\s])(?:co|nohq|smdi|as|ti_ca|dt|mc)$|_(?:co|nohq|smdi|ti_ca)(?:\.[a-z0-9]+)?$", re.I),
        "Arma / Bohemia RV Engine texture suffix (_co/_nohq/_smdi/_as/_ti_ca)",
    ),
    (
        "arma_rvmat",
        re.compile(r"\.rvmat\b|bohemia\s+interactive", re.I),
        "Arma / Bohemia RV Engine material metadata",
    ),
    (
        "war_thunder",
        re.compile(r"vehicle#|#blister|\bblister\d*\b|vehicle_generic_smallspecmap|\b(?:ussr|germ|usa|uk|jp|cn)_[a-z0-9_]+(?:_dmg|_body|_turret)\b", re.I),
        "War Thunder / Gaijin internal node or texture naming (vehicle#/blister/smallspecmap)",
    ),
    (
        "sketchup_dump",
        re.compile(r"\bColor_[A-Z]\d{2}\b|\bFrontColor\b|\bSketchUp\b", re.I),
        "SketchUp / 3D Warehouse material naming (Color_B08, FrontColor, SketchUp)",
    ),
    (
        "unreal_rip",
        re.compile(r"\b(?:SK|SM)_[A-Za-z0-9_]+_LOD\d\b|\b(?:t_wep_|MI_Wep_|M_Vehicle_)", re.I),
        "Unreal Engine cooked skeletal/weapon asset naming (SK_*_LOD0 / t_wep_*)",
    ),
    (
        "ripper_converter",
        re.compile(r"AnyConv_com__|ninjaripper|3dripper|gameextractor|uasset|umodel", re.I),
        "Ripper or bulk texture-converter marker (AnyConv_com__ / NinjaRipper / UModel)",
    ),
    (
        "commercial_game_name",
        re.compile(
            r"\b(?:war\s*thunder|world\s*of\s*tanks|world\s*of\s*warships|arma\s*[23]?|"
            r"dcs\s*world|battlefield\s*\d*|call\s*of\s*duty|modern\s*warfare|"
            r"escape\s*from\s*tarkov|tarkov|broken\s*arrow|warno|squad\s*game|"
            r"gta\s*[v5]?|pubg|fortnite|cyberpunk\s*2077|counter[\s\-]*strike|"
            r"rainbow\s*six|halo|forza|gran\s*turismo|assetto\s*corsa)\b",
            re.I,
        ),
        "Commercial game title referenced in metadata or internal names",
    ),
    (
        "commissioned_or_made_for",
        re.compile(r"\b(?:made\s+for|ripped\s+from|extracted\s+from|ported\s+from|commissioned\s+by)\b", re.I),
        "Description/metadata states asset was ripped, ported, or commissioned for another project",
    ),
]


def load_gltf_json(path: Path) -> dict:
    """Safely extract the top-level JSON dict from a .glb or .gltf file."""
    data = path.read_bytes()
    if path.suffix.lower() == ".glb" or data[:4] == GLB_MAGIC:
        if len(data) < 20 or data[:4] != GLB_MAGIC:
            raise ValueError(f"{path}: invalid GLB header")
        _version, _total_len = struct.unpack("<II", data[4:12])
        offset = 12
        while offset + 8 <= len(data):
            chunk_len, chunk_type = struct.unpack("<II", data[offset : offset + 8])
            offset += 8
            if offset + chunk_len > len(data):
                raise ValueError(f"{path}: truncated GLB chunk")
            if chunk_type == GLB_JSON_CHUNK:
                return json.loads(data[offset : offset + chunk_len].decode("utf-8"))
            offset += chunk_len
        raise ValueError(f"{path}: no JSON chunk found in GLB")
    return json.loads(data.decode("utf-8"))


def _names_of(entries: list, include_uri: bool = False) -> list[str]:
    out: list[str] = []
    for item in entries:
        if not isinstance(item, dict):
            continue
        name = item.get("name")
        if isinstance(name, str) and name.strip():
            out.append(name.strip())
        if include_uri:
            uri = item.get("uri")
            if isinstance(uri, str) and uri.strip() and not uri.startswith("data:"):
                out.append(uri.strip())
    return out


def _flatten_strings(obj: object) -> list[str]:
    if isinstance(obj, str):
        return [obj] if obj.strip() else []
    if isinstance(obj, dict):
        out: list[str] = []
        for v in obj.values():
            out.extend(_flatten_strings(v))
        return out
    if isinstance(obj, list):
        out = []
        for v in obj:
            out.extend(_flatten_strings(v))
        return out
    return []


def load_rejected_uploaders(path: Path) -> set[str]:
    """Read rejected uploader names from a text file (one per line) or markdown table."""
    names: set[str] = set()
    for raw in path.read_text().splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("|"):
            cells = [c.strip() for c in line.strip("|").split("|")]
            if cells and cells[0] and not set(cells[0]) <= {"-", ":"} and cells[0].lower() not in {"source / uploader", "uploader", "source"}:
                names.add(cells[0].lower())
        else:
            names.add(line.lower())
    return names


def scan_gltf(
    path: Path,
    uploader: str | None = None,
    rejected_uploaders: set[str] | None = None,
    description: str | None = None,
) -> dict:
    """Inspect a .glb/.gltf file and return extracted names, rip flags, and Godot warnings."""
    doc = load_gltf_json(path)
    asset_meta = doc.get("asset", {}) if isinstance(doc.get("asset"), dict) else {}
    nodes = _names_of(doc.get("nodes", []))
    meshes = _names_of(doc.get("meshes", []))
    materials = _names_of(doc.get("materials", []))
    textures = _names_of(doc.get("textures", []))
    images = _names_of(doc.get("images", []), include_uri=True)
    asset_strings = _flatten_strings(asset_meta)

    fields = [
        ("asset", asset_strings),
        ("node", nodes),
        ("mesh", meshes),
        ("material", materials),
        ("texture", textures),
        ("image", images),
    ]
    if description:
        fields.append(("description", [description]))

    flags: list[dict] = []
    seen: set[tuple[str, str, str]] = set()
    for kind, values in fields:
        for val in values:
            for rule_id, pattern, reason in RIP_MARKERS:
                if pattern.search(val):
                    key = (rule_id, kind, val)
                    if key not in seen:
                        seen.add(key)
                        flags.append(
                            {"rule": rule_id, "field": kind, "value": val, "reason": reason}
                        )

    if uploader and rejected_uploaders and uploader.strip().lower() in rejected_uploaders:
        flags.append(
            {
                "rule": "rejected_uploader",
                "field": "uploader",
                "value": uploader.strip(),
                "reason": "Uploader appears on the rejected-uploader list",
            }
        )

    godot_warnings = [
        f"node '{n}' ends with '_vehicle' (Godot imports it as a VehicleBody3D rigidbody)"
        for n in nodes
        if n.lower().endswith("_vehicle")
    ]

    return {
        "file": str(path),
        "clean": len(flags) == 0,
        "asset": asset_meta,
        "nodes": nodes,
        "meshes": meshes,
        "materials": materials,
        "textures": textures,
        "images": images,
        "flags": flags,
        "godot_warnings": godot_warnings,
    }


def _print_report(report: dict) -> None:
    status = "CLEAN" if report["clean"] else "FLAGGED"
    print(f"=== {status}: {report['file']} ===")
    asset = report["asset"]
    if asset:
        print(f"  asset     : generator={asset.get('generator', '-')} copyright={asset.get('copyright', '-')}")
    for key in ("nodes", "meshes", "materials", "textures", "images"):
        vals = report[key]
        preview = ", ".join(vals[:12]) + (f" ... (+{len(vals) - 12} more)" if len(vals) > 12 else "")
        print(f"  {key:<9s} ({len(vals)}): {preview or '-'}")
    for w in report["godot_warnings"]:
        print(f"  WARN      : {w}")
    for f in report["flags"]:
        print(f"  FLAG [{f['rule']}] {f['field']}='{f['value']}' -> {f['reason']}")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("files", nargs="+", type=Path, help=".glb or .gltf files to scan")
    parser.add_argument("--json", action="store_true", help="Print JSON output")
    parser.add_argument("--uploader", type=str, default=None, help="Uploader handle to screen")
    parser.add_argument("--description", type=str, default=None, help="Source page description text")
    parser.add_argument("--rejected", type=Path, default=None, help="Rejected-uploaders file")
    args = parser.parse_args(argv)

    rejected = load_rejected_uploaders(args.rejected) if args.rejected and args.rejected.exists() else set()
    reports: list[dict] = []
    any_flagged = False
    for path in args.files:
        try:
            rep = scan_gltf(path, uploader=args.uploader, rejected_uploaders=rejected, description=args.description)
        except Exception as exc:
            print(f"ERROR {path}: {exc}", file=sys.stderr)
            return 1
        reports.append(rep)
        if not rep["clean"]:
            any_flagged = True

    if args.json:
        print(json.dumps(reports if len(reports) > 1 else reports[0], indent=2))
    else:
        for rep in reports:
            _print_report(rep)
    return 2 if any_flagged else 0


if __name__ == "__main__":
    sys.exit(main())
