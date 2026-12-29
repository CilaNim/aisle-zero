import math
import os
import random
import struct
import wave

SAMPLE_RATE = 22050
TARGET_PEAK = 10.0 ** (-2.0 / 20.0)
OUTPUT_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "audio")


def normalize_samples(samples: list[float], peak: float = TARGET_PEAK) -> list[float]:
    max_abs = 0.0
    for s in samples:
        a = abs(s)
        if a > max_abs:
            max_abs = a
    if max_abs < 1e-9:
        return samples
    scale = peak / max_abs
    return [max(-1.0, min(1.0, s * scale)) for s in samples]


def write_wav(filename: str, samples: list[float]) -> None:
    os.makedirs(OUTPUT_DIR, exist_ok=True)
    norm = normalize_samples(samples)
    path = os.path.join(OUTPUT_DIR, filename)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        frames = bytearray()
        for s in norm:
            pcm = int(round(max(-1.0, min(1.0, s)) * 32767.0))
            frames.extend(struct.pack("<h", pcm))
        wf.writeframes(bytes(frames))


def pink_noise_buffer(n: int, rng: random.Random) -> list[float]:
    b0 = b1 = b2 = b3 = b4 = b5 = b6 = 0.0
    out: list[float] = []
    for _ in range(n):
        w = rng.uniform(-1.0, 1.0)
        b0 = 0.99886 * b0 + w * 0.0555179
        b1 = 0.99332 * b1 + w * 0.0750759
        b2 = 0.96900 * b2 + w * 0.1538520
        b3 = 0.86650 * b3 + w * 0.3104856
        b4 = 0.55000 * b4 + w * 0.5329522
        b5 = -0.7616 * b5 - w * 0.0168980
        val = b0 + b1 + b2 + b3 + b4 + b5 + b6 + w * 0.5362
        b6 = w * 0.115926
        out.append(val * 0.11)
    return out


def gen_ambient_hum() -> list[float]:
    dur = 6.0
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(1001)
    noise = pink_noise_buffer(n, rng)
    # Crossfade noise tail to head for seamless loop
    xf = int(SAMPLE_RATE * 0.5)
    for i in range(xf):
        t = i / xf
        noise[i] = noise[i] * t + noise[n - xf + i] * (1.0 - t)
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        # 55 Hz * 6s = 330 cycles (exact integer), 110 Hz * 6s = 660 cycles
        lfo = 0.88 + 0.12 * math.sin(2.0 * math.pi * (1.0 / 3.0) * t)
        hum = 0.42 * math.sin(2.0 * math.pi * 55.0 * t) + 0.24 * math.sin(2.0 * math.pi * 110.0 * t)
        sub = 0.08 * math.sin(2.0 * math.pi * 165.0 * t)
        out.append((hum + sub) * lfo + noise[i] * 0.45)
    return out


def gen_footstep(seed: int, base_freq: float) -> list[float]:
    dur = 0.18
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(seed)
    lp = 0.0
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 28.0) * min(1.0, t / 0.004)
        freq = base_freq * math.exp(-t * 9.0) + 42.0
        thud = math.sin(2.0 * math.pi * freq * t) * 0.85
        grit = rng.uniform(-1.0, 1.0)
        lp = lp * 0.72 + grit * 0.28
        click = lp * math.exp(-t * 55.0) * 0.65
        out.append((thud + click) * env)
    return out


def gen_flashlight_click() -> list[float]:
    dur = 0.06
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(2002)
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        c1 = math.exp(-t * 260.0) * (0.7 * rng.uniform(-1.0, 1.0) + 0.6 * math.sin(2.0 * math.pi * 1950.0 * t))
        c2 = 0.0
        if t > 0.024:
            dt = t - 0.024
            c2 = math.exp(-dt * 280.0) * (0.5 * rng.uniform(-1.0, 1.0) + 0.8 * math.sin(2.0 * math.pi * 2400.0 * t))
        out.append(c1 + c2 * 0.7)
    return out


def gen_crank_charge() -> list[float]:
    dur = 0.35
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(3003)
    out: list[float] = []
    click_times = [0.02, 0.10, 0.18, 0.26]
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        whir_env = math.sin(math.pi * t / dur)
        whir_freq = 280.0 + 360.0 * (t / dur)
        phase += 2.0 * math.pi * whir_freq / SAMPLE_RATE
        whir = (math.sin(phase) * 0.35 + math.sin(phase * 2.0) * 0.15) * whir_env
        clicks = 0.0
        for ct in click_times:
            if t >= ct:
                dt = t - ct
                clicks += math.exp(-dt * 180.0) * (0.7 * rng.uniform(-1.0, 1.0) + 0.5 * math.sin(2.0 * math.pi * 1600.0 * dt))
        out.append(whir + clicks * 0.85)
    return out


def gen_scanner_beep() -> list[float]:
    dur = 0.28
    n = int(SAMPLE_RATE * dur)
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = 0.0
        if 0.0 <= t < 0.095:
            env = min(1.0, t / 0.005) * min(1.0, (0.095 - t) / 0.008)
        elif 0.145 <= t < 0.245:
            env = min(1.0, (t - 0.145) / 0.005) * min(1.0, (0.245 - t) / 0.01)
        tone = math.sin(2.0 * math.pi * 2400.0 * t) + 0.12 * math.sin(2.0 * math.pi * 4800.0 * t)
        out.append(tone * env)
    return out


def gen_fuse_spark() -> list[float]:
    dur = 0.45
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(4004)
    out: list[float] = []
    prev = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 4.2)
        burst = 1.0 if (math.sin(2.0 * math.pi * 31.0 * t) > 0.15 or rng.random() > 0.68) else 0.15
        w = rng.uniform(-1.0, 1.0)
        hp = w - prev * 0.82
        prev = w
        buzz = math.sin(2.0 * math.pi * 120.0 * t + 1.8 * math.sin(2.0 * math.pi * 47.0 * t)) * 0.45
        out.append((hp * 1.15 + buzz) * burst * env)
    return out


