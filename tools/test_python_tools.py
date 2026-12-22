#!/usr/bin/env python3
"""Unit and integration tests for the template's Python tools.

Run with:
    python3 -m unittest discover -s tools -p 'test_*.py' -v
"""
import importlib.util
import json
import os
from pathlib import Path
import shutil
import struct
import subprocess
import sys
import tempfile
import unittest

TOOLS_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS_DIR))
sys.path.insert(0, str(TOOLS_DIR / "blender"))

import check_project
import ensure_lods
import gltf_provenance_scan
import video_assemble


def _write_glb(path: Path, doc: dict) -> None:
    raw_json = json.dumps(doc).encode("utf-8")
    pad = (4 - (len(raw_json) % 4)) % 4
    raw_json += b" " * pad
    total_len = 12 + 8 + len(raw_json)
    header = struct.pack("<4sII", b"glTF", 2, total_len)
    chunk = struct.pack("<II", len(raw_json), 0x4E4F534A) + raw_json
    path.write_bytes(header + chunk)


class TestCheckProject(unittest.TestCase):
    def _make_mini_repo(self, root: Path) -> None:
        (root / "scripts" / "core").mkdir(parents=True)
        (root / "tests").mkdir(parents=True)
        (root / "CLAUDE.md").write_text(
            "# Game\n\n## Core rules\n\n1. **Rule one.** [check: tools/check.sh]\n"
        )
        (root / "scripts" / "core" / "sample.gd").write_text("extends RefCounted\nvar x: int = 1\n")
        (root / "scripts" / "core" / "sample.gd.uid").write_text("uid://sample\n")
        (root / "tests" / "test_sample.gd").write_text(
            "extends TestCase\nfunc test_ok() -> void:\n\tpass\n"
        )
        (root / "tests" / "test_sample.gd.uid").write_text("uid://test_sample\n")

    def _run_in_repo(self, root: Path, home_pw: Path, ci: bool = False, strict_core: bool = False):
        orig = (
            check_project.ROOT,
            check_project.PRIVATE_WORDS,
            check_project.PRIVATE_WORDS_HOME,
            check_project.STRICT_DETERMINISTIC_CORE,
            os.environ.get("CI"),
        )
        try:
            check_project.ROOT = root
            check_project.PRIVATE_WORDS = root / ".private-words"
            check_project.PRIVATE_WORDS_HOME = home_pw
            check_project.STRICT_DETERMINISTIC_CORE = strict_core
            if ci:
                os.environ["CI"] = "true"
            else:
                os.environ.pop("CI", None)
            rc = check_project.main()
            return rc, list(check_project.errors)
        finally:
            (
                check_project.ROOT,
                check_project.PRIVATE_WORDS,
                check_project.PRIVATE_WORDS_HOME,
                check_project.STRICT_DETERMINISTIC_CORE,
                prev_ci,
            ) = orig
            if prev_ci is None:
                os.environ.pop("CI", None)
            else:
                os.environ["CI"] = prev_ci

    def test_private_words_missing_fails_locally_and_passes_in_ci(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp) / "repo"
            self._make_mini_repo(root)
            missing_home = Path(tmp) / "no-such-pw"
            rc_local, errs_local = self._run_in_repo(root, missing_home, ci=False)
            self.assertEqual(rc_local, 1)
            self.assertTrue(any("no private-words list" in e for e in errs_local))

            rc_ci, errs_ci = self._run_in_repo(root, missing_home, ci=True)
            self.assertEqual(rc_ci, 0, errs_ci)

    def test_private_words_catches_leak_from_home_config(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp) / "repo"
            self._make_mini_repo(root)
            home_pw = Path(tmp) / "private-words"
            home_pw.write_text("secretwordxyz\n")
            (root / "README.md").write_text("hello secretwordxyz\n")
            rc, errs = self._run_in_repo(root, home_pw)
            self.assertEqual(rc, 1)
            self.assertTrue(any("contains a private word" in e for e in errs))

    def test_missing_uid_index_linkage_and_strict_core(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp) / "repo"
            self._make_mini_repo(root)
            home_pw = Path(tmp) / "private-words"
            home_pw.write_text("unlikelytoken\n")
            (root / "scripts" / "core" / "sample.gd.uid").unlink()
            (root / "scripts" / "core" / "sample.gd").write_text(
                "extends RefCounted\nvar f: float = 1.0\n"
            )
            (root / "docs").mkdir()
            (root / "docs" / "INDEX.md").write_text("Row: `test_ok` and `test_missing_one`\n")
            rc, errs = self._run_in_repo(root, home_pw, strict_core=True)
            self.assertEqual(rc, 1)
            self.assertTrue(any("missing sample.gd.uid" in e for e in errs))
            self.assertTrue(any("test_missing_one" in e for e in errs))
            self.assertTrue(any("non-deterministic code" in e for e in errs))


