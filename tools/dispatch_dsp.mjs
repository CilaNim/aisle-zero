import fs from "node:fs";
import path from "node:path";

const RAW_DIR = path.resolve("assets/audio/raw_dispatch");
const SPLIT_RAW_DIR = path.join(RAW_DIR, "_split_raw");
const OUT_DIR = path.resolve("assets/audio/dispatch");

const SAMPLE_RATE = 22050;

const BASE_IDS = [
  "vo_task_done_01",
  "vo_task_done_02",
  "vo_task_done_03",
  "vo_task_done_04",
  "vo_task_done_05",
  "vo_task_done_06",
  "vo_airlock_open_01",
  "vo_airlock_open_02",
  "vo_airlock_open_03",
  "vo_taunt_01",
  "vo_taunt_02",
  "vo_taunt_03",
  "vo_taunt_04",
  "vo_taunt_05",
  "vo_taunt_06",
  "vo_taunt_07",
  "vo_taunt_08",
  "vo_shift_end_01",
  "vo_shift_end_02",
  "vo_shift_end_03",
  "vo_shift_end_04",
  "vo_shift_end_05",
  "vo_shift_end_06",
  "vo_shift_end_07",
  "vo_shift_end_08",
  "vo_shift_end_09",
  "vo_shift_end_10_escape",
  "vo_shift_end_10_true",
];

// 1-indexed clips with dramatic internal pauses that MUST stay whole
const DANGER_CLIPS = new Set([1, 2, 4, 8, 11, 13, 18, 23, 25, 27]);
const QUIET_CLIPS = new Set([4, 9, 17, 23]);

// 27 verified boundary anchor timestamps (seconds)
const ANCHORS = {
  en: [5.0, 10.0, 14.0, 19.0, 24.0, 29.0, 35.0, 41.0, 46.0, 52.0, 58.0, 63.0, 69.0, 73.0, 78.0, 83.0, 89.0, 97.0, 103.0, 113.0, 120.0, 130.0, 140.0, 148.0, 158.0, 169.0, 179.0],
  ru: [5.0, 10.0, 15.0, 21.0, 25.0, 30.0, 36.0, 42.0, 47.0, 53.0, 59.0, 64.0, 69.0, 75.0, 80.0, 85.0, 91.0, 99.0, 106.0, 116.0, 124.0, 133.0, 143.0, 152.0, 163.0, 173.0, 182.0],
};

function readWavMonoFloat32(filePath) {
  const buf = fs.readFileSync(filePath);
  if (buf.toString("ascii", 0, 4) !== "RIFF" || buf.toString("ascii", 8, 12) !== "WAVE") {
    throw new Error(`Invalid WAV: ${filePath}`);
  }
  let offset = 12;
  let channels = 1;
  let sampleRate = SAMPLE_RATE;
  let bitsPerSample = 16;
  let dataStart = -1;
  let dataLen = 0;
  while (offset + 8 <= buf.length) {
    const id = buf.toString("ascii", offset, offset + 4);
    const size = buf.readUInt32LE(offset + 4);
    if (id === "fmt ") {
      channels = buf.readUInt16LE(offset + 10);
      sampleRate = buf.readUInt32LE(offset + 12);
      bitsPerSample = buf.readUInt16LE(offset + 22);
    } else if (id === "data") {
      dataStart = offset + 8;
      dataLen = Math.min(size, buf.length - dataStart);
      break;
    }
    offset += 8 + size + (size % 2);
  }
  if (dataStart < 0 || bitsPerSample !== 16) {
    throw new Error(`Unsupported WAV format in ${filePath}: bits=${bitsPerSample}`);
  }
  const frames = Math.floor(dataLen / (2 * channels));
  const out = new Float32Array(frames);
  for (let i = 0; i < frames; i++) {
    let sum = 0;
    for (let c = 0; c < channels; c++) {
      sum += buf.readInt16LE(dataStart + (i * channels + c) * 2) / 32768.0;
    }
    out[i] = sum / channels;
  }
  return { samples: out, sampleRate };
}