def gen_breaker_switch() -> list[float]:
    dur = 0.09
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(5005)
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 65.0)
        clunk = math.sin(2.0 * math.pi * 180.0 * math.exp(-t * 20.0) * t) * 0.75
        snap = math.exp(-t * 220.0) * (rng.uniform(-1.0, 1.0) * 0.8 + math.sin(2.0 * math.pi * 1400.0 * t) * 0.5)
        out.append(clunk * env + snap * 0.9)
    return out


def gen_vent_hiss() -> list[float]:
    dur = 1.20
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(6006)
    noise = pink_noise_buffer(n, rng)
    prev = 0.0
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        attack = min(1.0, t / 0.04)
        decay = math.exp(-max(0.0, t - 0.15) * 2.1)
        env = attack * decay
        w = rng.uniform(-1.0, 1.0)
        hp = w - prev * 0.65
        prev = w
        chuff = 0.75 + 0.25 * math.sin(2.0 * math.pi * 11.0 * t)
        out.append((hp * 0.6 + noise[i] * 0.7) * env * chuff)
    return out


def gen_crate_drop() -> list[float]:
    dur = 0.25
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(7007)
    lp = 0.0
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 18.0) * min(1.0, t / 0.004)
        body = math.sin(2.0 * math.pi * 92.0 * t) * 0.75 + math.sin(2.0 * math.pi * 148.0 * t) * 0.35
        w = rng.uniform(-1.0, 1.0)
        lp = lp * 0.8 + w * 0.2
        bounce = 0.0
        if t > 0.09:
            dt = t - 0.09
            bounce = math.exp(-dt * 28.0) * math.sin(2.0 * math.pi * 105.0 * dt) * 0.4
        out.append((body + lp * 0.65) * env + bounce)
    return out


def gen_locker_door() -> list[float]:
    dur = 0.30
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(8008)
    phase = 0.0
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        # Metallic creak followed by latched thud
        creak_env = math.sin(math.pi * min(1.0, t / 0.19)) if t < 0.19 else 0.0
        cf = 640.0 + 220.0 * math.sin(2.0 * math.pi * 9.0 * t) + 120.0 * t
        phase += 2.0 * math.pi * cf / SAMPLE_RATE
        creak = (math.sin(phase) * 0.45 + math.sin(phase * 2.41) * 0.22) * creak_env
        thud = 0.0
        if t >= 0.17:
            dt = t - 0.17
            thud = math.exp(-dt * 32.0) * (
                math.sin(2.0 * math.pi * 115.0 * dt) * 0.9
                + math.sin(2.0 * math.pi * 380.0 * dt) * 0.25
                + rng.uniform(-1.0, 1.0) * math.exp(-dt * 85.0) * 0.5
            )
        out.append(creak * 0.7 + thud)
    return out


def gen_entity_step() -> list[float]:
    dur = 0.35
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(9009)
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 12.0) * min(1.0, t / 0.005)
        sub = math.sin(2.0 * math.pi * 52.0 * t) * 0.95
        clang = (
            math.sin(2.0 * math.pi * 430.0 * t) * 0.32
            + math.sin(2.0 * math.pi * 782.0 * t) * 0.20
            + rng.uniform(-1.0, 1.0) * math.exp(-t * 40.0) * 0.45
        ) * math.exp(-t * 16.0)
        out.append(sub * env + clang)
    return out


def gen_entity_sonar() -> list[float]:
    dur = 0.60
    n = int(SAMPLE_RATE * dur)
    out: list[float] = []
    phase = 0.0
    echo_delay = int(0.18 * SAMPLE_RATE)
    dry = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        if t < 0.36:
            p = t / 0.36
            freq = 920.0 * ((300.0 / 920.0) ** p)
            phase += 2.0 * math.pi * freq / SAMPLE_RATE
            env = min(1.0, t / 0.015) * math.exp(-t * 5.2)
            dry[i] = (math.sin(phase) + 0.2 * math.sin(phase * 2.0)) * env
    for i in range(n):
        echo = dry[i - echo_delay] * 0.42 if i >= echo_delay else 0.0
        echo2 = dry[i - echo_delay * 2] * 0.18 if i >= echo_delay * 2 else 0.0
        out.append(dry[i] + echo + echo2)
    return out


def gen_entity_alert() -> list[float]:
    dur = 0.90
    n = int(SAMPLE_RATE * dur)
    out: list[float] = []
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        env = min(1.0, t / 0.025) * math.exp(-max(0.0, t - 0.15) * 1.9)
        carrier = 460.0 + 380.0 * math.exp(-t * 3.0)
        mod = math.sin(2.0 * math.pi * 24.0 * t) * 190.0
        phase += 2.0 * math.pi * (carrier + mod) / SAMPLE_RATE
        s = math.sin(phase) * 0.7 + math.sin(phase * 1.498) * 0.3
        out.append(s * env)
    return out


def gen_jumpscare() -> list[float]:
    dur = 1.10
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(11011)
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = min(1.0, t / 0.008) * math.exp(-t * 1.85)
        boom = math.sin(2.0 * math.pi * (88.0 * math.exp(-t * 2.5) + 34.0) * t) * 0.9
        # Dissonant screech cluster
        screech = (
            math.sin(2.0 * math.pi * 622.0 * t)
            + math.sin(2.0 * math.pi * 659.0 * t)
            + math.sin(2.0 * math.pi * 1140.0 * t + 1.5 * math.sin(2.0 * math.pi * 43.0 * t))
            + math.sin(2.0 * math.pi * 1877.0 * t)
        ) * 0.28
        noise = rng.uniform(-1.0, 1.0) * 0.52 * math.exp(-t * 2.4)
        raw = (boom + screech + noise) * env
        # Soft clip for harsh industrial distortion
        out.append(math.tanh(raw * 2.1))
    return out


