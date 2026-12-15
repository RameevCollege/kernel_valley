#!/usr/bin/env python3
"""Generate game FX sound effects using stabilityai/stable-audio-open-1.0 on RTX 5060 Ti."""

from __future__ import annotations

import argparse
import json
from pathlib import Path
import sys
import time

# Allow local pure-python dependencies (e.g. torchsde) without mutating shared venv
_PYDEPS = Path(__file__).resolve().parent / "pydeps"
if _PYDEPS.is_dir() and str(_PYDEPS) not in sys.path:
    sys.path.insert(0, str(_PYDEPS))

import numpy as np
import soundfile as sf
import torch
from diffusers import StableAudioPipeline


DEFAULT_MODEL = "stabilityai/stable-audio-open-1.0"
DEFAULT_NEGATIVE = (
    "low quality, distortion, clipping, speech, vocals, singing, "
    "music loop, background noise, static hiss, muffled"
)


def parse_args() -> argparse.Namespace:
    p = argparse.ArgumentParser(description="Generate game FX with Stable Audio Open 1.0")
    p.add_argument("--prompt", help="Text description of the FX sound")
    p.add_argument("--negative", default=DEFAULT_NEGATIVE, help="Negative prompt")
    p.add_argument("--out", help="Output WAV path")
    p.add_argument("--batch", help="JSON manifest path for batch generation")
    p.add_argument("--duration", type=float, default=2.0, help="Audio duration in seconds (max 47)")
    p.add_argument("--steps", type=int, default=75, help="Diffusion inference steps")
    p.add_argument("--cfg", type=float, default=7.0, help="Classifier-free guidance scale")
    p.add_argument("--seed", type=int, default=42, help="Random seed")
    p.add_argument("--model", default=DEFAULT_MODEL, help="HF model id or local path")
    p.add_argument("--local-only", action="store_true", help="Load only from local HF cache")
    p.add_argument("--device", default="cuda:0", help="Torch device (default: cuda:0)")
    p.add_argument("--no-trim", action="store_true", help="Disable leading/trailing silence trim")
    return p.parse_args()


