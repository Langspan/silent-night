#!/usr/bin/env python3
"""Generic ffmpeg video assembly and export verification for Godot Movie Maker captures.

Never commit video files to the repository; write raw clips and assembled MP4s to an
external or gitignored directory.

Subcommands:
    python3 tools/video_assemble.py assemble --manifest <timeline.json> --out <out.mp4>
        [--audio <mix.wav>] [--fps 60] [--width 1920] [--height 1080] [--crf 17]
        [--max-mb 100] [--contact-sheet <grid.png>]

    python3 tools/video_assemble.py check <video.mp4>
        [--width 1920] [--height 1080] [--fps 60] [--max-mb 100] [--min-sec 0] [--max-sec 0]
        [--no-faststart]

Timeline JSON format:
    {
      "clips": [
        {
          "shot": "demo_orbit",
          "avi": "/tmp/demo_orbit.avi",
          "start_frame": 2,
          "frames": 120,
          "fade_in_s": 0.25,
          "fade_out_s": 0.25
        }
      ]
    }
"""
import argparse
import json
import struct
import subprocess
import sys
import tempfile
from pathlib import Path


def _run(cmd: list[str]) -> subprocess.CompletedProcess[str]:
    proc = subprocess.run(cmd, capture_output=True, text=True)
    if proc.returncode != 0:
        raise RuntimeError(
            f"command failed ({proc.returncode}): {' '.join(cmd[:10])}\n{proc.stderr[-1500:]}"
        )
    return proc


def check_mp4_faststart(path: Path) -> tuple[bool, list[str]]:
    """Inspect top-level ISO BMFF / MP4 boxes and verify 'moov' appears before 'mdat'."""
    boxes: list[str] = []
    size_total = path.stat().st_size
    offset = 0
    with path.open("rb") as fh:
        while offset + 8 <= size_total:
            fh.seek(offset)
            header = fh.read(8)
            if len(header) < 8:
                break
            box_size, box_type_raw = struct.unpack(">I4s", header)
            box_type = box_type_raw.decode("ascii", errors="replace")
            if box_size == 1:
                ext = fh.read(8)
                if len(ext) < 8:
                    break
                box_size = struct.unpack(">Q", ext)[0]
            elif box_size == 0:
                box_size = size_total - offset
            if box_size < 8:
                break
            boxes.append(box_type)
            offset += box_size
    moov_idx = boxes.index("moov") if "moov" in boxes else -1
    mdat_idx = boxes.index("mdat") if "mdat" in boxes else -1
    return (moov_idx >= 0 and mdat_idx >= 0 and moov_idx < mdat_idx), boxes


def probe_video(path: Path) -> dict:
    """Return parsed ffprobe metadata for a video file."""
    proc = _run(
        [
            "ffprobe",
            "-v",
            "quiet",
            "-print_format",
            "json",
            "-show_format",
            "-show_streams",
            str(path),
        ]
    )
    return json.loads(proc.stdout)


def _parse_rate(rate_str: str) -> float:
    if not rate_str or rate_str == "0/0":
        return 0.0
    if "/" in rate_str:
        num, den = rate_str.split("/", 1)
        return float(num) / max(float(den), 1e-9)
    return float(rate_str)