def gen_heartbeat() -> list[float]:
    dur = 0.65
    n = int(SAMPLE_RATE * dur)
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        lub = math.exp(-((t - 0.09) / 0.045) ** 2) * math.sin(2.0 * math.pi * 52.0 * t)
        dub = 0.72 * math.exp(-((t - 0.27) / 0.038) ** 2) * math.sin(2.0 * math.pi * 62.0 * t)
        sub = 0.35 * math.exp(-((t - 0.09) / 0.06) ** 2) * math.sin(2.0 * math.pi * 48.0 * t)
        out.append(lub + dub + sub)
    return out


def gen_airlock_unlock() -> list[float]:
    dur = 1.00
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(12012)
    noise = pink_noise_buffer(n, rng)
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        hiss_env = math.sin(math.pi * min(1.0, t / 0.45)) if t < 0.45 else 0.0
        hiss = noise[i] * 0.9 * hiss_env
        clunk = 0.0
        if 0.05 <= t < 0.25:
            dt = t - 0.05
            clunk = math.exp(-dt * 26.0) * math.sin(2.0 * math.pi * 110.0 * dt) * 0.65
        chime = 0.0
        if 0.48 <= t < 0.68:
            dt = t - 0.48
            chime = math.sin(2.0 * math.pi * 880.0 * t) * min(1.0, dt / 0.01) * math.exp(-dt * 6.0) * 0.6
        elif 0.70 <= t < 0.96:
            dt = t - 0.70
            chime = math.sin(2.0 * math.pi * 1320.0 * t) * min(1.0, dt / 0.01) * math.exp(-dt * 5.0) * 0.65
        out.append(hiss + clunk + chime)
    return out


def gen_glass_slam() -> list[float]:
    dur = 0.55
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(13013)
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        thud_env = math.exp(-t * 14.0) * min(1.0, t / 0.004)
        thud = math.sin(2.0 * math.pi * (70.0 * math.exp(-t * 5.0) + 32.0) * t) * 0.95 * thud_env
        ring_env = math.exp(-t * 6.5) * min(1.0, t / 0.006)
        glass = (
            math.sin(2.0 * math.pi * 1420.0 * t) * 0.32
            + math.sin(2.0 * math.pi * 1980.0 * t) * 0.24
            + math.sin(2.0 * math.pi * 2760.0 * t) * 0.18
        ) * ring_env
        burst = rng.uniform(-1.0, 1.0) * math.exp(-t * 36.0) * 0.65
        out.append(math.tanh((thud + glass + burst) * 1.45))
    return out


def gen_shutter_open() -> list[float]:
    dur = 0.85
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(14014)
    noise = pink_noise_buffer(n, rng)
    phase = 0.0
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.sin(math.pi * min(1.0, t / dur))
        freq = 160.0 + 95.0 * (t / dur) + 28.0 * math.sin(2.0 * math.pi * 18.0 * t)
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        scrape = (math.sin(phase) * 0.35 + math.sin(phase * 2.13) * 0.22) * env
        rattle = (0.7 + 0.3 * math.sin(2.0 * math.pi * 24.0 * t)) * noise[i] * 0.95 * env
        clunk = 0.0
        if t >= 0.72:
            dt = t - 0.72
            clunk = math.exp(-dt * 28.0) * math.sin(2.0 * math.pi * 92.0 * dt) * 0.85
        out.append(scrape + rattle + clunk)
    return out


def gen_ui_hover() -> list[float]:
    dur = 0.04
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(15015)
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 190.0)
        out.append((math.sin(2.0 * math.pi * 2150.0 * t) * 0.5 + rng.uniform(-1.0, 1.0) * 0.35) * env)
    return out


def gen_ui_click() -> list[float]:
    dur = 0.09
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(16016)
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        c1 = math.exp(-t * 160.0) * (math.sin(2.0 * math.pi * 520.0 * t) * 0.75 + rng.uniform(-1.0, 1.0) * 0.65)
        c2 = math.exp(-max(0.0, t - 0.025) * 190.0) * math.sin(2.0 * math.pi * 1120.0 * t) * 0.35 if t > 0.025 else 0.0
        out.append(c1 + c2)
    return out


def gen_eye_contact_sting() -> list[float]:
    dur = 0.85
    n = int(SAMPLE_RATE * dur)
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = min(1.0, t / 0.015) * math.exp(-t * 2.4)
        sub = math.sin(2.0 * math.pi * 42.0 * t) * 0.85 * math.exp(-t * 2.0)
        bow = (
            math.sin(2.0 * math.pi * 740.0 * t + 1.4 * math.sin(2.0 * math.pi * 31.0 * t)) * 0.38
            + math.sin(2.0 * math.pi * 784.0 * t) * 0.34
            + math.sin(2.0 * math.pi * 1480.0 * t) * 0.18
        ) * env
        out.append(math.tanh((sub + bow) * 1.5))
    return out


def gen_capture_crunch() -> list[float]:
    dur = 0.75
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(17017)
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = min(1.0, t / 0.008) * math.exp(-t * 2.8)
        clang = (
            math.sin(2.0 * math.pi * 130.0 * math.exp(-t * 4.0) * t) * 0.8
            + math.sin(2.0 * math.pi * 612.0 * t) * 0.36
            + math.sin(2.0 * math.pi * 925.0 * t) * 0.28
        ) * env
        rip = rng.uniform(-1.0, 1.0) * (0.65 + 0.35 * math.sin(2.0 * math.pi * 58.0 * t)) * env * 0.8
        out.append(math.tanh((clang + rip) * 2.0))
    return out


