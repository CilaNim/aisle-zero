#!/usr/bin/env python3
"""Generate dark emergency-intercom intro voiceover WAVs for AISLE ZERO (RU & EN).

Supports edge-tts (ru-RU-DmitryNeural / en-US-ChristopherNeural) with Windows SAPI fallback.
Outputs 22050 Hz, mono, 16-bit PCM WAV normalized to -1.5 dB peak.
"""
from __future__ import annotations

import asyncio
import math
import os
import random
import struct
import subprocess
import tempfile
import wave

OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "audio")
TARGET_SR = 22050

LINES = {
    "vo_intro_01_ru": ("ru-RU-DmitryNeural", "Внимание, девятый. Если лифт уже тронулся — назад дороги нет. На этом этаже люди не доживают до утра."),
    "vo_intro_02_ru": ("ru-RU-DmitryNeural", "Корпорация солгала тебе про обычную смену. За этим стеклом ходит Юнит-Ноль. Любой лишний шаг, шум или свет фонаря — и оно разорвёт тебя раньше, чем откроется шлюз."),
    "vo_intro_03_ru": ("ru-RU-DmitryNeural", "Тихо... Оно прямо перед тобой. Не дыши. Не смотри ему в лицо. Выживи... если сможешь."),
    "vo_intro_01_en": ("en-US-ChristopherNeural", "Listen closely, number nine. If that lift is already moving, there is no way back. Nobody on this floor survives until morning."),
    "vo_intro_02_en": ("en-US-ChristopherNeural", "Vectra lied about a routine shift. Unit-Zero is prowling right beyond that glass. One careless step, one sound, or a beam of light — and it will tear you apart before the airlock ever opens."),
    "vo_intro_03_en": ("en-US-ChristopherNeural", "Quiet... It is right in front of you. Hold your breath. Do not look at its face. Survive... if you can."),
}


def biquad_bandpass(samples: list[float], sr: int, low_hz: float = 260.0, high_hz: float = 2700.0) -> list[float]:
    a_hp = math.exp(-2.0 * math.pi * low_hz / sr)
    a_lp = 1.0 - math.exp(-2.0 * math.pi * high_hz / sr)
    out = [0.0] * len(samples)
    prev_x = 0.0
    prev_hp = 0.0
    prev_lp = 0.0
    for i, x in enumerate(samples):
        hp = a_hp * (prev_hp + x - prev_x)
        prev_x = x
        prev_hp = hp
        prev_lp += a_lp * (hp - prev_lp)
        out[i] = prev_lp
    return out


def resample_linear(samples: list[float], ratio: float) -> list[float]:
    n = max(1, int(len(samples) / ratio))
    out = [0.0] * n
    last = len(samples) - 1
    for i in range(n):
        pos = i * ratio
        idx = int(pos)
        frac = pos - idx
        if idx >= last:
            out[i] = samples[last]
        else:
            out[i] = samples[idx] * (1.0 - frac) + samples[idx + 1] * frac
    return out


def apply_horror_dsp(samples: list[float], sr: int, seed: int) -> list[float]:
    rng = random.Random(seed)
    # 0.94x speed/pitch drop for heavy, ominous chest tone
    x = resample_linear(samples, 0.94)
    # Emergency intercom bandpass 260..2700 Hz + mild speaker overdrive
    x = biquad_bandpass(x, sr, 260.0, 2700.0)
    pad_head = int(sr * 0.08)
    pad_tail = int(sr * 0.28)
    n = pad_head + len(x) + pad_tail
    buf = [0.0] * n
    for i, s in enumerate(x):
        buf[pad_head + i] = math.tanh(s * 1.95) * 0.92
    # Subtle radio static bed + start/end metallic squelch clicks
    for i in range(n):
        t = i / sr
        static = (rng.uniform(-1.0, 1.0) * 0.024)
        buf[i] += static
        if i < int(sr * 0.055):
            buf[i] += math.exp(-t * 65.0) * (rng.uniform(-1.0, 1.0) * 0.45 + math.sin(2.0 * math.pi * 1650.0 * t) * 0.25)
        elif i > n - int(sr * 0.07):
            dt = (i - (n - int(sr * 0.07))) / sr
            buf[i] += math.exp(-dt * 55.0) * (rng.uniform(-1.0, 1.0) * 0.38 + math.sin(2.0 * math.pi * 1120.0 * dt) * 0.20)
    # Dark metallic elevator cab reverb (multi-tap feedback)
    taps = [(int(sr * 0.047), 0.28), (int(sr * 0.093), 0.22), (int(sr * 0.168), 0.15)]
    wet = buf[:]
    for d, g in taps:
        for i in range(d, n):
            wet[i] += buf[i - d] * g
    # Normalize to -1.5 dB peak
    peak = max(0.001, max(abs(v) for v in wet))
    target = 10.0 ** (-1.5 / 20.0)
    scale = target / peak
    return [max(-1.0, min(1.0, v * scale)) for v in wet]


async def synth_edge_tts(text: str, voice: str, mp3_path: str) -> bool:
    try:
        import edge_tts  # type: ignore
        comm = edge_tts.Communicate(text, voice=voice, rate="-12%", pitch="-8Hz")
        await comm.save(mp3_path)
        return os.path.exists(mp3_path) and os.path.getsize(mp3_path) > 512
    except Exception:
        return False


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    for idx, (key, (voice, text)) in enumerate(LINES.items()):
        out_wav = os.path.join(OUT_DIR, f"{key}.wav")
        with tempfile.TemporaryDirectory() as td:
            mp3_p = os.path.join(td, "raw.mp3")
            wav_p = os.path.join(td, "raw.wav")
            ok = asyncio.run(synth_edge_tts(text, voice, mp3_p))
            if ok:
                subprocess.run(["ffmpeg", "-y", "-i", mp3_p, "-ar", str(TARGET_SR), "-ac", "1", wav_p], check=True)
            else:
                ps = f'Add-Type -AssemblyName System.Speech; $s = New-Object System.Speech.Synthesis.SpeechSynthesizer; $s.Rate = -2; $s.SetOutputToWaveFile("{wav_p}"); $s.Speak("{text}"); $s.Dispose()'
                subprocess.run(["powershell", "-NoProfile", "-Command", ps], check=True)
            with wave.open(wav_p, "rb") as wf:
                sr = wf.getframerate()
                raw = wf.readframes(wf.getnframes())
                pcm = struct.unpack(f"<{len(raw) // 2}h", raw)
                samples = [p / 32768.0 for p in pcm]
            if sr != TARGET_SR:
                samples = resample_linear(samples, sr / TARGET_SR)
            processed = apply_horror_dsp(samples, TARGET_SR, 490100 + idx)
            with wave.open(out_wav, "wb") as out_f:
                out_f.setnchannels(1)
                out_f.setsampwidth(2)
                out_f.setframerate(TARGET_SR)
                out_f.writeframes(struct.pack(f"<{len(processed)}h", *[int(round(v * 32767.0)) for v in processed]))
            print(f"Wrote {out_wav} ({os.path.getsize(out_wav)} bytes)")


if __name__ == "__main__":
    main()