def check_export(
    path: Path,
    width: int | None = None,
    height: int | None = None,
    fps: float | None = None,
    max_mb: float | None = None,
    min_sec: float | None = None,
    max_sec: float | None = None,
    require_faststart: bool = True,
    require_yuv420p: bool = True,
) -> tuple[bool, list[str], dict]:
    """Verify video size, resolution, fps, pixel format, duration, and MP4 faststart."""
    errors: list[str] = []
    summary: dict = {"file": str(path)}
    if not path.exists():
        return False, [f"missing output file: {path}"], summary
    size_bytes = path.stat().st_size
    size_mb = size_bytes / (1024.0 * 1024.0)
    summary["size_bytes"] = size_bytes
    summary["size_mb"] = round(size_mb, 3)
    if size_bytes == 0:
        errors.append("video file is empty (0 bytes)")
        return False, errors, summary
    if max_mb is not None and max_mb > 0 and size_mb > max_mb:
        errors.append(f"file size {size_mb:.2f} MB exceeds limit {max_mb:.2f} MB")

    info = probe_video(path)
    v_streams = [s for s in info.get("streams", []) if s.get("codec_type") == "video"]
    if not v_streams:
        errors.append("no video stream found")
        return False, errors, summary
    vs = v_streams[0]
    w = int(vs.get("width", 0))
    h = int(vs.get("height", 0))
    actual_fps = _parse_rate(str(vs.get("avg_frame_rate") or vs.get("r_frame_rate") or "0"))
    pix_fmt = str(vs.get("pix_fmt", ""))
    duration = float(info.get("format", {}).get("duration") or vs.get("duration") or 0.0)
    summary.update(
        {
            "width": w,
            "height": h,
            "fps": round(actual_fps, 3),
            "pix_fmt": pix_fmt,
            "duration_sec": round(duration, 3),
            "codec": vs.get("codec_name", ""),
        }
    )

    if width is not None and w != width:
        errors.append(f"width {w} != expected {width}")
    if height is not None and h != height:
        errors.append(f"height {h} != expected {height}")
    if fps is not None and abs(actual_fps - fps) > 0.25:
        errors.append(f"fps {actual_fps:.2f} != expected {fps:.2f}")
    if require_yuv420p and pix_fmt != "yuv420p":
        errors.append(f"pixel format '{pix_fmt}' != 'yuv420p' (required for player compatibility)")
    if min_sec is not None and min_sec > 0 and duration < min_sec:
        errors.append(f"duration {duration:.2f}s < min {min_sec:.2f}s")
    if max_sec is not None and max_sec > 0 and duration > max_sec:
        errors.append(f"duration {duration:.2f}s > max {max_sec:.2f}s")

    if require_faststart and path.suffix.lower() in {".mp4", ".mov", ".m4v"}:
        is_fast, boxes = check_mp4_faststart(path)
        summary["faststart"] = is_fast
        summary["boxes"] = boxes[:8]
        if not is_fast:
            errors.append(
                f"MP4 is not faststart (moov must precede mdat; top boxes={boxes[:8]}). "
                "Re-encode with -movflags +faststart."
            )
    return len(errors) == 0, errors, summary


def build_contact_sheet(video_path: Path, out_png: Path, cols: int = 4, rows: int = 2) -> None:
    """Extract an evenly spaced grid of frames from `video_path` into one review PNG."""
    info = probe_video(video_path)
    duration = max(float(info.get("format", {}).get("duration") or 1.0), 0.1)
    total_tiles = cols * rows
    with tempfile.TemporaryDirectory() as tmp:
        tmp_dir = Path(tmp)
        tiles: list[Path] = []
        for idx in range(total_tiles):
            ts = duration * ((idx + 0.5) / float(total_tiles))
            tile = tmp_dir / f"tile_{idx:02d}.png"
            _run(
                [
                    "ffmpeg",
                    "-y",
                    "-v",
                    "error",
                    "-ss",
                    f"{ts:.3f}",
                    "-i",
                    str(video_path),
                    "-vf",
                    "scale=480:270:flags=lanczos",
                    "-vframes",
                    "1",
                    str(tile),
                ]
            )
            tiles.append(tile)
        inputs: list[str] = []
        for tile in tiles:
            inputs += ["-i", str(tile)]
        layout = "|".join(f"{(i % cols) * 480}_{(i // cols) * 270}" for i in range(total_tiles))
        stack_in = "".join(f"[{i}:v]" for i in range(total_tiles))
        out_png.parent.mkdir(parents=True, exist_ok=True)
        _run(
            [
                "ffmpeg",
                "-y",
                "-v",
                "error",
                *inputs,
                "-filter_complex",
                f"{stack_in}xstack=inputs={total_tiles}:layout={layout}[out]",
                "-map",
                "[out]",
                str(out_png),
            ]
        )