function writeWavMonoInt16(filePath, samples, sampleRate = SAMPLE_RATE) {
  fs.mkdirSync(path.dirname(filePath), { recursive: true });
  const dataLen = samples.length * 2;
  const buf = Buffer.alloc(44 + dataLen);
  buf.write("RIFF", 0, "ascii");
  buf.writeUInt32LE(36 + dataLen, 4);
  buf.write("WAVE", 8, "ascii");
  buf.write("fmt ", 12, "ascii");
  buf.writeUInt32LE(16, 16);
  buf.writeUInt16LE(1, 20);
  buf.writeUInt16LE(1, 22);
  buf.writeUInt32LE(sampleRate, 24);
  buf.writeUInt32LE(sampleRate * 2, 28);
  buf.writeUInt16LE(2, 32);
  buf.writeUInt16LE(16, 34);
  buf.write("data", 36, "ascii");
  buf.writeUInt32LE(dataLen, 40);
  for (let i = 0; i < samples.length; i++) {
    const v = Math.max(-1.0, Math.min(1.0, samples[i]));
    buf.writeInt16LE(Math.round(v * 32767.0), 44 + i * 2);
  }
  fs.writeFileSync(filePath, buf);
}

function toDb(linear) {
  return 20.0 * Math.log10(Math.max(1e-7, linear));
}

function calcPeakRmsDb(samples, startIdx = 0, endIdx = samples.length) {
  let peak = 0;
  let sumSq = 0;
  const n = Math.max(1, endIdx - startIdx);
  for (let i = startIdx; i < endIdx; i++) {
    const a = Math.abs(samples[i]);
    if (a > peak) peak = a;
    sumSq += samples[i] * samples[i];
  }
  return { peakDb: toDb(peak), rmsDb: toDb(Math.sqrt(sumSq / n)) };
}

function computeRmsEnvelope(samples, sr, winMs = 20, hopMs = 10) {
  const win = Math.round((sr * winMs) / 1000);
  const hop = Math.round((sr * hopMs) / 1000);
  const env = [];
  for (let i = 0; i + win <= samples.length; i += hop) {
    let sumSq = 0;
    for (let j = 0; j < win; j++) {
      const s = samples[i + j];
      sumSq += s * s;
    }
    const rms = Math.sqrt(sumSq / win);
    env.push({ t: (i + win * 0.5) / sr, i0: i, i1: i + win, rms, db: toDb(rms) });
  }
  return env;
}

function detectValleys(env, thresholdDb, minDurSec = 0.12) {
  const valleys = [];
  let inSil = false;
  let sIdx = 0;
  for (let i = 0; i < env.length; i++) {
    const quiet = env[i].db < thresholdDb;
    if (quiet && !inSil) {
      inSil = true;
      sIdx = i;
    } else if (!quiet && inSil) {
      inSil = false;
      const start = env[sIdx].t;
      const end = env[i - 1].t;
      const dur = end - start;
      if (dur >= minDurSec) {
        let minDb = 0;
        let minT = (start + end) * 0.5;
        for (let k = sIdx; k < i; k++) {
          if (env[k].db < minDb) {
            minDb = env[k].db;
            minT = env[k].t;
          }
        }
        valleys.push({ start, end, center: (start + end) * 0.5, minT, dur, minDb });
      }
    }
  }
  return valleys;
}

