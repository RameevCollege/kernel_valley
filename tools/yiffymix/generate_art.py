#!/usr/bin/env python3
"""Generate game graphic assets using YiffyMix v52-XL and v62-NoobXL on RTX 5060 Ti."""

from __future__ import annotations

import argparse
import gc
import json
from pathlib import Path
import shutil
import sys
import time

from collections import deque
import numpy as np
from PIL import Image
import torch
from diffusers import DDPMScheduler, StableDiffusionXLPipeline


MODELS = {
    "v52": {
        "path": "/srv/storage/docs/VibeCoding/llm_models/stable_diffusion/YiffyMix-v52-XL/yiffymix_v52XL.safetensors",
        "steps": 12,
        "cfg": 4.0,
    },
    "v62": {
        "path": "/srv/storage/docs/VibeCoding/llm_models/stable_diffusion/YiffyMix-v62-NoobXL/yiffymix_v62Noobxl.safetensors",
        "steps": 16,
        "cfg": 4.0,
    },
}

DEFAULT_NEGATIVE = (
    "lowres, bad anatomy, bad hands, text, error, missing fingers, extra digit, "
    "fewer digits, cropped, worst quality, low quality, normal quality, jpeg artifacts, "
    "signature, watermark, username, blurry, nsfw, nude, explicit"
)


def parse_args() -> argparse.Namespace:
    p = argparse.ArgumentParser(description="Generate Kernel Valley art with YiffyMix v52 & v62")
    p.add_argument("--manifest", required=True, help="JSON manifest path")
    p.add_argument("--models", default="v52,v62", help="Comma-separated models: v52,v62")
    p.add_argument("--device", default="cuda:0", help="Torch device (default: cuda:0)")
    return p.parse_args()


def check_image(img: Image.Image) -> dict:
    arr = np.asarray(img.convert("RGB"), dtype=np.float32)
    mean = float(arr.mean())
    std = float(arr.std())
    p5, p95 = float(np.percentile(arr, 5)), float(np.percentile(arr, 95))
    ok = std >= 18.0 and (p95 - p5) >= 40.0 and 10.0 <= mean <= 245.0
    return {
        "ok": ok,
        "mean": round(mean, 1),
        "std": round(std, 1),
        "p5": round(p5, 1),
        "p95": round(p95, 1),
    }