def gen_brownout_powerdown() -> list[float]:
    dur = 0.95
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(220401)
    phase = 0.0
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        freq = 180.0 * ((45.0 / 180.0) ** (t / dur))
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        env = min(1.0, t / 0.015) * math.exp(-t * 2.15)
        hum = (math.sin(phase) * 0.65 + math.sin(phase * 2.0) * 0.25 + math.sin(phase * 3.0) * 0.12) * env
        relay = 0.0
        if 0.08 <= t < 0.14:
            dt = t - 0.08
            relay += math.exp(-dt * 95.0) * (rng.uniform(-1.0, 1.0) * 0.6 + math.sin(2.0 * math.pi * 320.0 * dt) * 0.5)
        if 0.22 <= t < 0.28:
            dt = t - 0.22
            relay += math.exp(-dt * 110.0) * (rng.uniform(-1.0, 1.0) * 0.5 + math.sin(2.0 * math.pi * 240.0 * dt) * 0.45)
        out.append(math.tanh((hum + relay * 0.8) * 1.3))
    return out


def gen_override_siren() -> list[float]:
    dur = 1.20
    n = int(SAMPLE_RATE * dur)
    dry = [0.0] * n
    out: list[float] = []
    phase = 0.0
    half = dur * 0.5
    for i in range(n):
        t = i / SAMPLE_RATE
        freq = 480.0 + (760.0 - 480.0) * (t / half) if t < half else 760.0 - (760.0 - 480.0) * ((t - half) / half)
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        env = min(1.0, t / 0.04) * min(1.0, (dur - t) / 0.08)
        dry[i] = math.tanh((math.sin(phase) * 0.72 + math.sin(phase * 2.0) * 0.28 + math.sin(phase * 1.5) * 0.14) * 1.25) * env
    d1 = int(0.16 * SAMPLE_RATE)
    d2 = int(0.32 * SAMPLE_RATE)
    for i in range(n):
        e1 = dry[i - d1] * 0.34 if i >= d1 else 0.0
        e2 = dry[i - d2] * 0.16 if i >= d2 else 0.0
        out.append(dry[i] + e1 + e2)
    return out


def gen_upload_ping() -> list[float]:
    dur = 0.32
    n = int(SAMPLE_RATE * dur)
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        b1 = math.sin(2.0 * math.pi * 1320.0 * t) * math.exp(-t * 18.0) * 0.72
        b2 = math.sin(2.0 * math.pi * 1760.0 * t) * math.exp(-max(0.0, t - 0.08) * 16.0) * 0.62 if t > 0.08 else 0.0
        out.append(math.tanh((b1 + b2) * 1.2))
    return out


def gen_generator_crank() -> list[float]:
    dur = 0.90
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(230201)
    phase = 0.0
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        rpm_freq = 36.0 + 48.0 * (1.0 - math.exp(-t * 2.8))
        chug = 0.55 + 0.45 * max(0.0, math.sin(2.0 * math.pi * (4.2 + t * 5.0) * t))
        phase += 2.0 * math.pi * rpm_freq / SAMPLE_RATE
        env = min(1.0, t / 0.03) * min(1.0, (dur - t) / 0.14)
        engine = (math.sin(phase) * 0.65 + math.sin(phase * 2.0) * 0.35 + math.sin(phase * 3.0) * 0.18) * chug
        clatter = rng.uniform(-1.0, 1.0) * 0.24 * chug
        out.append(math.tanh((engine + clatter) * env * 1.45))
    return out


def gen_beacon_lock() -> list[float]:
    dur = 0.55
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(230301)
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        latch = math.exp(-t * 55.0) * (rng.uniform(-1.0, 1.0) * 0.45 + math.sin(2.0 * math.pi * 210.0 * t) * 0.85)
        chime1 = math.sin(2.0 * math.pi * 587.33 * t) * math.exp(-max(0.0, t - 0.07) * 9.0) * 0.55 if t > 0.07 else 0.0
        chime2 = math.sin(2.0 * math.pi * 880.0 * t) * math.exp(-max(0.0, t - 0.18) * 7.5) * 0.58 if t > 0.18 else 0.0
        out.append(math.tanh((latch + chime1 + chime2) * 1.25))
    return out


def gen_pipe_rattle() -> list[float]:
    dur = 0.65
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(230401)
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        pulse = 0.0
        for p_t in (0.02, 0.14, 0.25, 0.37, 0.48):
            if t >= p_t:
                dt = t - p_t
                pulse += math.exp(-dt * 42.0) * (
                    math.sin(2.0 * math.pi * (420.0 + p_t * 260.0) * dt) * 0.6
                    + math.sin(2.0 * math.pi * 1190.0 * dt) * 0.32
                    + rng.uniform(-1.0, 1.0) * 0.42
                )
        hiss = rng.uniform(-1.0, 1.0) * 0.22 * (t / dur)
        out.append(math.tanh((pulse + hiss) * 1.35))
    return out


def gen_breath_hold_in() -> list[float]:
    dur = 0.35
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(250101)
    lp = 0.0
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.sin(math.pi * (t / dur)) * math.exp(-t * 1.4)
        lp = lp * 0.82 + rng.uniform(-1.0, 1.0) * 0.18
        out.append(math.tanh((lp * 2.2 + math.sin(2.0 * math.pi * (340.0 + t * 280.0) * t) * 0.08) * env))
    return out


def gen_breath_gasp() -> list[float]:
    dur = 0.60
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(250201)
    lp = 0.0
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = min(1.0, t / 0.03) * math.exp(-t * 3.1)
        rasp = 0.55 + 0.45 * math.sin(2.0 * math.pi * 56.0 * t)
        lp = lp * 0.68 + rng.uniform(-1.0, 1.0) * 0.32
        out.append(math.tanh((lp * 2.1 * rasp + math.sin(2.0 * math.pi * (420.0 - t * 220.0) * t) * 0.25) * env * 1.5))
    return out