function dpPickBoundaries(valleys, anchors, totalDur) {
  const K = anchors.length; // 27
  const INF = 1e18;
  // Filter valleys per anchor within ±2.8s window
  const cands = anchors.map((a) => {
    const list = valleys.filter((v) => Math.abs(v.center - a) <= 2.8);
    if (list.length === 0) {
      // Fallback: nearest valley regardless of distance
      const sorted = [...valleys].sort((x, y) => Math.abs(x.center - a) - Math.abs(y.center - a));
      return sorted.slice(0, 3);
    }
    return list;
  });

  const dp = cands.map((c) => new Float64Array(c.length).fill(INF));
  const prev = cands.map((c) => new Int32Array(c.length).fill(-1));

  function valleyScore(v, anchor) {
    const dt = v.center - anchor;
    // Prefer long, deep silence valleys close to anchor
    const distPenalty = dt * dt * 2.4;
    const lenBonus = Math.min(v.dur, 1.4) * 5.0;
    const depthBonus = Math.min(Math.max(-v.minDb - 38.0, 0), 30.0) * 0.14;
    return distPenalty - lenBonus - depthBonus;
  }

  for (let j = 0; j < cands[0].length; j++) {
    const segDur = cands[0][j].center;
    if (segDur < 1.5 || segDur > 16.0) continue;
    dp[0][j] = valleyScore(cands[0][j], anchors[0]);
  }

  for (let k = 1; k < K; k++) {
    for (let j = 0; j < cands[k].length; j++) {
      const vc = cands[k][j];
      const base = valleyScore(vc, anchors[k]);
      for (let p = 0; p < cands[k - 1].length; p++) {
        if (dp[k - 1][p] >= INF * 0.5) continue;
        const vp = cands[k - 1][p];
        const segDur = vc.center - vp.center;
        if (segDur < 1.5 || segDur > 16.0) continue;
        const cost = dp[k - 1][p] + base;
        if (cost < dp[k][j]) {
          dp[k][j] = cost;
          prev[k][j] = p;
        }
      }
    }
  }

  let bestJ = -1;
  let bestCost = INF;
  for (let j = 0; j < cands[K - 1].length; j++) {
    if (dp[K - 1][j] >= INF * 0.5) continue;
    const lastDur = totalDur - cands[K - 1][j].center;
    if (lastDur < 1.5 || lastDur > 16.0) continue;
    if (dp[K - 1][j] < bestCost) {
      bestCost = dp[K - 1][j];
      bestJ = j;
    }
  }

  if (bestJ < 0) {
    throw new Error("DP failed to find 27 valid silence boundaries!");
  }

  const chosen = new Array(K);
  let cur = bestJ;
  for (let k = K - 1; k >= 0; k--) {
    chosen[k] = cands[k][cur];
    cur = prev[k][cur];
  }
  return chosen;
}

