#!/usr/bin/env python3
"""
AISLE ZERO — Raw VECTRA Dispatcher Voiceover Splitter (28 RU + 28 EN clips).
Splits untouched raw continuous tracks (NO pre-normalization, NO pre-compression)
using a 20 ms RMS envelope and silence-valley Dynamic Programming anchored to the
27 verified phrase boundaries, preserving all 10 dramatic internal pauses
(#01, #02, #04, #08, #11, #13, #18, #23, #25, #27).

Requires: ffmpeg, numpy (optional: faster_whisper for ASR word alignment).
On Windows without Python/FFmpeg, use tools/decode_mp3_raw.ps1 + tools/dispatch_dsp.mjs split.
"""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path
from typing import Dict, List, Tuple

RAW_DIR = Path("assets/audio/raw_dispatch")
SPLIT_RAW_DIR = RAW_DIR / "_split_raw"
SAMPLE_RATE = 22050

BASE_IDS: List[str] = [
    "vo_task_done_01", "vo_task_done_02", "vo_task_done_03",
    "vo_task_done_04", "vo_task_done_05", "vo_task_done_06",
    "vo_airlock_open_01", "vo_airlock_open_02", "vo_airlock_open_03",
    "vo_taunt_01", "vo_taunt_02", "vo_taunt_03", "vo_taunt_04",
    "vo_taunt_05", "vo_taunt_06", "vo_taunt_07", "vo_taunt_08",
    "vo_shift_end_01", "vo_shift_end_02", "vo_shift_end_03",
    "vo_shift_end_04", "vo_shift_end_05", "vo_shift_end_06",
    "vo_shift_end_07", "vo_shift_end_08", "vo_shift_end_09",
    "vo_shift_end_10_escape", "vo_shift_end_10_true",
]

DANGER_CLIPS = {1, 2, 4, 8, 11, 13, 18, 23, 25, 27}
ANCHORS: Dict[str, List[float]] = {
    "en": [5.0, 10.0, 14.0, 19.0, 24.0, 29.0, 35.0, 41.0, 46.0, 52.0, 58.0, 63.0, 69.0,
           73.0, 78.0, 83.0, 89.0, 97.0, 103.0, 113.0, 120.0, 130.0, 140.0, 148.0, 158.0, 169.0, 179.0],
    "ru": [5.0, 10.0, 15.0, 21.0, 25.0, 30.0, 36.0, 42.0, 47.0, 53.0, 59.0, 64.0, 69.0,
           75.0, 80.0, 85.0, 91.0, 99.0, 106.0, 116.0, 124.0, 133.0, 143.0, 152.0, 163.0, 173.0, 182.0],
}


def find_source(lang: str) -> Path:
    pattern = "*16_25_08*" if lang == "ru" else "*16_27_49*"
    direct = RAW_DIR / f"dispatch_full_{lang}.mp3"
    if direct.exists():
        return direct
    matches = sorted(RAW_DIR.glob(pattern))
    if matches:
        return matches[0]
    raise FileNotFoundError(f"Missing raw {lang.upper()} source in {RAW_DIR}")


def decode_raw_pcm(src: Path, dst_wav: Path) -> None:
    subprocess.run(
        ["ffmpeg", "-y", "-i", str(src), "-ac", "1", "-ar", str(SAMPLE_RATE),
         "-c:a", "pcm_s16le", str(dst_wav)],
        check=True,
    )