def gen_flash_overload() -> list[float]:
    dur = 0.50
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(250301)
    phase = 0.0
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        if t < 0.14:
            f = 900.0 + (4800.0 - 900.0) * (t / 0.14)
            phase += 2.0 * math.pi * f / SAMPLE_RATE
            out.append(math.sin(phase) * (t / 0.14) * 0.55)
        else:
            dt = t - 0.14
            pop = math.exp(-dt * 28.0) * (rng.uniform(-1.0, 1.0) * 0.9 + math.sin(2.0 * math.pi * 180.0 * dt) * 0.7)
            ring = math.exp(-dt * 6.5) * math.sin(2.0 * math.pi * 2600.0 * dt) * 0.32
            out.append(math.tanh((pop + ring) * 1.8))
    return out


def gen_entity_stun() -> list[float]:
    dur = 0.85
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(250401)
    phase = 0.0
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        f = 1480.0 * (0.28 ** (t / dur)) + 120.0 * math.sin(2.0 * math.pi * 34.0 * t)
        phase += 2.0 * math.pi * max(80.0, f) / SAMPLE_RATE
        env = min(1.0, t / 0.015) * math.exp(-t * 2.2)
        screech = math.sin(phase) * 0.68 + math.sin(phase * 1.49) * 0.44 + rng.uniform(-1.0, 1.0) * 0.35
        out.append(math.tanh(screech * env * 1.6))
    return out


def gen_glass_crunch() -> list[float]:
    dur = 0.35
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(250501)
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        s = 0.0
        for h in (0.0, 0.04, 0.09, 0.15, 0.22):
            if t >= h:
                dt = t - h
                s += math.exp(-dt * 65.0) * (rng.uniform(-1.0, 1.0) * 0.8 + math.sin(2.0 * math.pi * (2400.0 + h * 4200.0) * dt) * 0.45)
        out.append(math.tanh(s * 1.4))
    return out


def gen_intercom_horn() -> list[float]:
    dur = 1.30
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(250601)
    dry = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        if t < 0.10:
            dry[i] = math.exp(-t * 32.0) * rng.uniform(-1.0, 1.0) * 0.65
        elif t < 1.15:
            dt = t - 0.10
            tone = math.sin(2.0 * math.pi * 520.0 * dt) * 0.55 + math.sin(2.0 * math.pi * 780.0 * dt) * 0.38
            gate = 1.0 if (dt < 0.48 or dt > 0.56) else 0.15
            dry[i] = math.tanh((tone + rng.uniform(-1.0, 1.0) * 0.08) * gate * 1.3)
        else:
            dry[i] = math.exp(-(t - 1.15) * 28.0) * rng.uniform(-1.0, 1.0) * 0.45
    d1 = int(0.18 * SAMPLE_RATE)
    return [dry[i] + (dry[i - d1] * 0.28 if i >= d1 else 0.0) for i in range(n)]


def gen_fire_shutter_slam() -> list[float]:
    dur = 0.75
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(250701)
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        scrape = rng.uniform(-1.0, 1.0) * 0.25 * (t / 0.28) if t < 0.28 else 0.0
        slam = 0.0
        if t >= 0.26:
            dt = t - 0.26
            slam = math.exp(-dt * 14.0) * (math.sin(2.0 * math.pi * 78.0 * dt) * 0.95 + math.sin(2.0 * math.pi * 215.0 * dt) * 0.42 + rng.uniform(-1.0, 1.0) * 0.7)
        out.append(math.tanh((scrape + slam) * 1.65))
    return out


def gen_book_open() -> list[float]:
    dur = 0.22
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(260101)
    prev = 0.0
    lp = 0.0
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        attack = min(1.0, t / 0.008)
        thud_env = math.exp(-t * 26.0) * attack
        thud = (math.sin(2.0 * math.pi * 108.0 * t) * 0.65 + math.sin(2.0 * math.pi * 225.0 * t) * 0.25) * thud_env
        w = rng.uniform(-1.0, 1.0)
        hp = w - prev * 0.72
        prev = w
        lp = lp * 0.65 + hp * 0.35
        rustle_env = math.sin(math.pi * min(1.0, (t - 0.03) / 0.17)) if t >= 0.03 else 0.0
        out.append(math.tanh((thud + lp * rustle_env * 0.55) * 1.15))
    return out


def gen_page_flip() -> list[float]:
    dur = 0.14
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(260202)
    prev1 = 0.0
    prev2 = 0.0
    lp = 0.0
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        w = rng.uniform(-1.0, 1.0)
        hp = w - prev1 * 0.80 + prev2 * 0.18
        prev2 = prev1
        prev1 = w
        lp = lp * 0.42 + hp * 0.58
        env = math.pow(math.sin(math.pi * min(1.0, t / dur)), 0.85) * (0.65 + 0.35 * math.sin(2.0 * math.pi * 24.0 * t))
        snap = math.exp(-abs(t - 0.068) * 180.0) * 0.65 if 0.055 < t < 0.085 else 0.0
        out.append(math.tanh(lp * env * (1.0 + snap) * 1.3))
    return out


def gen_cctv_switch() -> list[float]:
    dur = 0.09
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(300101)
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        click = math.exp(-t * 90.0) * (math.sin(2.0 * math.pi * 1450.0 * t) * 0.6 + math.sin(2.0 * math.pi * 620.0 * t) * 0.4)
        burst = rng.uniform(-1.0, 1.0) * math.exp(-t * 32.0) * 0.42
        out.append(math.tanh((click + burst) * 1.25))
    return out