function splitLanguage(lang) {
  const wavPath = path.join(RAW_DIR, `_raw_full_${lang}.wav`);
  const { samples, sampleRate } = readWavMonoFloat32(wavPath);
  const totalDur = samples.length / sampleRate;
  const env = computeRmsEnvelope(samples, sampleRate, 20, 10);

  // Estimate raw noise floor (10th percentile RMS dB)
  const dbs = env.map((e) => e.db).sort((a, b) => a - b);
  const p10 = dbs[Math.floor(dbs.length * 0.10)];
  const thresholdDb = Math.max(-52.0, Math.min(-34.0, p10 + 11.0));
  const valleys = detectValleys(env, thresholdDb, 0.12);

  console.log(`[SPLIT ${lang.toUpperCase()}] dur=${totalDur.toFixed(3)}s | noiseFloorP10=${p10.toFixed(1)}dB | thresh=${thresholdDb.toFixed(1)}dB | valleys=${valleys.length}`);

  const chosen = dpPickBoundaries(valleys, ANCHORS[lang], totalDur);

  const overridePath = path.join(RAW_DIR, `split_overrides_${lang}.json`);
  const overrides = fs.existsSync(overridePath) ? JSON.parse(fs.readFileSync(overridePath, "utf8")) : {};

  fs.mkdirSync(SPLIT_RAW_DIR, { recursive: true });
  const auditLines = [
    `# AISLE ZERO Raw Dispatch Split Audit (${lang.toUpperCase()})`,
    `# Method: Raw PCM (no pre-norm/comp) 20ms RMS envelope + anchor-guided DP over silence valleys`,
    `# Source: _raw_full_${lang}.wav (${totalDur.toFixed(3)}s, ${sampleRate}Hz mono) | P10=${p10.toFixed(1)}dB | Threshold=${thresholdDb.toFixed(1)}dB | Valleys=${valleys.length}`,
    `# idx | id                     | start_s | end_s   | dur_s  | peak_dB | rms_dB  | gap_after_ms | note`,
    `# ----+------------------------+---------+---------+--------+---------+---------+--------------+-----------------------------`,
  ];

  // Raw speech detection threshold inside each region
  const edgeThrDb = Math.max(-48.0, Math.min(-34.0, p10 + 10.0));
  const leadSamples = Math.round(sampleRate * 0.070); // 70 ms lead-in
  const tailSamples = Math.round(sampleRate * 0.120); // 120 ms tail
  const fadeSamples = Math.round(sampleRate * 0.015); // 15 ms edge fade

  for (let i = 0; i < BASE_IDS.length; i++) {
    const baseId = BASE_IDS[i];
    const num = i + 1;
    let regStartSec = i === 0 ? 0.0 : chosen[i - 1].center;
    let regEndSec = i === BASE_IDS.length - 1 ? totalDur : chosen[i].center;
    let startSamp, endSamp;
    let note = DANGER_CLIPS.has(num) ? "[INTERNAL-PAUSE-SAFE]" : "";
    if (QUIET_CLIPS.has(num)) note += (note ? " " : "") + "[QUIET]";
    if (num === 28) note += (note ? " " : "") + "[SCREAM]";

    if (overrides[baseId]) {
      startSamp = Math.max(0, Math.round(overrides[baseId][0] * sampleRate));
      endSamp = Math.min(samples.length, Math.round(overrides[baseId][1] * sampleRate));
      note += (note ? " " : "") + "[OVERRIDE]";
    } else {
      const r0 = Math.max(0, Math.round(regStartSec * sampleRate));
      const r1 = Math.min(samples.length, Math.round(regEndSec * sampleRate));
      // Find first and last 10ms frame above edgeThrDb inside [r0, r1]
      const hop = Math.round(sampleRate * 0.010);
      let firstOn = r0;
      let lastOff = r1;
      for (let pos = r0; pos + hop <= r1; pos += hop) {
        let sumSq = 0;
        for (let k = 0; k < hop; k++) sumSq += samples[pos + k] * samples[pos + k];
        if (toDb(Math.sqrt(sumSq / hop)) >= edgeThrDb) {
          firstOn = pos;
          break;
        }
      }
      for (let pos = r1 - hop; pos >= r0; pos -= hop) {
        let sumSq = 0;
        for (let k = 0; k < hop; k++) sumSq += samples[pos + k] * samples[pos + k];
        if (toDb(Math.sqrt(sumSq / hop)) >= edgeThrDb) {
          lastOff = pos + hop;
          break;
        }
      }
      startSamp = Math.max(r0, firstOn - leadSamples);
      endSamp = Math.min(r1, lastOff + tailSamples);
      if ((endSamp - startSamp) / sampleRate < 1.5) {
        startSamp = r0;
        endSamp = r1;
      }
    }

    const slice = new Float32Array(endSamp - startSamp);
    for (let k = 0; k < slice.length; k++) slice[k] = samples[startSamp + k];
    // 15 ms micro-fade at edges (0 clicks)
    const fLen = Math.min(fadeSamples, Math.floor(slice.length / 4));
    for (let k = 0; k < fLen; k++) {
      const g = k / fLen;
      slice[k] *= g;
      slice[slice.length - 1 - k] *= g;
    }

    const outPath = path.join(SPLIT_RAW_DIR, `${baseId}_${lang}.wav`);
    writeWavMonoInt16(outPath, slice, sampleRate);
    const { peakDb, rmsDb } = calcPeakRmsDb(slice);
    const sSec = startSamp / sampleRate;
    const eSec = endSamp / sampleRate;
    const dSec = eSec - sSec;
    const gapMs = i < chosen.length ? Math.round(chosen[i].dur * 1000) : 0;

    auditLines.push(
      `  ${String(num).padStart(2, "0")}  | ${baseId.padEnd(22)} | ${sSec.toFixed(3).padStart(7)} | ${eSec.toFixed(3).padStart(7)} | ${dSec.toFixed(3).padStart(6)} | ${peakDb.toFixed(1).padStart(7)} | ${rmsDb.toFixed(1).padStart(7)} | ${String(gapMs).padStart(12)} | ${note}`
    );
  }

  const auditPath = path.join(RAW_DIR, `split_audit_${lang}.txt`);
  fs.writeFileSync(auditPath, auditLines.join("\n") + "\n", "utf8");
  console.log(`[SPLIT ${lang.toUpperCase()}] Wrote 28 raw clips + ${auditPath}`);
}