def make_transparent_sprite(img: Image.Image, target_size: int = 64) -> Image.Image:
    """Remove border-connected white/light background, tight-crop, pad square, and resize."""
    rgba = img.convert("RGBA")
    arr = np.asarray(rgba, dtype=np.uint8).copy()
    h, w, _ = arr.shape
    rgb = arr[:, :, :3].astype(np.int16)

    # Border-connected flood fill for near-white / light-gray background
    is_bg_cand = (rgb[:, :, 0] > 225) & (rgb[:, :, 1] > 225) & (rgb[:, :, 2] > 225) & (
        np.max(rgb, axis=2) - np.min(rgb, axis=2) < 28
    )
    visited = np.zeros((h, w), dtype=bool)
    q: deque[tuple[int, int]] = deque()

    for x in range(w):
        if is_bg_cand[0, x]:
            visited[0, x] = True
            q.append((0, x))
        if is_bg_cand[h - 1, x]:
            visited[h - 1, x] = True
            q.append((h - 1, x))
    for y in range(h):
        if is_bg_cand[y, 0] and not visited[y, 0]:
            visited[y, 0] = True
            q.append((y, 0))
        if is_bg_cand[y, w - 1] and not visited[y, w - 1]:
            visited[y, w - 1] = True
            q.append((y, w - 1))

    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and is_bg_cand[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))

    arr[visited, 3] = 0
    # Tight-crop to non-transparent bounding box
    ys, xs = np.where(arr[:, :, 3] > 0)
    if len(ys) > 0 and len(xs) > 0:
        y0, y1 = int(ys.min()), int(ys.max()) + 1
        x0, x1 = int(xs.min()), int(xs.max()) + 1
        cropped = Image.fromarray(arr[y0:y1, x0:x1], mode="RGBA")
    else:
        cropped = Image.fromarray(arr, mode="RGBA")

    # Pad to square with 6% margin so sprite fills tile nicely
    cw, ch = cropped.size
    side = int(max(cw, ch) * 1.12)
    square = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    square.paste(cropped, ((side - cw) // 2, (side - ch) // 2))
    return square.resize((target_size, target_size), Image.Resampling.LANCZOS)


def load_pipe(model_key: str, device: str) -> StableDiffusionXLPipeline:
    cfg = MODELS[model_key]
    t0 = time.monotonic()
    pipe = StableDiffusionXLPipeline.from_single_file(
        cfg["path"],
        torch_dtype=torch.float16,
        use_safetensors=True,
    )
    pipe.scheduler = DDPMScheduler.from_config(pipe.scheduler.config)
    pipe = pipe.to(device)
    pipe.set_progress_bar_config(disable=True)
    print(f"Loaded YiffyMix {model_key} in {time.monotonic() - t0:.2f}s")
    return pipe


def main() -> int:
    args = parse_args()
    if not torch.cuda.is_available():
        print("ERROR: CUDA is not available", file=sys.stderr)
        return 1

    print(f"Using CUDA device 0: {torch.cuda.get_device_name(0)}")
    manifest = json.loads(Path(args.manifest).read_text(encoding="utf-8"))
    items = manifest["items"]
    out_root = Path(manifest["out_root"])
    model_keys = [m.strip() for m in args.models.split(",") if m.strip() in MODELS]

    report: list[dict] = []

    for model_key in model_keys:
        mcfg = MODELS[model_key]
        pipe = load_pipe(model_key, args.device)
        model_dir = out_root / model_key
        model_dir.mkdir(parents=True, exist_ok=True)

        for idx, item in enumerate(items, 1):
            name = item["name"]
            w = int(item.get("width", 1024))
            h = int(item.get("height", 1024))
            seed = int(item.get("seed", 1000 + idx))
            prompt = item["prompt"]
            negative = item.get("negative", DEFAULT_NEGATIVE)

            out_file = model_dir / f"{name}.png"
            metrics: dict = {}
            img: Image.Image | None = None

            for attempt in range(3):
                cur_seed = seed + attempt * 100
                gen = torch.Generator(args.device).manual_seed(cur_seed)
                t1 = time.monotonic()
                res = pipe(
                    prompt=prompt,
                    negative_prompt=negative,
                    width=w,
                    height=h,
                    num_inference_steps=mcfg["steps"],
                    guidance_scale=mcfg["cfg"],
                    generator=gen,
                )
                gen_s = time.monotonic() - t1
                img = res.images[0]
                metrics = check_image(img)
                metrics.update({
                    "name": name,
                    "model": model_key,
                    "seed": cur_seed,
                    "size": f"{w}x{h}",
                    "gen_s": round(gen_s, 2),
                    "out": str(out_file),
                })
                if metrics["ok"]:
                    break
                print(f"  [retry {attempt + 1}] {model_key}/{name} failed check: {metrics}")

            assert img is not None
            img.save(out_file, format="PNG")

            # If this model is the preferred one for this asset, copy to game assets
            if item.get("prefer", "v62") == model_key:
                if item.get("game_out"):
                    game_path = Path(item["game_out"])
                    game_path.parent.mkdir(parents=True, exist_ok=True)
                    shutil.copy2(out_file, game_path)
                if item.get("sprite_64_out"):
                    sp_path = Path(item["sprite_64_out"])
                    sp_path.parent.mkdir(parents=True, exist_ok=True)
                    if item.get("remove_bg"):
                        small = make_transparent_sprite(img, int(item.get("sprite_size", 64)))
                    else:
                        small = img.resize((64, 64), Image.Resampling.LANCZOS)
                    small.save(sp_path, format="PNG")

            report.append(metrics)
            status = "OK" if metrics["ok"] else "FAIL"
            print(f"[{model_key} {idx}/{len(items)}] {name}: {status} | std={metrics['std']} | {metrics['gen_s']}s")

        del pipe
        gc.collect()
        torch.cuda.empty_cache()

    rep_path = Path(args.manifest).with_suffix(".report.json")
    rep_path.write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding="utf-8")
    failed = [r for r in report if not r.get("ok")]
    print(f"Done: {len(report) - len(failed)}/{len(report)} OK. Report: {rep_path}")
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