def gen_cctv_ping() -> list[float]:
    dur = 0.26
    n = int(SAMPLE_RATE * dur)
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        s = 0.0
        if t < 0.11:
            s += math.sin(2.0 * math.pi * 1800.0 * t) * min(1.0, t / 0.006) * math.exp(-t * 16.0)
        elif t >= 0.12:
            dt = t - 0.12
            s += math.sin(2.0 * math.pi * 2400.0 * dt) * min(1.0, dt / 0.006) * math.exp(-dt * 14.0)
        out.append(math.tanh(s * 1.1))
    return out


def gen_drone_hum() -> list[float]:
    dur = 2.0
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(400101)
    lp = 0.0
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        chop = 0.72 + 0.28 * math.sin(2.0 * math.pi * 16.0 * t)
        hum = (
            math.sin(2.0 * math.pi * 92.0 * t) * 0.50
            + math.sin(2.0 * math.pi * 184.0 * t) * 0.28
            + math.sin(2.0 * math.pi * 276.0 * t) * 0.14
            + math.sin(2.0 * math.pi * 46.0 * t) * 0.24
        )
        lp = lp * 0.88 + rng.uniform(-1.0, 1.0) * 0.12
        out.append(math.tanh((hum * chop + lp * 0.36 * chop) * 1.15))
    return out


def gen_sentinel_alarm() -> list[float]:
    dur = 1.10
    n = int(SAMPLE_RATE * dur)
    dry = [0.0] * n
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        cyc = (t * 4.0) % 1.0
        f = 880.0 + 540.0 * (cyc * 2.0 if cyc < 0.5 else (1.0 - cyc) * 2.0)
        phase += 2.0 * math.pi * f / SAMPLE_RATE
        env = min(1.0, t / 0.025) * min(1.0, (dur - t) / 0.08)
        sig = math.sin(phase) * 0.72 + math.sin(phase * 2.0) * 0.26 + math.sin(phase * 3.0) * 0.14
        dry[i] = math.tanh(sig * 1.4) * env
    d1 = int(0.14 * SAMPLE_RATE)
    return [dry[i] + (dry[i - d1] * 0.26 if i >= d1 else 0.0) for i in range(n)]


def gen_drone_disable() -> list[float]:
    dur = 0.75
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(400301)
    phase = 0.0
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        f = 680.0 * ((85.0 / 680.0) ** (t / dur))
        phase += 2.0 * math.pi * f / SAMPLE_RATE
        env = min(1.0, t / 0.01) * math.exp(-t * 2.6)
        servo = (math.sin(phase) * 0.70 + math.sin(phase * 1.5) * 0.28) * env
        spark = math.exp(-t * 22.0) * rng.uniform(-1.0, 1.0) * 0.85 if t < 0.18 else 0.0
        thud = math.exp(-(t - 0.42) * 18.0) * math.sin(2.0 * math.pi * 76.0 * (t - 0.42)) * 0.65 if t >= 0.42 else 0.0
        out.append(math.tanh((servo + spark + thud) * 1.5))
    return out


def gen_vent_crawl_grate() -> list[float]:
    dur = 0.48
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(400401)
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        clank = 0.0
        for h in (0.02, 0.13, 0.29):
            if t >= h:
                dt = t - h
                clank += math.exp(-dt * 28.0) * (
                    math.sin(2.0 * math.pi * (240.0 + h * 310.0) * dt) * 0.65
                    + math.sin(2.0 * math.pi * (690.0 + h * 540.0) * dt) * 0.35
                    + rng.uniform(-1.0, 1.0) * 0.38
                )
        scrape = math.sin(math.pi * min(1.0, t / dur)) * rng.uniform(-1.0, 1.0) * 0.14
        out.append(math.tanh((clank + scrape) * 1.35))
    return out


def gen_ui_horror_hover() -> list[float]:
    dur = 0.08
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(450101)
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        click = math.exp(-t * 95.0) * rng.uniform(-1.0, 1.0) * 0.72
        relay = math.exp(-t * 58.0) * (math.sin(2.0 * math.pi * 1240.0 * t) * 0.42 + math.sin(2.0 * math.pi * 2180.0 * t) * 0.22)
        scrape = math.exp(-t * 28.0) * math.sin(2.0 * math.pi * 120.0 * t) * 0.55
        out.append(math.tanh((click + relay + scrape) * 1.45))
    return out


def gen_ui_horror_press() -> list[float]:
    dur = 0.22
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(450201)
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        clunk = math.exp(-t * 52.0) * rng.uniform(-1.0, 1.0) * 0.85
        latch = math.exp(-max(0.0, t - 0.025) * 44.0) * math.sin(2.0 * math.pi * 310.0 * max(0.0, t - 0.025)) * 0.55 if t >= 0.025 else 0.0
        sub = math.exp(-t * 14.0) * math.sin(2.0 * math.pi * 52.0 * t) * 0.90
        out.append(math.tanh((clunk + latch + sub) * 1.5))
    return out


def gen_elevator_shaft_rumble() -> list[float]:
    dur = 2.5
    n = int(SAMPLE_RATE * dur)
    xf = int(SAMPLE_RATE * 0.25)
    rng = random.Random(470101)
    lp = 0.0
    raw: list[float] = []
    for i in range(n + xf):
        t = i / SAMPLE_RATE
        winch = (
            math.sin(2.0 * math.pi * 46.0 * t) * 0.52
            + math.sin(2.0 * math.pi * 92.0 * t) * 0.24
            + math.sin(2.0 * math.pi * 138.0 * t) * 0.08
        )
        mod = 0.82 + 0.18 * math.sin(2.0 * math.pi * 1.6 * t)
        lp = lp * 0.91 + rng.uniform(-1.0, 1.0) * 0.09
        raw.append(math.tanh((winch * mod + lp * 0.55) * 1.15))
    out: list[float] = []
    for i in range(n):
        if i < xf:
            a = i / xf
            out.append(raw[n + i] * (1.0 - a) + raw[i] * a)
        else:
            out.append(raw[i])
    return out