def assemble(
    manifest_path: Path,
    out_mp4: Path,
    fps: int = 60,
    width: int = 1920,
    height: int = 1080,
    crf: int = 17,
    audio_path: Path | None = None,
    contact_sheet: Path | None = None,
) -> None:
    """Trim Movie Maker clips per manifest, concat, mux optional audio, and encode faststart MP4."""
    payload = json.loads(manifest_path.read_text())
    clips = payload.get("clips", [])
    if not clips:
        raise ValueError(f"manifest {manifest_path} contains no clips")
    out_mp4.parent.mkdir(parents=True, exist_ok=True)

    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        seg_paths: list[Path] = []
        for idx, clip in enumerate(clips):
            src = Path(clip["avi"])
            if not src.exists():
                raise FileNotFoundError(f"missing clip file: {src}")
            start_f = int(clip.get("start_frame", 0))
            count_f = int(clip["frames"])
            end_f = start_f + count_f
            dur_s = float(count_f) / float(fps)
            vf = [
                f"trim=start_frame={start_f}:end_frame={end_f}",
                "setpts=PTS-STARTPTS",
                f"fps={fps}",
                f"scale={width}:{height}:flags=lanczos:in_range=auto:out_range=tv",
                "format=yuv420p",
            ]
            fade_in = float(clip.get("fade_in_s", 0.0))
            fade_out = float(clip.get("fade_out_s", 0.0))
            if fade_in > 0.0:
                vf.append(f"fade=t=in:st=0:d={fade_in:.2f}")
            if fade_out > 0.0 and dur_s > fade_out:
                vf.append(f"fade=t=out:st={dur_s - fade_out:.2f}:d={fade_out:.2f}")
            seg = work / f"seg_{idx:03d}.mp4"
            _run(
                [
                    "ffmpeg",
                    "-y",
                    "-v",
                    "error",
                    "-i",
                    str(src),
                    "-vf",
                    ",".join(vf),
                    "-c:v",
                    "libx264",
                    "-preset",
                    "fast",
                    "-crf",
                    "12",
                    "-pix_fmt",
                    "yuv420p",
                    "-an",
                    str(seg),
                ]
            )
            seg_paths.append(seg)

        concat_txt = work / "concat.txt"
        concat_txt.write_text("\n".join(f"file '{p}'" for p in seg_paths) + "\n")
        cmd = [
            "ffmpeg",
            "-y",
            "-v",
            "error",
            "-f",
            "concat",
            "-safe",
            "0",
            "-i",
            str(concat_txt),
        ]
        if audio_path is not None:
            cmd += ["-i", str(audio_path), "-map", "0:v:0", "-map", "1:a:0"]
        else:
            cmd += ["-map", "0:v:0"]
        cmd += [
            "-c:v",
            "libx264",
            "-profile:v",
            "high",
            "-preset",
            "medium",
            "-crf",
            str(crf),
            "-pix_fmt",
            "yuv420p",
            "-color_range",
            "tv",
        ]
        if audio_path is not None:
            cmd += ["-c:a", "aac", "-b:a", "192k", "-shortest"]
        else:
            cmd += ["-an"]
        cmd += ["-movflags", "+faststart", str(out_mp4)]
        _run(cmd)

    if contact_sheet is not None:
        build_contact_sheet(out_mp4, contact_sheet)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="cmd", required=True)

    p_asm = sub.add_parser("assemble", help="Trim, concatenate, encode faststart MP4, and verify.")
    p_asm.add_argument("--manifest", type=Path, required=True)
    p_asm.add_argument("--out", type=Path, required=True)
    p_asm.add_argument("--audio", type=Path, default=None)
    p_asm.add_argument("--fps", type=int, default=60)
    p_asm.add_argument("--width", type=int, default=1920)
    p_asm.add_argument("--height", type=int, default=1080)
    p_asm.add_argument("--crf", type=int, default=17)
    p_asm.add_argument("--max-mb", type=float, default=None)
    p_asm.add_argument("--contact-sheet", type=Path, default=None)

    p_chk = sub.add_parser("check", help="Verify size, resolution, fps, pix_fmt, and faststart.")
    p_chk.add_argument("video", type=Path)
    p_chk.add_argument("--width", type=int, default=None)
    p_chk.add_argument("--height", type=int, default=None)
    p_chk.add_argument("--fps", type=float, default=None)
    p_chk.add_argument("--max-mb", type=float, default=None)
    p_chk.add_argument("--min-sec", type=float, default=None)
    p_chk.add_argument("--max-sec", type=float, default=None)
    p_chk.add_argument("--no-faststart", action="store_true")
    p_chk.add_argument("--json", action="store_true")

    args = parser.parse_args(argv)
    if args.cmd == "assemble":
        assemble(
            args.manifest,
            args.out,
            fps=args.fps,
            width=args.width,
            height=args.height,
            crf=args.crf,
            audio_path=args.audio,
            contact_sheet=args.contact_sheet,
        )
        ok, errs, info = check_export(
            args.out,
            width=args.width,
            height=args.height,
            fps=float(args.fps),
            max_mb=args.max_mb,
            require_faststart=True,
        )
        print(json.dumps(info, indent=2))
        if not ok:
            for e in errs:
                print("FAIL  " + e, file=sys.stderr)
            return 1
        print(f"OK    assembled and verified {args.out}")
        return 0

    ok, errs, info = check_export(
        args.video,
        width=args.width,
        height=args.height,
        fps=args.fps,
        max_mb=args.max_mb,
        min_sec=args.min_sec,
        max_sec=args.max_sec,
        require_faststart=not args.no_faststart,
    )
    if args.json:
        print(json.dumps({"ok": ok, "errors": errs, "info": info}, indent=2))
    else:
        status = "OK" if ok else "FAIL"
        print(
            f"{status:4s}  {args.video}  {info.get('width', 0)}x{info.get('height', 0)} "
            f"@ {info.get('fps', 0)} fps  {info.get('duration_sec', 0)} s  "
            f"{info.get('size_mb', 0)} MB  faststart={info.get('faststart', 'n/a')}"
        )
        for e in errs:
            print("  ERROR: " + e, file=sys.stderr)
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