// ---------- Biquad / BS.1770-4 K-Weighting / PA Mastering ----------

function designHighPass(fc, fs, q = 0.70710678) {
  const w0 = (2 * Math.PI * fc) / fs;
  const c = Math.cos(w0);
  const alpha = Math.sin(w0) / (2 * q);
  const a0 = 1 + alpha;
  return { b0: (1 + c) / 2 / a0, b1: -(1 + c) / a0, b2: (1 + c) / 2 / a0, a1: (-2 * c) / a0, a2: (1 - alpha) / a0 };
}

function designLowPass(fc, fs, q = 0.70710678) {
  const w0 = (2 * Math.PI * fc) / fs;
  const c = Math.cos(w0);
  const alpha = Math.sin(w0) / (2 * q);
  const a0 = 1 + alpha;
  return { b0: (1 - c) / 2 / a0, b1: (1 - c) / a0, b2: (1 - c) / 2 / a0, a1: (-2 * c) / a0, a2: (1 - alpha) / a0 };
}

function designHighShelf(fc, gainDb, fs, q = 0.70710678) {
  const A = Math.pow(10, gainDb / 40.0);
  const w0 = (2 * Math.PI * fc) / fs;
  const c = Math.cos(w0);
  const s = Math.sin(w0);
  const alpha = (s / 2) * Math.sqrt((A + 1 / A) * (1 / q - 1) + 2);
  const twoSqrtAAlpha = 2 * Math.sqrt(A) * alpha;
  const a0 = A + 1 - (A - 1) * c + twoSqrtAAlpha;
  return {
    b0: (A * (A + 1 + (A - 1) * c + twoSqrtAAlpha)) / a0,
    b1: (-2 * A * (A - 1 + (A + 1) * c)) / a0,
    b2: (A * (A + 1 + (A - 1) * c - twoSqrtAAlpha)) / a0,
    a1: (2 * (A - 1 - (A + 1) * c)) / a0,
    a2: (A + 1 - (A - 1) * c - twoSqrtAAlpha) / a0,
  };
}

function applyBiquad(samples, coef) {
  const out = new Float32Array(samples.length);
  let x1 = 0, x2 = 0, y1 = 0, y2 = 0;
  for (let i = 0; i < samples.length; i++) {
    const x = samples[i];
    const y = coef.b0 * x + coef.b1 * x1 + coef.b2 * x2 - coef.a1 * y1 - coef.a2 * y2;
    x2 = x1; x1 = x; y2 = y1; y1 = y;
    out[i] = y;
  }
  return out;
}