def gen_elevator_cable_creak() -> list[float]:
    dur = 0.55
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(470201)
    phase = 0.0
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        f = 340.0 + 185.0 * math.sin(2.0 * math.pi * 3.8 * t) + 60.0 * math.sin(2.0 * math.pi * 11.0 * t)
        phase += 2.0 * math.pi * f / SAMPLE_RATE
        env = math.sin(math.pi * min(1.0, t / dur)) ** 0.7
        stick = 0.55 + 0.45 * math.sin(2.0 * math.pi * 23.0 * t)
        scrape = (math.sin(phase) * 0.62 + math.sin(phase * 2.4) * 0.28 + rng.uniform(-1.0, 1.0) * 0.22) * env * stick
        out.append(math.tanh(scrape * 1.35))
    return out


def gen_elevator_brake_hiss() -> list[float]:
    dur = 1.10
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(470301)
    prev = 0.0
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        thud = math.exp(-t * 18.0) * (math.sin(2.0 * math.pi * 64.0 * t) * 0.90 + math.sin(2.0 * math.pi * 135.0 * t) * 0.35)
        w = rng.uniform(-1.0, 1.0)
        hp = w - prev * 0.82
        prev = w
        hiss_env = min(1.0, max(0.0, t - 0.03) / 0.05) * math.exp(-max(0.0, t - 0.08) * 3.2) if t >= 0.03 else 0.0
        out.append(math.tanh((thud + hp * hiss_env * 0.68) * 1.4))
    return out


def gen_elevator_floor_chime() -> list[float]:
    dur = 0.38
    n = int(SAMPLE_RATE * dur)
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        s = 0.0
        if t < 0.19:
            e = min(1.0, t / 0.008) * math.exp(-t * 11.0)
            s += (math.sin(2.0 * math.pi * 640.0 * t) * 0.78 + math.sin(2.0 * math.pi * 1280.0 * t) * 0.20) * e
        else:
            dt = t - 0.19
            e = min(1.0, dt / 0.008) * math.exp(-dt * 12.0)
            s += (math.sin(2.0 * math.pi * 480.0 * dt) * 0.80 + math.sin(2.0 * math.pi * 960.0 * dt) * 0.18) * e
        out.append(math.tanh(s * 1.15))
    return out


def gen_monster_rasp_breath() -> list[float]:
    dur = 1.60
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(500101)
    out: list[float] = []
    lp1 = lp2 = phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        env = 0.0
        freq = 82.0
        if t < 0.72:
            p = t / 0.72
            env = (math.sin(math.pi * p) ** 1.35) * 0.75
            freq = 72.0 + 28.0 * p
        elif t >= 0.78:
            p = (t - 0.78) / 0.80
            env = (math.sin(math.pi * min(1.0, p)) ** 0.9) * 1.0
            freq = 108.0 - 36.0 * p
        w = rng.uniform(-1.0, 1.0)
        lp1 = lp1 * 0.86 + w * 0.14
        lp2 = lp2 * 0.94 + lp1 * 0.06
        bp = lp1 - lp2
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        rasp = 0.55 + 0.45 * math.sin(phase) * math.sin(2.0 * math.pi * 23.0 * t + lp2 * 3.0)
        wet = math.sin(phase * 1.5) * 0.25 + bp * 2.4 * rasp
        out.append(math.tanh(wet * env * 1.45))
    return out


def gen_monster_jaw_click() -> list[float]:
    dur = 0.35
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(500202)
    out: list[float] = []
    hits = [0.02, 0.13, 0.25]
    for i in range(n):
        t = i / SAMPLE_RATE
        s = 0.0
        for h, ct in enumerate(hits):
            dt = t - ct
            if 0.0 <= dt < 0.085:
                snap = math.exp(-dt * 210.0) * rng.uniform(-1.0, 1.0)
                f1 = 1850.0 + h * 340.0
                f2 = 2920.0 - h * 260.0
                ring = (math.sin(2.0 * math.pi * f1 * dt) * 0.55 + math.sin(2.0 * math.pi * f2 * dt) * 0.35) * math.exp(-dt * 82.0)
                bone = math.sin(2.0 * math.pi * 380.0 * dt) * math.exp(-dt * 110.0) * 0.45
                s += (snap * 0.95 + ring + bone) * (1.1 if h == 1 else 0.92)
        out.append(math.tanh(s * 1.35))
    return out


def gen_monster_apex_screech() -> list[float]:
    dur = 1.15
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(500303)
    out: list[float] = []
    phase = mod_phase = sub_phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        p = t / dur
        carrier = (420.0 + (1480.0 - 420.0) * (p / 0.22)) if p < 0.22 else (1480.0 - (1480.0 - 620.0) * ((p - 0.22) / 0.78))
        vib = math.sin(2.0 * math.pi * 34.0 * t) * 95.0
        mod_phase += 2.0 * math.pi * (carrier * 1.414) / SAMPLE_RATE
        fm = math.sin(mod_phase) * (320.0 + 260.0 * math.sin(math.pi * p))
        phase += 2.0 * math.pi * (carrier + vib + fm) / SAMPLE_RATE
        sub_phase += 2.0 * math.pi * (68.0 - 22.0 * p) / SAMPLE_RATE
        env = min(1.0, t / 0.035) * math.exp(-max(0.0, t - 0.28) * 2.2)
        shriek = math.sin(phase) * 0.68 + math.sin(phase * 1.98) * 0.28 + rng.uniform(-1.0, 1.0) * 0.22
        sub = math.sin(sub_phase) * 0.45 * math.exp(-t * 1.6)
        out.append(math.tanh((shriek * 1.55 + sub) * env))
    return out