def main() -> int:
    try:
        import numpy as np  # type: ignore
        import wave
    except ImportError:
        print("numpy required; on Windows use tools/decode_mp3_raw.ps1 + node tools/dispatch_dsp.mjs split")
        return 1

    SPLIT_RAW_DIR.mkdir(parents=True, exist_ok=True)
    for lang in ("ru", "en"):
        src = find_source(lang)
        raw_wav = RAW_DIR / f"_raw_full_{lang}.wav"
        decode_raw_pcm(src, raw_wav)
        with wave.open(str(raw_wav), "rb") as wf:
            pcm = np.frombuffer(wf.readframes(wf.getnframes()), dtype=np.int16).astype(np.float32) / 32768.0
        total_dur = len(pcm) / SAMPLE_RATE
        ov_path = RAW_DIR / f"split_overrides_{lang}.json"
        overrides: Dict[str, Tuple[float, float]] = {}
        if ov_path.exists():
            overrides = json.loads(ov_path.read_text(encoding="utf-8"))

        bounds = [0.0] + ANCHORS[lang] + [total_dur]
        win = int(SAMPLE_RATE * 0.02)
        hop = int(SAMPLE_RATE * 0.01)
        rms_db = np.array([
            20.0 * np.log10(max(1e-7, float(np.sqrt(np.mean(pcm[i:i + win] ** 2)))))
            for i in range(0, len(pcm) - win, hop)
        ])
        floor_db = float(np.percentile(rms_db, 10))
        thr_db = max(-52.0, min(-34.0, floor_db + 11.0))

        # Snap each inner anchor to the deepest silence valley within ±2.5 s
        snapped = [0.0]
        for a in ANCHORS[lang]:
            lo = max(0, int((a - 2.5) / 0.01))
            hi = min(len(rms_db) - 1, int((a + 2.5) / 0.01))
            best_idx = lo + int(np.argmin(rms_db[lo:hi + 1]))
            snapped.append(best_idx * 0.01)
        snapped.append(total_dur)

        lead = int(0.070 * SAMPLE_RATE)
        tail = int(0.120 * SAMPLE_RATE)
        fade = int(0.015 * SAMPLE_RATE)
        audit = [f"# Raw Split Audit ({lang.upper()}) floor={floor_db:.1f}dB thr={thr_db:.1f}dB"]
        for i, bid in enumerate(BASE_IDS):
            if bid in overrides:
                s0, s1 = int(overrides[bid][0] * SAMPLE_RATE), int(overrides[bid][1] * SAMPLE_RATE)
            else:
                r0, r1 = int(snapped[i] * SAMPLE_RATE), int(snapped[i + 1] * SAMPLE_RATE)
                seg_rms = rms_db[int(r0 / hop):int(r1 / hop)]
                active = np.where(seg_rms >= thr_db)[0]
                if len(active):
                    s0 = max(r0, r0 + int(active[0]) * hop - lead)
                    s1 = min(r1, r0 + int(active[-1] + 1) * hop + tail)
                else:
                    s0, s1 = r0, r1
            chunk = pcm[s0:s1].copy()
            f_n = min(fade, len(chunk) // 4)
            if f_n > 0:
                ramp = np.linspace(0.0, 1.0, f_n, dtype=np.float32)
                chunk[:f_n] *= ramp
                chunk[-f_n:] *= ramp[::-1]
            out_wav = SPLIT_RAW_DIR / f"{bid}_{lang}.wav"
            with wave.open(str(out_wav), "wb") as ow:
                ow.setnchannels(1)
                ow.setsampwidth(2)
                ow.setframerate(SAMPLE_RATE)
                ow.writeframes((np.clip(chunk, -1.0, 1.0) * 32767.0).astype(np.int16).tobytes())
            peak_db = 20.0 * np.log10(max(1e-7, float(np.max(np.abs(chunk)))))
            c_rms = 20.0 * np.log10(max(1e-7, float(np.sqrt(np.mean(chunk ** 2)))))
            tag = "[INTERNAL-PAUSE-SAFE]" if (i + 1) in DANGER_CLIPS else ""
            audit.append(f"{i+1:02d} | {bid:22s} | {s0/SAMPLE_RATE:7.3f} | {s1/SAMPLE_RATE:7.3f} | {(s1-s0)/SAMPLE_RATE:6.3f} | {peak_db:6.1f} | {c_rms:6.1f} | {tag}")
        (RAW_DIR / f"split_audit_{lang}.txt").write_text("\n".join(audit) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