// BS.1770-4 K-weighted integrated loudness (accurate for fs=22050Hz)
function measureIntegratedLufs(samples, fs = SAMPLE_RATE) {
  const stage1 = designHighShelf(1681.974450955533, 3.999843853973347, fs, 0.7071752369554196);
  const stage2 = designHighPass(38.13547087602444, fs, 0.5003270373238773);
  const kw = applyBiquad(applyBiquad(samples, stage1), stage2);

  const blockLen = Math.round(fs * 0.400);
  const stepLen = Math.round(fs * 0.100);
  const blockPowers = [];
  if (kw.length < blockLen) {
    let s = 0;
    for (let i = 0; i < kw.length; i++) s += kw[i] * kw[i];
    const ms = s / Math.max(1, kw.length);
    return -0.691 + 10.0 * Math.log10(Math.max(1e-12, ms));
  }
  for (let start = 0; start + blockLen <= kw.length; start += stepLen) {
    let s = 0;
    for (let i = 0; i < blockLen; i++) s += kw[start + i] * kw[start + i];
    const ms = s / blockLen;
    const lk = -0.691 + 10.0 * Math.log10(Math.max(1e-12, ms));
    if (lk > -70.0) blockPowers.push({ ms, lk });
  }
  if (blockPowers.length === 0) return -70.0;
  let meanAbs = 0;
  for (const b of blockPowers) meanAbs += b.ms;
  meanAbs /= blockPowers.length;
  const relGate = -0.691 + 10.0 * Math.log10(Math.max(1e-12, meanAbs)) - 10.0;
  let meanRel = 0;
  let cntRel = 0;
  for (const b of blockPowers) {
    if (b.lk >= relGate) {
      meanRel += b.ms;
      cntRel++;
    }
  }
  if (cntRel === 0) return -0.691 + 10.0 * Math.log10(Math.max(1e-12, meanAbs));
  return -0.691 + 10.0 * Math.log10(Math.max(1e-12, meanRel / cntRel));
}

function applySoftKneeCompressor(samples, fs, threshDb = -22.0, ratio = 3.2, attackMs = 8.0, releaseMs = 90.0, kneeDb = 4.0) {
  const out = new Float32Array(samples.length);
  const attCoef = Math.exp(-1.0 / ((attackMs * 0.001) * fs));
  const relCoef = Math.exp(-1.0 / ((releaseMs * 0.001) * fs));
  let envDb = -60.0;
  const halfKnee = kneeDb * 0.5;
  for (let i = 0; i < samples.length; i++) {
    const absDb = toDb(Math.abs(samples[i]));
    if (absDb > envDb) envDb = attCoef * envDb + (1.0 - attCoef) * absDb;
    else envDb = relCoef * envDb + (1.0 - relCoef) * absDb;
    let gainDb = 0.0;
    if (envDb <= threshDb - halfKnee) {
      gainDb = 0.0;
    } else if (envDb >= threshDb + halfKnee) {
      gainDb = (threshDb + (envDb - threshDb) / ratio) - envDb;
    } else {
      const x = envDb - threshDb + halfKnee;
      gainDb = ((1.0 / ratio - 1.0) * x * x) / (2.0 * kneeDb);
    }
    out[i] = samples[i] * Math.pow(10.0, gainDb / 20.0);
  }
  return out;
}

// Delicate concrete room reverb (0.24s RT60, 11% wet)
function applyConcreteReverb(samples, fs = SAMPLE_RATE, wetMix = 0.11) {
  const n = samples.length;
  const combDelays = [0.0173, 0.0231, 0.0297, 0.0361].map((s) => Math.round(s * fs));
  const combGains = [0.44, 0.39, 0.34, 0.29]; // ~0.24s RT60 tail
  const wet = new Float32Array(n);
  for (let c = 0; c < combDelays.length; c++) {
    const d = combDelays[c];
    const g = combGains[c];
    const ring = new Float32Array(d);
    let idx = 0;
    let lp = 0;
    for (let i = 0; i < n; i++) {
      const y = ring[idx];
      // Damped high-frequency absorption like concrete walls
      lp = lp * 0.45 + y * 0.55;
      ring[idx] = samples[i] + lp * g;
      idx = (idx + 1) % d;
      wet[i] += y * 0.25;
    }
  }
  // 1 short allpass diffuser
  const apLen = Math.round(0.0067 * fs);
  const apBuf = new Float32Array(apLen);
  let apIdx = 0;
  const out = new Float32Array(n);
  const dryMix = 1.0 - wetMix;
  for (let i = 0; i < n; i++) {
    const bv = apBuf[apIdx];
    const inp = wet[i];
    const apOut = -0.5 * inp + bv;
    apBuf[apIdx] = inp + 0.5 * apOut;
    apIdx = (apIdx + 1) % apLen;
    out[i] = samples[i] * dryMix + apOut * wetMix;
  }
  return out;
}