def trim_silence(audio: np.ndarray, sr: int, top_db: float = 42.0) -> np.ndarray:
    """Trim leading and trailing silence, preserving natural attack and a short fade-out."""
    mono = np.max(np.abs(audio), axis=1) if audio.ndim == 2 else np.abs(audio)
    peak = float(np.max(mono))
    if peak < 1e-6:
        return audio

    thresh = peak * (10.0 ** (-top_db / 20.0))
    # Use 10ms RMS/max envelope to avoid cutting reverb tails prematurely
    win = max(1, int(0.01 * sr))
    active = np.where(mono > thresh)[0]
    if len(active) == 0:
        return audio

    pre_roll = int(0.005 * sr)
    post_roll = int(0.040 * sr)
    start = max(0, int(active[0]) - pre_roll)
    end = min(len(audio), int(active[-1]) + post_roll)
    trimmed = audio[start:end].copy()

    # Smooth 20ms fade-out at the end to prevent clicks
    fade_len = min(int(0.020 * sr), len(trimmed) // 4)
    if fade_len > 1:
        fade = np.linspace(1.0, 0.0, fade_len, dtype=trimmed.dtype)
        if trimmed.ndim == 2:
            trimmed[-fade_len:] *= fade[:, None]
        else:
            trimmed[-fade_len:] *= fade
    return trimmed


def analyze_audio(audio: np.ndarray, sr: int) -> dict[str, float | bool | str]:
    """Compute acoustic quality metrics to verify the sound is real and clean."""
    if audio.size == 0 or not np.isfinite(audio).all():
        return {"ok": False, "reason": "empty_or_nonfinite"}

    mono = np.mean(audio, axis=1) if audio.ndim == 2 else audio
    dur = len(mono) / float(sr)
    peak = float(np.max(np.abs(audio)))
    rms = float(np.sqrt(np.mean(mono ** 2)))
    if peak < 0.02 or rms < 0.003:
        return {"ok": False, "reason": f"too_quiet(peak={peak:.4f},rms={rms:.4f})"}

    if dur < 0.06:
        return {"ok": False, "reason": f"too_short({dur:.3f}s)"}

    crest = peak / max(rms, 1e-9)
    if crest < 1.2 or crest > 15.0:
        return {"ok": False, "reason": f"bad_crest(crest={crest:.2f})"}

    active_ms = float(np.sum(np.abs(mono) > 0.1 * peak)) / float(sr) * 1000.0
    if dur < 0.12 or active_ms < 25.0:
        return {"ok": False, "reason": f"too_short_or_spiky(dur={dur:.3f}s,act={active_ms:.0f}ms)"}

    # Spectral centroid (Hz)
    n_fft = min(len(mono), 16384)
    spec = np.abs(np.fft.rfft(mono[:n_fft]))
    freqs = np.fft.rfftfreq(n_fft, d=1.0 / sr)
    spec_sum = float(np.sum(spec))
    centroid = float(np.sum(freqs * spec) / spec_sum) if spec_sum > 0 else 0.0

    peak_db = 20.0 * np.log10(max(peak, 1e-9))
    rms_db = 20.0 * np.log10(max(rms, 1e-9))
    return {
        "ok": True,
        "duration_s": round(dur, 3),
        "peak_db": round(peak_db, 2),
        "rms_db": round(rms_db, 2),
        "crest": round(crest, 2),
        "centroid_hz": round(centroid, 1),
    }


def generate_one(
    pipe: StableAudioPipeline,
    *,
    prompt: str,
    negative: str,
    out_path: Path,
    duration: float,
    steps: int,
    cfg: float,
    seed: int,
    device: str,
    do_trim: bool,
) -> dict:
    out_path.parent.mkdir(parents=True, exist_ok=True)
    sr = pipe.vae.sampling_rate

    last_metrics: dict = {}
    for attempt in range(3):
        cur_seed = seed + attempt * 1000
        generator = torch.Generator(device).manual_seed(cur_seed)
        t1 = time.monotonic()
        result = pipe(
            prompt,
            negative_prompt=negative,
            num_inference_steps=steps,
            audio_end_in_s=float(duration),
            num_waveforms_per_prompt=1,
            guidance_scale=cfg,
            generator=generator,
        )
        gen_s = time.monotonic() - t1

        audio = result.audios[0].T.float().cpu().numpy()
        if do_trim:
            audio = trim_silence(audio, sr)

        peak = float(np.max(np.abs(audio)))
        if peak > 1e-6:
            audio = audio * (0.891 / peak)

        metrics = analyze_audio(audio, sr)
        metrics["gen_s"] = round(gen_s, 2)
        metrics["seed"] = cur_seed
        metrics["out"] = str(out_path)
        last_metrics = metrics
        if metrics.get("ok"):
            sf.write(str(out_path), audio, sr, subtype="PCM_16")
            return metrics
        print(f"  [retry {attempt + 1}] {out_path.name} failed check: {metrics.get('reason')}")

    # Save last attempt if all retries failed so user can inspect
    sf.write(str(out_path), audio, sr, subtype="PCM_16")
    return last_metrics


def main() -> int:
    args = parse_args()
    if not args.batch and (not args.prompt or not args.out):
        print("ERROR: provide either --batch or both --prompt and --out", file=sys.stderr)
        return 2

    if not torch.cuda.is_available():
        print("ERROR: CUDA is not available", file=sys.stderr)
        return 1

    print(f"Using CUDA device 0: {torch.cuda.get_device_name(0)}")
    t0 = time.monotonic()
    pipe = StableAudioPipeline.from_pretrained(
        args.model,
        torch_dtype=torch.float16,
        local_files_only=args.local_only,
    ).to(args.device)
    print(f"Model loaded in {time.monotonic() - t0:.2f}s")

    if args.batch:
        manifest = json.loads(Path(args.batch).read_text(encoding="utf-8"))
        items = manifest["items"] if isinstance(manifest, dict) else manifest
        report = []
        for idx, item in enumerate(items, 1):
            name = item.get("name", f"item_{idx}")
            print(f"[{idx}/{len(items)}] Generating {name}...")
            res = generate_one(
                pipe,
                prompt=item["prompt"],
                negative=item.get("negative", args.negative),
                out_path=Path(item["out"]),
                duration=float(item.get("duration", args.duration)),
                steps=int(item.get("steps", args.steps)),
                cfg=float(item.get("cfg", args.cfg)),
                seed=int(item.get("seed", args.seed + idx)),
                device=args.device,
                do_trim=not args.no_trim and bool(item.get("trim", True)),
            )
            res["name"] = name
            report.append(res)
            status = "OK" if res.get("ok") else f"FAIL({res.get('reason')})"
            print(
                f"  -> {status} | {res.get('duration_s', 0):.2f}s | "
                f"RMS {res.get('rms_db', 0)} dB | centroid {res.get('centroid_hz', 0)} Hz | "
                f"{res.get('gen_s', 0)}s"
            )

        report_path = Path(args.batch).with_suffix(".report.json")
        report_path.write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding="utf-8")
        failed = [r for r in report if not r.get("ok")]
        print(f"Batch complete: {len(report) - len(failed)}/{len(report)} OK. Report: {report_path}")
        return 1 if failed else 0

    res = generate_one(
        pipe,
        prompt=args.prompt,
        negative=args.negative,
        out_path=Path(args.out),
        duration=args.duration,
        steps=args.steps,
        cfg=args.cfg,
        seed=args.seed,
        device=args.device,
        do_trim=not args.no_trim,
    )
    print(json.dumps(res, indent=2, ensure_ascii=False))
    return 0 if res.get("ok") else 1


if __name__ == "__main__":
    raise SystemExit(main())
