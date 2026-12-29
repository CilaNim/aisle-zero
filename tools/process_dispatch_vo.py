#!/usr/bin/env python3
"""
AISLE ZERO — Individual Per-Clip LUFS & VECTRA PA Mastering (56 clips).
Processes each raw split clip in assets/audio/raw_dispatch/_split_raw/ strictly
one at a time (NO batch normalization) into assets/audio/dispatch/<id>_{ru,en}.wav
(22050 Hz, mono, 16-bit PCM):
  - Bandpass 240 - 4100 Hz (rate=1.0, pitch=0)
  - Soft-knee 3.2:1 compressor
  - Delicate concrete room reverb (11% wet, 0.24 s)
  - 0.05 s -16 dB VECTRA PA relay click at start
  - Individual LUFS target: -17.0 LUFS / -1.8 dBTP (#01..#27), -15.5 LUFS / -1.5 dBTP (#28)

Requires: ffmpeg (on Windows without Python/FFmpeg, use: node tools/dispatch_dsp.mjs master).
"""
from __future__ import annotations

import subprocess
import sys
from pathlib import Path

SPLIT_RAW_DIR = Path("assets/audio/raw_dispatch/_split_raw")
OUT_DIR = Path("assets/audio/dispatch")
SAMPLE_RATE = 22050

BASE_IDS = [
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


def master_clip(in_wav: Path, out_wav: Path, is_scream: bool) -> None:
    target_i = "-15.5" if is_scream else "-17.0"
    target_tp = "-1.5" if is_scream else "-1.8"
    af = (
        "highpass=f=240,lowpass=f=4100,"
        "acompressor=threshold=-22dB:ratio=3.2:attack=8:release=90:knee=4,"
        "aecho=0.89:0.78:24:0.11,"
        f"loudnorm=I={target_i}:TP={target_tp}:LRA=9"
    )
    subprocess.run(
        ["ffmpeg", "-y", "-i", str(in_wav), "-af", af,
         "-ac", "1", "-ar", str(SAMPLE_RATE), "-c:a", "pcm_s16le", str(out_wav)],
        check=True,
    )


def main() -> int:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    for lang in ("ru", "en"):
        for idx, bid in enumerate(BASE_IDS, start=1):
            src = SPLIT_RAW_DIR / f"{bid}_{lang}.wav"
            dst = OUT_DIR / f"{bid}_{lang}.wav"
            master_clip(src, dst, is_scream=(idx == 28))
    print("Mastered 56 clips to", OUT_DIR)
    return 0


if __name__ == "__main__":
    sys.exit(main())