// Short crisp PA speaker relay click (0.05s at -16 dBFS)
function makePaClick(fs = SAMPLE_RATE) {
  const len = Math.round(0.050 * fs);
  const click = new Float32Array(len);
  let seed = 0x51a7c3;
  for (let i = 0; i < len; i++) {
    seed = (seed * 1664525 + 1013904223) >>> 0;
    const noise = ((seed / 4294967296.0) * 2.0 - 1.0);
    const t = i / fs;
    const env = Math.exp(-t * 140.0) * (1.0 - Math.exp(-t * 2800.0));
    const chirp = Math.sin(2.0 * Math.PI * (1450.0 - t * 9000.0) * t) * Math.exp(-t * 180.0);
    click[i] = noise * env * 0.55 + chirp * 0.45;
  }
  const bp = applyBiquad(applyBiquad(click, designHighPass(420, fs)), designLowPass(3200, fs));
  let pk = 0;
  for (let i = 0; i < bp.length; i++) pk = Math.max(pk, Math.abs(bp[i]));
  const target = Math.pow(10.0, -16.0 / 20.0); // -16 dBFS
  const gain = pk > 1e-6 ? target / pk : 0.0;
  for (let i = 0; i < bp.length; i++) bp[i] *= gain;
  return bp;
}

// Smooth lookahead true-peak style limiter
function applyPeakLimiter(samples, ceilingDb, fs = SAMPLE_RATE) {
  const ceiling = Math.pow(10.0, ceilingDb / 20.0);
  const out = new Float32Array(samples.length);
  const relCoef = Math.exp(-1.0 / (0.045 * fs));
  const look = Math.round(0.004 * fs);
  let curGain = 1.0;
  for (let i = 0; i < samples.length; i++) {
    let winPeak = Math.abs(samples[i]);
    const end = Math.min(samples.length, i + look);
    for (let j = i + 1; j < end; j++) {
      const a = Math.abs(samples[j]);
      if (a > winPeak) winPeak = a;
    }
    const reqGain = winPeak > ceiling ? ceiling / winPeak : 1.0;
    if (reqGain < curGain) curGain = reqGain;
    else curGain = curGain * relCoef + reqGain * (1.0 - relCoef);
    let y = samples[i] * curGain;
    if (y > ceiling) y = ceiling;
    else if (y < -ceiling) y = -ceiling;
    out[i] = y;
  }
  return out;
}