class TestEnsureLods(unittest.TestCase):
    def test_detects_and_applies_lod_and_shadow_flags(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            imp = root / "crate.glb.import"
            imp.write_text("[params]\nmeshes/generate_lods=false\n")
            self.assertEqual(ensure_lods.main(["--root", str(root)]), 1)
            self.assertEqual(ensure_lods.main(["--root", str(root), "--apply"]), 0)
            txt = imp.read_text()
            self.assertIn("meshes/generate_lods=true", txt)
            self.assertIn("meshes/create_shadow_meshes=true", txt)
            self.assertEqual(ensure_lods.main(["--root", str(root)]), 0)


class TestGltfProvenanceScan(unittest.TestCase):
    def test_clean_glb_passes(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            p = Path(tmp) / "clean.glb"
            _write_glb(
                p,
                {
                    "asset": {"version": "2.0", "generator": "Blender 5.3", "copyright": "CC0 1.0"},
                    "nodes": [{"name": "Hull"}, {"name": "Turret"}, {"name": "Muzzle"}],
                    "materials": [{"name": "Paint_Olive"}, {"name": "Steel_Dark"}],
                    "images": [{"name": "armor_albedo.png"}],
                },
            )
            rep = gltf_provenance_scan.scan_gltf(p)
            self.assertTrue(rep["clean"], rep["flags"])
            self.assertEqual(rep["godot_warnings"], [])
            self.assertEqual(gltf_provenance_scan.main([str(p)]), 0)

    def test_flags_known_rip_markers_and_godot_vehicle_warning(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            p = Path(tmp) / "suspect.glb"
            _write_glb(
                p,
                {
                    "asset": {"version": "2.0", "generator": "SketchUp 2022"},
                    "nodes": [{"name": "vehicle#blister1"}, {"name": "SK_Rifle_LOD0"}, {"name": "my_vehicle"}],
                    "materials": [{"name": "hull_co"}, {"name": "armor_nohq"}, {"name": "Color_B08"}],
                    "images": [{"name": "AnyConv_com__tex.png", "uri": "war_thunder_camo.png"}],
                },
            )
            rej = Path(tmp) / "rejected.txt"
            rej.write_text("| Source / Uploader | Date | Reason |\n|---|---|---|\n| BadRipper99 | 2026-12-21 | rip |\n")
            rc = gltf_provenance_scan.main(
                ["--uploader", "BadRipper99", "--rejected", str(rej), "--description", "Made for Arma 3", str(p)]
            )
            self.assertEqual(rc, 2)
            rep = gltf_provenance_scan.scan_gltf(
                p,
                uploader="BadRipper99",
                rejected_uploaders=gltf_provenance_scan.load_rejected_uploaders(rej),
                description="Made for Arma 3",
            )
            rules = {f["rule"] for f in rep["flags"]}
            for expected in (
                "arma_rv_suffix",
                "war_thunder",
                "sketchup_dump",
                "unreal_rip",
                "ripper_converter",
                "commercial_game_name",
                "commissioned_or_made_for",
                "rejected_uploader",
            ):
                self.assertIn(expected, rules, f"missing expected rule {expected}")
            self.assertEqual(len(rep["godot_warnings"]), 1)


class TestVideoAssemble(unittest.TestCase):
    @unittest.skipUnless(shutil.which("ffmpeg") and shutil.which("ffprobe"), "ffmpeg/ffprobe required")
    def test_assemble_and_check_faststart_and_rejects_bad_exports(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            td = Path(tmp)
            clip_a = td / "clip_a.avi"
            clip_b = td / "clip_b.avi"
            for clip, color in ((clip_a, "blue"), (clip_b, "green")):
                subprocess.run(
                    [
                        "ffmpeg",
                        "-y",
                        "-v",
                        "error",
                        "-f",
                        "lavfi",
                        "-i",
                        f"color=c={color}:s=320x180:r=30:d=1.0",
                        "-c:v",
                        "mjpeg",
                        str(clip),
                    ],
                    check=True,
                )
            manifest = td / "timeline.json"
            manifest.write_text(
                json.dumps(
                    {
                        "clips": [
                            {"shot": "a", "avi": str(clip_a), "start_frame": 2, "frames": 15, "fade_in_s": 0.1},
                            {"shot": "b", "avi": str(clip_b), "start_frame": 0, "frames": 15, "fade_out_s": 0.1},
                        ]
                    }
                )
            )
            out_mp4 = td / "assembled.mp4"
            sheet = td / "contact.png"
            rc = video_assemble.main(
                [
                    "assemble",
                    "--manifest",
                    str(manifest),
                    "--out",
                    str(out_mp4),
                    "--fps",
                    "30",
                    "--width",
                    "320",
                    "--height",
                    "180",
                    "--max-mb",
                    "5",
                    "--contact-sheet",
                    str(sheet),
                ]
            )
            self.assertEqual(rc, 0)
            self.assertTrue(out_mp4.exists())
            self.assertTrue(sheet.exists() and sheet.stat().st_size > 0)

            ok, errs, info = video_assemble.check_export(
                out_mp4, width=320, height=180, fps=30.0, max_mb=5.0, min_sec=0.8, max_sec=1.5
            )
            self.assertTrue(ok, errs)
            self.assertTrue(info["faststart"])

            # Wrong fps and wrong width must fail.
            ok_bad, errs_bad, _ = video_assemble.check_export(out_mp4, width=1920, fps=60.0)
            self.assertFalse(ok_bad)
            self.assertTrue(any("width" in e for e in errs_bad))
            self.assertTrue(any("fps" in e for e in errs_bad))

            # Non-faststart MP4 must fail faststart check.
            no_fast = td / "no_faststart.mp4"
            subprocess.run(
                [
                    "ffmpeg",
                    "-y",
                    "-v",
                    "error",
                    "-i",
                    str(out_mp4),
                    "-c",
                    "copy",
                    str(no_fast),
                ],
                check=True,
            )
            ok_nf, errs_nf, _ = video_assemble.check_export(no_fast, require_faststart=True)
            self.assertFalse(ok_nf)
            self.assertTrue(any("faststart" in e for e in errs_nf))


if __name__ == "__main__":
    unittest.main()