def gen_light_switch_clack() -> list[float]:
    dur = 0.18
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(500404)
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        s = 0.0
        if t >= 0.004:
            dt1 = t - 0.004
            s += math.exp(-dt1 * 140.0) * (math.sin(2.0 * math.pi * 195.0 * dt1) * 0.8 + rng.uniform(-1.0, 1.0) * 0.7)
            s += math.exp(-dt1 * 240.0) * math.sin(2.0 * math.pi * 1650.0 * dt1) * 0.55
        if t >= 0.052:
            dt2 = t - 0.052
            s += math.exp(-dt2 * 70.0) * (math.sin(2.0 * math.pi * 128.0 * dt2) * 0.95 + math.sin(2.0 * math.pi * 520.0 * dt2) * 0.35)
            s += math.exp(-dt2 * 190.0) * rng.uniform(-1.0, 1.0) * 0.6
        out.append(math.tanh(s * 1.25))
    return out


def gen_bio_vial_alert() -> list[float]:
    dur = 0.42
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(500505)
    out: list[float] = []
    prev = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        beep = 0.0
        if t < 0.11:
            e = min(1.0, t / 0.005) * min(1.0, (0.11 - t) / 0.01)
            beep = (math.sin(2.0 * math.pi * 1650.0 * t) + 0.25 * math.sin(2.0 * math.pi * 3300.0 * t)) * e
        elif 0.145 <= t < 0.275:
            dt = t - 0.145
            e = min(1.0, dt / 0.005) * min(1.0, (0.13 - dt) / 0.01)
            beep = (math.sin(2.0 * math.pi * 2150.0 * dt) + 0.25 * math.sin(2.0 * math.pi * 4300.0 * dt)) * e
        w = rng.uniform(-1.0, 1.0)
        hp = w - prev * 0.85
        prev = w
        hiss = 0.0
        if t >= 0.18:
            dt = t - 0.18
            hiss = hp * min(1.0, dt / 0.02) * math.exp(-dt * 9.5) * 0.48
        out.append(math.tanh((beep * 0.92 + hiss) * 1.2))
    return out


def main() -> None:
    assets: dict[str, list[float]] = {
        "ambient_hum.wav": gen_ambient_hum(),
        "footstep_1.wav": gen_footstep(101, 92.0),
        "footstep_2.wav": gen_footstep(102, 108.0),
        "footstep_3.wav": gen_footstep(103, 126.0),
        "flashlight_click.wav": gen_flashlight_click(),
        "crank_charge.wav": gen_crank_charge(),
        "scanner_beep.wav": gen_scanner_beep(),
        "fuse_spark.wav": gen_fuse_spark(),
        "breaker_switch.wav": gen_breaker_switch(),
        "vent_hiss.wav": gen_vent_hiss(),
        "crate_drop.wav": gen_crate_drop(),
        "locker_door.wav": gen_locker_door(),
        "entity_step.wav": gen_entity_step(),
        "entity_sonar.wav": gen_entity_sonar(),
        "entity_alert.wav": gen_entity_alert(),
        "jumpscare.wav": gen_jumpscare(),
        "heartbeat.wav": gen_heartbeat(),
        "airlock_unlock.wav": gen_airlock_unlock(),
        "glass_slam.wav": gen_glass_slam(),
        "shutter_open.wav": gen_shutter_open(),
        "ui_hover.wav": gen_ui_hover(),
        "ui_click.wav": gen_ui_click(),
        "eye_contact_sting.wav": gen_eye_contact_sting(),
        "capture_crunch.wav": gen_capture_crunch(),
        "brownout_powerdown.wav": gen_brownout_powerdown(),
        "override_siren.wav": gen_override_siren(),
        "upload_ping.wav": gen_upload_ping(),
        "generator_crank.wav": gen_generator_crank(),
        "beacon_lock.wav": gen_beacon_lock(),
        "pipe_rattle.wav": gen_pipe_rattle(),
        "breath_hold_in.wav": gen_breath_hold_in(),
        "breath_gasp.wav": gen_breath_gasp(),
        "flash_overload.wav": gen_flash_overload(),
        "entity_stun.wav": gen_entity_stun(),
        "glass_crunch.wav": gen_glass_crunch(),
        "intercom_horn.wav": gen_intercom_horn(),
        "fire_shutter_slam.wav": gen_fire_shutter_slam(),
        "book_open.wav": gen_book_open(),
        "page_flip.wav": gen_page_flip(),
        "cctv_switch.wav": gen_cctv_switch(),
        "cctv_ping.wav": gen_cctv_ping(),
        "drone_hum.wav": gen_drone_hum(),
        "sentinel_alarm.wav": gen_sentinel_alarm(),
        "drone_disable.wav": gen_drone_disable(),
        "vent_crawl_grate.wav": gen_vent_crawl_grate(),
        "ui_horror_hover.wav": gen_ui_horror_hover(),
        "ui_horror_press.wav": gen_ui_horror_press(),
        "elevator_shaft_rumble.wav": gen_elevator_shaft_rumble(),
        "elevator_cable_creak.wav": gen_elevator_cable_creak(),
        "elevator_brake_hiss.wav": gen_elevator_brake_hiss(),
        "elevator_floor_chime.wav": gen_elevator_floor_chime(),
        "monster_rasp_breath.wav": gen_monster_rasp_breath(),
        "monster_jaw_click.wav": gen_monster_jaw_click(),
        "monster_apex_screech.wav": gen_monster_apex_screech(),
        "light_switch_clack.wav": gen_light_switch_clack(),
        "bio_vial_alert.wav": gen_bio_vial_alert(),
    }
    for name, samples in assets.items():
        write_wav(name, samples)
        print(f"Generated {name}: {len(samples)} samples")


if __name__ == "__main__":
    main()