function masterAll() {
  fs.mkdirSync(OUT_DIR, { recursive: true });
  const hpf = designHighPass(240.0, SAMPLE_RATE, 0.70710678);
  const lpf = designLowPass(4100.0, SAMPLE_RATE, 0.70710678);
  const paClick = makePaClick(SAMPLE_RATE);

  let minDur = 999, maxDur = 0;
  let totalBytes = 0;
  const highlights = new Set([1, 4, 9, 17, 23, 28]);
  const summary = [];

  for (const lang of ["ru", "en"]) {
    for (let i = 0; i < BASE_IDS.length; i++) {
      const num = i + 1;
      const baseId = BASE_IDS[i];
      const inPath = path.join(SPLIT_RAW_DIR, `${baseId}_${lang}.wav`);
      const outPath = path.join(OUT_DIR, `${baseId}_${lang}.wav`);
      const { samples: raw, sampleRate } = readWavMonoFloat32(inPath);
      if (sampleRate !== SAMPLE_RATE) {
        throw new Error(`Unexpected SR ${sampleRate} in ${inPath}`);
      }

      // 1. VECTRA PA bandpass 240 - 4100 Hz (no pitch/rate change!)
      let sig = applyBiquad(applyBiquad(raw, hpf), lpf);
      // 2. Gentle 3.2:1 compressor
      sig = applySoftKneeCompressor(sig, SAMPLE_RATE, -22.0, 3.2, 8.0, 90.0, 4.0);
      // 3. Delicate concrete reverb (11% wet, 0.24s)
      sig = applyConcreteReverb(sig, SAMPLE_RATE, 0.11);

      // 4. Individual integrated LUFS normalization + limiter (2-pass refinement)
      const targetLufs = num === 28 ? -15.5 : -17.0;
      const ceilingDb = num === 28 ? -1.5 : -1.8;

      for (let pass = 0; pass < 3; pass++) {
        const curLufs = measureIntegratedLufs(sig, SAMPLE_RATE);
        const deltaDb = Math.max(-18.0, Math.min(20.0, targetLufs - curLufs));
        const linGain = Math.pow(10.0, deltaDb / 20.0);
        for (let k = 0; k < sig.length; k++) sig[k] *= linGain;
        sig = applyPeakLimiter(sig, ceilingDb, SAMPLE_RATE);
      }

      // 5. Mix crisp 0.05s -16 dB PA click at start (inside 70ms lead-in)
      for (let k = 0; k < Math.min(paClick.length, sig.length); k++) {
        sig[k] = Math.max(-0.98, Math.min(0.98, sig[k] + paClick[k]));
      }
      // Re-clamp hard peak ceiling strictly
      const hardCeil = Math.pow(10.0, ceilingDb / 20.0);
      for (let k = 0; k < sig.length; k++) {
        if (sig[k] > hardCeil) sig[k] = hardCeil;
        else if (sig[k] < -hardCeil) sig[k] = -hardCeil;
      }

      // Micro fade out last 12ms
      const fadeOut = Math.min(Math.round(0.012 * SAMPLE_RATE), sig.length);
      for (let k = 0; k < fadeOut; k++) {
        sig[sig.length - 1 - k] *= k / fadeOut;
      }

      writeWavMonoInt16(outPath, sig, SAMPLE_RATE);
      const stat = fs.statSync(outPath);
      totalBytes += stat.size;
      const dur = sig.length / SAMPLE_RATE;
      minDur = Math.min(minDur, dur);
      maxDur = Math.max(maxDur, dur);
      const finalLufs = measureIntegratedLufs(sig, SAMPLE_RATE);
      const { peakDb } = calcPeakRmsDb(sig);

      if (highlights.has(num)) {
        summary.push(`  #${String(num).padStart(2, "0")} ${baseId}_${lang}.wav | ${dur.toFixed(2)}s | ${finalLufs.toFixed(2)} LUFS | peak ${peakDb.toFixed(2)} dB | ${(stat.size / 1024).toFixed(1)} KB`);
      }
    }
  }

  console.log(`[MASTER] Exported 56 clips to ${OUT_DIR}`);
  console.log(`[MASTER] Min dur: ${minDur.toFixed(3)}s | Max dur: ${maxDur.toFixed(3)}s | Total size: ${(totalBytes / (1024 * 1024)).toFixed(2)} MB`);
  console.log("[MASTER] Key clips (targets: #01..#27 = -17.0 LUFS / -1.8 dB, #28 = -15.5 LUFS / -1.5 dB):");
  console.log(summary.join("\n"));
}

const cmd = process.argv[2] || "";
if (cmd === "split") {
  splitLanguage("ru");
  splitLanguage("en");
} else if (cmd === "master") {
  masterAll();
} else {
  console.error("Usage: node tools/dispatch_dsp.mjs <split|master>");
  process.exit(1);
}
