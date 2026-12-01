// RBXfun sound synthesis: every sound is generated from simple physical models (no samples, no free audio).
// Output: three sprite sheets (guns.wav, car.wav, world.wav) + sprites.json with each sound's region (seconds),
// so the game plays them with Sound.PlaybackRegion / LoopRegion (few uploads, Roblox audio quotas are tight).
// usage: node synth.mjs
import { writeFileSync, mkdirSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const SR = 44100;
const OUT = join(dirname(fileURLToPath(import.meta.url)), "out");
mkdirSync(OUT, { recursive: true });

// ---------------------------------------------------------------- deterministic randomness
let seed = 1234567;
const rnd = () => ((seed = (seed * 1664525 + 1013904223) >>> 0) / 4294967296);
const noise = () => rnd() * 2 - 1;
const reseed = (s) => { seed = s >>> 0; };

// ---------------------------------------------------------------- DSP primitives
const buf = (sec) => new Float32Array(Math.max(1, Math.round(sec * SR)));
function biquad(type, f, q = 0.707, gainDb = 0) {
  const w = 2 * Math.PI * Math.min(f, SR * 0.45) / SR, c = Math.cos(w), s = Math.sin(w), a = s / (2 * q), A = Math.pow(10, gainDb / 40);
  let b0, b1, b2, a0, a1, a2;
  if (type === "lp") { b0 = (1 - c) / 2; b1 = 1 - c; b2 = (1 - c) / 2; a0 = 1 + a; a1 = -2 * c; a2 = 1 - a; }
  else if (type === "hp") { b0 = (1 + c) / 2; b1 = -(1 + c); b2 = (1 + c) / 2; a0 = 1 + a; a1 = -2 * c; a2 = 1 - a; }
  else if (type === "bp") { b0 = a; b1 = 0; b2 = -a; a0 = 1 + a; a1 = -2 * c; a2 = 1 - a; }
  else { b0 = 1 + a * A; b1 = -2 * c; b2 = 1 - a * A; a0 = 1 + a / A; a1 = -2 * c; a2 = 1 - a / A; } // peak
  const k = { b0: b0 / a0, b1: b1 / a0, b2: b2 / a0, a1: a1 / a0, a2: a2 / a0, x1: 0, x2: 0, y1: 0, y2: 0 };
  return (x) => { const y = k.b0 * x + k.b1 * k.x1 + k.b2 * k.x2 - k.a1 * k.y1 - k.a2 * k.y2; k.x2 = k.x1; k.x1 = x; k.y2 = k.y1; k.y1 = y; return y; };
}
const filt = (x, ...fs) => { const y = new Float32Array(x.length); for (let i = 0; i < x.length; i++) { let v = x[i]; for (const f of fs) v = f(v); y[i] = v; } return y; };
const mix = (dst, src, at = 0, gain = 1) => { const o = Math.round(at * SR); for (let i = 0; i < src.length && o + i < dst.length; i++) if (o + i >= 0) dst[o + i] += src[i] * gain; return dst; };
const env = (x, fn) => { for (let i = 0; i < x.length; i++) x[i] *= fn(i / SR); return x; };
const peak = (x) => { let m = 1e-9; for (const v of x) m = Math.max(m, Math.abs(v)); return m; };
const norm = (x, to = 0.9) => { const m = peak(x); for (let i = 0; i < x.length; i++) x[i] *= to / m; return x; };
const sat = (x, drive) => { const n = Math.tanh(drive); for (let i = 0; i < x.length; i++) x[i] = Math.tanh(x[i] * drive) / n; return x; };
const noiseBuf = (sec) => { const b = buf(sec); for (let i = 0; i < b.length; i++) b[i] = noise(); return b; };
const expDecay = (t, tau) => Math.exp(-t / tau);
const atk = (t, a) => Math.min(1, t / a);

// small outdoor reverb: early slap off buildings + a diffuse tail
function reverb(x, { decay = 0.9, mixWet = 0.35, slap = 0.09, damp = 3500 } = {}) {
  const out = new Float32Array(x.length + Math.round(decay * 1.5 * SR));
  out.set(x);
  const combs = [1557, 1617, 1491, 1422].map((d) => ({ d, b: new Float32Array(d), i: 0, lp: 0 }));
  const g = Math.pow(0.001, (1557 / SR) / decay);
  const lpK = Math.exp(-2 * Math.PI * damp / SR);
  const aps = [225, 556].map((d) => ({ d, b: new Float32Array(d), i: 0 }));
  const wet = new Float32Array(out.length);
  for (let n = 0; n < out.length; n++) {
    const inp = n < x.length ? x[n] : 0;
    let s = 0;
    for (const c of combs) { const y = c.b[c.i]; c.lp = y * (1 - lpK) + c.lp * lpK; c.b[c.i] = inp + c.lp * g; c.i = (c.i + 1) % c.d; s += y; }
    for (const a of aps) { const y = a.b[a.i]; const v = -s * 0.5 + y; a.b[a.i] = s + y * 0.5; a.i = (a.i + 1) % a.d; s = v; }
    wet[n] = s * 0.25;
  }
  const sl = Math.round(slap * SR);
  for (let n = 0; n < out.length; n++) out[n] = out[n] * (1 - mixWet * 0.3) + wet[n] * mixWet + (n >= sl && n - sl < x.length ? x[n - sl] * 0.18 : 0);
  return out;
}

// ---------------------------------------------------------------- guns
function gunshot({ crack = 1, body = 90, bodyDecay = 0.06, mech = 1, tail = 1.1, brightness = 6000, power = 1, seedN = 1 }) {
  reseed(seedN * 7919);
  const len = 0.5;
  const x = buf(len);
  // supersonic crack / muzzle blast: a very short broadband burst with a sharp attack
  const c = env(noiseBuf(0.03), (t) => atk(t, 0.0004) * expDecay(t, 0.0045));
  mix(x, filt(c, biquad("hp", 700), biquad("lp", brightness)), 0, 1.4 * crack);
  // muzzle blast body: the low thump of expanding gas
  const b = buf(0.35);
  for (let i = 0; i < b.length; i++) { const t = i / SR; b[i] = Math.sin(2 * Math.PI * body * t * (1 - t * 1.2)) * atk(t, 0.0015) * expDecay(t, bodyDecay); }
  mix(x, b, 0.0006, 1.1 * power);
  const bn = env(noiseBuf(0.25), (t) => atk(t, 0.002) * expDecay(t, bodyDecay * 0.9));
  mix(x, filt(bn, biquad("lp", 900), biquad("hp", 60)), 0.0005, 0.9 * power);
  // action: bolt carrier and ejection, a few metallic ticks after the shot
  for (const [at, f, g] of [[0.018, 3200, 0.12], [0.032, 4600, 0.08], [0.05, 2400, 0.06]]) {
    const m = env(noiseBuf(0.02), (t) => expDecay(t, 0.003));
    mix(x, filt(m, biquad("bp", f, 6)), at, g * mech);
  }
  sat(x, 1.8);
  return norm(reverb(x, { decay: tail, mixWet: 0.4, slap: 0.11, damp: 2800 }), 0.95);
}
const click = (f = 3500, decay = 0.004, q = 5) => filt(env(noiseBuf(0.03), (t) => expDecay(t, decay)), biquad("bp", f, q));
function metalSeq(events, len) {
  const x = buf(len);
  for (const [at, f, g, d, q] of events) mix(x, click(f, d || 0.004, q || 5), at, g);
  return norm(reverb(x, { decay: 0.3, mixWet: 0.15, slap: 0.02, damp: 6000 }), 0.8);
}
const reloadRifle = () => metalSeq([[0.05, 1800, 0.6, 0.006], [0.07, 3600, 0.4], [0.55, 2200, 0.8, 0.008], [0.58, 4200, 0.5], [0.95, 2600, 0.7], [1.05, 3800, 0.9, 0.005], [1.1, 1500, 0.4, 0.01]], 1.4);
const reloadPistol = () => metalSeq([[0.04, 2400, 0.5], [0.4, 2000, 0.8, 0.007], [0.43, 4400, 0.4], [0.75, 3000, 0.9], [0.8, 5200, 0.5]], 1.0);
const dryFire = () => metalSeq([[0.0, 4200, 0.8, 0.003, 8]], 0.25);
// Weapon handling. Metal parts are modal: a few inharmonic damped partials (that ring is what reads as steel)
// plus a short contact transient; cloth / leather / nylon are shaped, filtered noise.
function metalHit(f0, { decay = 0.05, ratios = [1, 2.76, 5.40, 8.93], gains = [1, 0.55, 0.3, 0.16], click: ck = 0.6, bright = 6000, low = 0 } = {}) {
  const len = Math.min(0.6, decay * 7 + 0.02);
  const x = buf(len);
  for (let k = 0; k < ratios.length; k++) {
    const f = f0 * ratios[k], d = decay / (1 + k * 0.6), ph = rnd() * 6.283;
    for (let i = 0; i < x.length; i++) { const t = i / SR; x[i] += Math.sin(2 * Math.PI * f * t + ph) * gains[k] * expDecay(t, d) * atk(t, 0.0004); }
  }
  mix(x, filt(env(noiseBuf(0.012), (t) => expDecay(t, 0.0018)), biquad("hp", 1500), biquad("lp", bright)), 0, ck);
  if (low > 0) { for (let i = 0; i < x.length; i++) { const t = i / SR; x[i] += Math.sin(2 * Math.PI * 140 * t) * low * expDecay(t, 0.02) * atk(t, 0.001); } }
  return x;
}
function rustle(len, { f = 1800, q = 0.7, a = 0.03, d = 0.08, grain = 0.5 } = {}) {
  const x = env(noiseBuf(len), (t) => atk(t, a) * expDecay(Math.max(0, t - a), d) * (1 - grain + grain * (0.5 + 0.5 * Math.sin(t * 260 + Math.sin(t * 37) * 3))));
  return filt(x, biquad("bp", f, q), biquad("lp", 6500));
}
const equipRifle = () => {
  reseed(4242);
  const x = buf(0.85);
  mix(x, rustle(0.22, { f: 1400, q: 0.6, a: 0.04, d: 0.07 }), 0, 0.45);                                   // sling / cloth as it comes up
  mix(x, metalHit(780, { decay: 0.045, click: 0.5, low: 0.5 }), 0.13, 0.75);                                 // receiver knocks into the hands
  mix(x, metalHit(2350, { decay: 0.022, ratios: [1, 1.93, 3.1], gains: [1, 0.5, 0.25], click: 0.9 }), 0.36, 0.7); // charging handle back
  mix(x, metalHit(1650, { decay: 0.035, click: 1.0, low: 0.8 }), 0.47, 1.0);                                 // bolt slams home
  mix(x, metalHit(3900, { decay: 0.012, ratios: [1, 1.6], gains: [1, 0.4], click: 0.4 }), 0.50, 0.35);       // handle seats
  return norm(reverb(x, { decay: 0.25, mixWet: 0.12, slap: 0.015, damp: 6500 }), 0.85);
};
const equipPistol = () => {
  reseed(5151);
  const x = buf(0.7);
  const leather = rustle(0.16, { f: 2600, q: 0.9, a: 0.05, d: 0.05, grain: 0.3 });                           // drawn from the holster
  mix(x, filt(leather, biquad("peak", 900, 1, 4)), 0, 0.5);
  mix(x, metalHit(1100, { decay: 0.03, click: 0.4, low: 0.3 }), 0.14, 0.45);                                 // grip settles in the hand
  mix(x, metalHit(2800, { decay: 0.018, ratios: [1, 2.2, 3.7], gains: [1, 0.45, 0.2], click: 0.9 }), 0.30, 0.75); // slide back
  mix(x, metalHit(2050, { decay: 0.026, click: 1.0, low: 0.5 }), 0.39, 1.0);                                 // slide snaps forward
  return norm(reverb(x, { decay: 0.22, mixWet: 0.1, slap: 0.012, damp: 6500 }), 0.8);
};
const equipItem = () => {
  reseed(6161);
  const x = buf(0.6);
  mix(x, rustle(0.30, { f: 2200, q: 0.8, a: 0.06, d: 0.09, grain: 0.7 }), 0, 0.6);                           // nylon pouch
  mix(x, rustle(0.14, { f: 3400, q: 1.2, a: 0.02, d: 0.04, grain: 0.4 }), 0.22, 0.35);                       // packet crinkle
  return norm(x, 0.55);
};
// ---- v3 loading foley (2026-10-17): noise-driven, transient-first. Real gun handling is broadband: friction, then a hard
// impact whose short metallic ring comes from resonators excited by the hit (not from sine tones).
function resonBank(x, freqs, q, gains) {
  const out = new Float32Array(x.length);
  freqs.forEach((f, k) => { const y = filt(x, biquad("bp", f, q)); for (let i = 0; i < x.length; i++) out[i] += y[i] * (gains ? gains[k] : 1); });
  return out;
}
// a hard hit: 1 ms click + resonated noise burst + optional low body thump for weight
function hit({ freqs = [1800, 3100, 4700], q = 9, decay = 0.006, thump = 0, thumpF = 120, bright = 1, len = 0.18 } = {}) {
  const x = buf(len);
  const burst = env(noiseBuf(len), (t) => atk(t, 0.0002) * expDecay(t, decay));
  mix(x, resonBank(burst, freqs, q, [1, 0.8, 0.55]), 0, 2.2);
  mix(x, filt(env(noiseBuf(0.004), (t) => expDecay(t, 0.0007)), biquad("hp", 2500)), 0, 0.9 * bright);
  if (thump > 0) {
    const th = buf(0.08);
    for (let i = 0; i < th.length; i++) { const t = i / SR; th[i] = Math.sin(2 * Math.PI * thumpF * t * (1 - t * 3)) * atk(t, 0.0008) * expDecay(t, 0.018); }
    mix(x, th, 0, thump);
    mix(x, filt(env(noiseBuf(0.05), (t) => expDecay(t, 0.01)), biquad("lp", 700)), 0, thump * 0.6);
  }
  return x;
}
// metal-on-metal slide: friction noise through a sweeping band, sprinkled with tiny ticks (the grain of the scrape)
function scrape(len, f0, f1, { q = 1.6, ticks = 220, level = 1 } = {}) {
  const x = buf(len);
  const n = noiseBuf(len);
  let k = null, lastF = -1;
  for (let i = 0; i < x.length; i++) {
    const t = i / x.length;
    const f = f0 + (f1 - f0) * t;
    if (Math.abs(f - lastF) > 25) { const nk = biquad("bp", f, q); k = nk; lastF = f; }
    x[i] = k(n[i]) * Math.sin(Math.PI * Math.min(1, t * 1.15)) ** 0.7 * level;
  }
  const nt = Math.round(ticks * len);
  for (let j = 0; j < nt; j++) mix(x, click(2500 + rnd() * 3500, 0.0006, 6), rnd() * len * 0.95, 0.18 * level);
  return x;
}
const equipRifleV3 = () => {
  reseed(9091);
  const x = buf(1.05);
  mix(x, filt(env(noiseBuf(0.18), (t) => atk(t, 0.03) * expDecay(Math.max(0, t - 0.03), 0.05)), biquad("bp", 900, 0.7)), 0.0, 0.25); // sling / cloth shift
  mix(x, scrape(0.085, 1200, 2600, { q: 1.4, ticks: 160, level: 0.55 }), 0.06);                         // magazine slides into the well
  mix(x, hit({ freqs: [1350, 2400, 3900], q: 7, decay: 0.008, thump: 0.9, thumpF: 105 }), 0.145, 1.0); // mag seats: CLACK
  mix(x, hit({ freqs: [2900, 4600], q: 10, decay: 0.003, bright: 0.6 }), 0.16, 0.35);                  // catch snaps
  mix(x, scrape(0.07, 1800, 3600, { q: 2.2, ticks: 300, level: 0.7 }), 0.5);                            // charging handle pulled back
  mix(x, hit({ freqs: [2600, 4100, 6200], q: 11, decay: 0.004, bright: 0.8 }), 0.57, 0.6);              // hits the stop: chk
  mix(x, scrape(0.03, 3200, 2000, { q: 2.0, ticks: 300, level: 0.6 }), 0.63);                           // released, bolt runs forward
  mix(x, hit({ freqs: [1700, 2900, 4400], q: 8, decay: 0.009, thump: 1.1, thumpF: 130 }), 0.655, 1.25); // bolt slams home: CHUNK
  mix(x, hit({ freqs: [3300, 5200], q: 12, decay: 0.003 }), 0.705, 0.25);                                // handle latches
  mix(x, hit({ freqs: [2200, 3700], q: 10, decay: 0.0035 }), 0.74, 0.12);                                // small rattle
  sat(x, 1.4);
  return norm(reverb(x, { decay: 0.32, mixWet: 0.14, slap: 0.018, damp: 6000 }), 0.9);
};
const equipPistolV3 = () => {
  reseed(9192);
  const x = buf(0.85);
  mix(x, scrape(0.06, 1500, 3000, { q: 1.6, ticks: 180, level: 0.5 }), 0.02);                           // magazine slides up the grip
  mix(x, hit({ freqs: [1600, 2800, 4300], q: 8, decay: 0.006, thump: 0.6, thumpF: 140 }), 0.085, 0.95); // mag seats: clack
  mix(x, scrape(0.065, 2000, 3800, { q: 2.4, ticks: 320, level: 0.65 }), 0.38);                         // slide racked back
  mix(x, hit({ freqs: [3000, 4700], q: 11, decay: 0.003, bright: 0.7 }), 0.445, 0.45);                  // slide stop
  mix(x, scrape(0.022, 3600, 2400, { q: 2.0, ticks: 300, level: 0.5 }), 0.47);
  mix(x, hit({ freqs: [2100, 3400, 5100], q: 9, decay: 0.006, thump: 0.8, thumpF: 160 }), 0.492, 1.15); // slide snaps forward: CHK
  sat(x, 1.35);
  return norm(reverb(x, { decay: 0.28, mixWet: 0.12, slap: 0.015, damp: 6200 }), 0.88);
};
const equip = equipRifleV3;
function bandageRip() {
  const x = buf(1.2);
  for (let k = 0; k < 3; k++) {
    const r = env(noiseBuf(0.25), (t) => atk(t, 0.01) * (0.6 + 0.4 * Math.sin(t * 900)) * expDecay(t, 0.09));
    mix(x, filt(r, biquad("hp", 1500), biquad("lp", 7000)), 0.1 + k * 0.33, 0.8);
  }
  return norm(x, 0.7);
}
function zipper() {
  const x = buf(0.9);
  for (let i = 0; i < 40; i++) mix(x, click(3000 + rnd() * 1500, 0.002, 4), 0.05 + i * 0.018 + rnd() * 0.004, 0.5);
  return norm(x, 0.6);
}

// ---------------------------------------------------------------- V12 engine
// One seamless loop at a fixed rpm. Firing pulses (12 per 720 degrees) excite exhaust resonances; each cylinder
// has its own fixed timing/strength offset so the pattern repeats exactly every crank cycle (seamless loop).
function engineLoop(rpm, load) {
  reseed(Math.round(rpm * 10 + load * 7));
  const fCycle = rpm / 120;                         // four-stroke cycle frequency
  const cycles = Math.max(4, Math.round(1.6 * fCycle));
  const loopLen = cycles / fCycle;
  const total = loopLen * 2;                        // render two loops, keep the second (filters at steady state)
  const n = Math.round(total * SR);
  const exc = new Float32Array(n);
  const cyl = Array.from({ length: 12 }, () => ({ dt: (rnd() - 0.5) * 0.03, a: 0.82 + rnd() * 0.36 }));
  const fir = Array.from({ length: 12 }, (_, j) => j);
  const N = cycles * 2;
  for (let c = 0; c < N; c++) {
    for (let j = 0; j < 12; j++) {
      const t = (c + (j + cyl[j].dt) / 12) / fCycle;
      const i = Math.round(t * SR);
      if (i < n) exc[i] += cyl[fir[j]].a * (load > 0.5 ? 1 : 0.45);
    }
  }
  // pulse shape: each firing is a short asymmetric pressure blip, not a click
  const pulse = new Float32Array(Math.round(0.006 * SR));
  for (let i = 0; i < pulse.length; i++) { const t = i / SR; pulse[i] = Math.exp(-t / 0.0011) * Math.sin(Math.PI * Math.min(1, t / 0.0009)); }
  const p = new Float32Array(n);
  for (let i = 0; i < n; i++) if (exc[i]) for (let k = 0; k < pulse.length && i + k < n; k++) p[i + k] += exc[i] * pulse[k];
  // exhaust: resonant pipes and the muffler body; brighter and harder with rpm
  const h = rpm / 8500;
  const ex = filt(p,
    biquad("peak", 110, 1.2, 9), biquad("peak", 330 + 120 * h, 1.8, 7), biquad("peak", 800 + 500 * h, 2.2, 6 * load),
    biquad("peak", 2100 + 900 * h, 3, 4 * load), biquad("lp", 3500 + 6000 * h * load), biquad("hp", 35));
  // the V12 howl: the firing frequency and its harmonics, phase-locked to the crank
  const ff = rpm / 60 * 6;
  const tone = new Float32Array(n);
  for (let i = 0; i < n; i++) {
    const t = i / SR;
    tone[i] = Math.sin(2 * Math.PI * ff * t) * 0.6 + Math.sin(2 * Math.PI * ff * 2 * t) * 0.35 * h + Math.sin(2 * Math.PI * ff * 0.5 * t) * 0.25
      + Math.sin(2 * Math.PI * ff * 1.5 * t) * 0.15 * h + Math.sin(2 * Math.PI * fCycle * t) * 0.12;
  }
  // intake and valvetrain: firing-gated hiss
  const gate = filt(exc.map(Math.abs), biquad("lp", 60));
  const hiss = new Float32Array(n);
  for (let i = 0; i < n; i++) hiss[i] = noise() * (0.2 + gate[i] * 4);
  const intake = filt(hiss, biquad("bp", 900 + 1600 * h, 0.9), biquad("hp", 300));
  const x = new Float32Array(n);
  for (let i = 0; i < n; i++) x[i] = ex[i] * 2.2 + tone[i] * (0.35 + 0.35 * load) * 0.6 + intake[i] * (0.08 + 0.25 * load * h);
  // off-throttle: overrun pops and burble
  if (load < 0.5) {
    for (let k = 0; k < Math.round(loopLen * (2 + 10 * h)); k++) {
      const at = loopLen * (0.08 + rnd() * 0.84) + loopLen;
      mix(x, filt(env(noiseBuf(0.03), (t) => atk(t, 0.0005) * expDecay(t, 0.006)), biquad("bp", 600 + rnd() * 900, 1.2)), at, 0.8 * h);
    }
  }
  sat(x, 1.4 + 1.6 * load);
  const out = x.slice(Math.round(loopLen * SR), Math.round(loopLen * 2 * SR));
  return norm(out, load > 0.5 ? 0.9 : 0.55);
}
function starter() {
  const x = buf(1.6);
  for (let i = 0; i < x.length; i++) {
    const t = i / SR, f = 13 + t * 6;
    x[i] = (Math.sin(2 * Math.PI * 140 * t) * 0.3 + noise() * 0.15) * (0.6 + 0.4 * Math.sin(2 * Math.PI * f * t)) * Math.min(1, t / 0.05) * (t < 1.4 ? 1 : expDecay(t - 1.4, 0.05));
  }
  return norm(filt(x, biquad("bp", 300, 0.7), biquad("lp", 2500)), 0.7);
}
function horn() {
  const x = buf(1.2);
  for (let i = 0; i < x.length; i++) {
    const t = i / SR;
    let v = 0;
    for (const f of [415, 520]) for (let k = 1; k < 8; k++) v += Math.sin(2 * Math.PI * f * k * t) / k ** 1.1;
    x[i] = v * atk(t, 0.02) * (t < 1.05 ? 1 : expDecay(t - 1.05, 0.03));
  }
  return norm(filt(sat(x, 2.5), biquad("peak", 1800, 1, 5), biquad("lp", 5000)), 0.8);
}
const shift = () => metalSeq([[0.0, 1400, 0.7, 0.01], [0.05, 2600, 0.4, 0.006]], 0.3);
function skid() {
  const x = buf(2.0);
  for (let i = 0; i < x.length; i++) { const t = i / SR; x[i] = noise() * (0.7 + 0.3 * Math.sin(2 * Math.PI * 23 * t)); }
  return norm(filt(x, biquad("bp", 950, 4), biquad("peak", 1900, 3, 6)), 0.7);
}

// ---------------------------------------------------------------- fuel pump (1930s)
function pumpMotor() {
  const sec = 2.0, x = buf(sec);
  for (let i = 0; i < x.length; i++) { const t = i / SR; x[i] = Math.sin(2 * Math.PI * 60 * t) * 0.5 + Math.sin(2 * Math.PI * 120 * t) * 0.3 + Math.sin(2 * Math.PI * 180 * t) * 0.12 + noise() * 0.06; }
  const flow = filt(noiseBuf(sec), biquad("bp", 500, 0.6));
  for (let i = 0; i < x.length; i++) x[i] += flow[i] * (0.25 + 0.1 * Math.sin(2 * Math.PI * 3 * i / SR));
  return norm(filt(x, biquad("lp", 3000)), 0.6);
}
function bell() {
  const x = buf(1.5);
  for (let i = 0; i < x.length; i++) { const t = i / SR; x[i] = (Math.sin(2 * Math.PI * 1720 * t) + 0.5 * Math.sin(2 * Math.PI * 4310 * t) * expDecay(t, 0.2) + 0.3 * Math.sin(2 * Math.PI * 2650 * t)) * atk(t, 0.002) * expDecay(t, 0.45); }
  return norm(x, 0.6);
}
const clunk = (f = 900) => metalSeq([[0.0, f, 1.0, 0.012, 2], [0.01, f * 2.7, 0.4, 0.006, 4]], 0.5);
const shutoff = () => metalSeq([[0.0, 2600, 0.9, 0.005, 6], [0.06, 1300, 0.5, 0.01, 3]], 0.4);

// ---------------------------------------------------------------- casino / luxury / modern pump
// card slide: a short felt swish (band-passed noise with a quick swell), card flip: a crisp snap with a papery tail
function cardSlide() {
  const x = env(noiseBuf(0.22), (t) => atk(t, 0.02) * expDecay(t, 0.06));
  return norm(filt(x, biquad("bp", 2600, 0.9), biquad("hp", 700)), 0.5);
}
function cardFlip() {
  const snap = env(noiseBuf(0.12), (t) => atk(t, 0.001) * expDecay(t, 0.012));
  const paper = env(noiseBuf(0.12), (t) => expDecay(t, 0.035));
  const x = filt(snap, biquad("bp", 4200, 2.5));
  mix(x, filt(paper, biquad("bp", 1800, 1.2)), 0, 0.35);
  return norm(x, 0.55);
}
// clay chips: two short resonant clacks (ceramic ring around 3-5 kHz)
function chipClack() {
  const x = buf(0.18);
  mix(x, hit({ freqs: [3300, 4700, 6900], q: 14, decay: 0.01, len: 0.12 }), 0, 1);
  mix(x, hit({ freqs: [3600, 5100, 7300], q: 14, decay: 0.008, len: 0.1 }), 0.035, 0.6);
  return norm(x, 0.55);
}
function chipStack() {
  const x = buf(0.45);
  for (let k = 0; k < 5; k++) mix(x, hit({ freqs: [3200 + k * 90, 4600 + k * 70, 6800], q: 13, decay: 0.008, len: 0.1 }), k * 0.06 + rnd() * 0.01, 0.9 - k * 0.1);
  return norm(x, 0.5);
}
// reel spin: a soft mechanical ratchet over a low hum (loops), reel stop: a damped thunk
function reelSpin() {
  const sec = 1.2, x = buf(sec);
  for (let i = 0; i < x.length; i++) { const t = i / SR; x[i] = Math.sin(2 * Math.PI * 110 * t) * 0.08 + noise() * 0.02; }
  for (let t = 0; t < sec; t += 1 / 24) mix(x, filt(env(noiseBuf(0.02), (u) => expDecay(u, 0.003)), biquad("bp", 2200, 4)), t, 0.35);
  return norm(filt(x, biquad("lp", 5000)), 0.4);
}
function reelStop() {
  const x = buf(0.3);
  for (let i = 0; i < x.length; i++) { const t = i / SR; x[i] = Math.sin(2 * Math.PI * 140 * t) * atk(t, 0.002) * expDecay(t, 0.05); }
  mix(x, filt(env(noiseBuf(0.05), (u) => expDecay(u, 0.006)), biquad("bp", 1500, 2)), 0, 0.6);
  return norm(x, 0.6);
}
// win: three soft bell partials rising (a gentle chime, not an arcade fanfare)
function winChime() {
  const x = buf(1.6);
  [[880, 0], [1108.7, 0.12], [1318.5, 0.24]].forEach(([f, at]) => {
    const n = buf(1.3);
    for (let i = 0; i < n.length; i++) { const t = i / SR; n[i] = (Math.sin(2 * Math.PI * f * t) + 0.35 * Math.sin(2 * Math.PI * f * 2.76 * t) * expDecay(t, 0.15)) * atk(t, 0.003) * expDecay(t, 0.5); }
    mix(x, n, at, 0.5);
  });
  return norm(reverb(x, { decay: 1.2, mixWet: 0.3 }), 0.5);
}
const glintChime = () => {
  const x = buf(1.0);
  [[1760, 0], [2349, 0.07]].forEach(([f, at]) => {
    const n = buf(0.9);
    for (let i = 0; i < n.length; i++) { const t = i / SR; n[i] = Math.sin(2 * Math.PI * f * t) * atk(t, 0.002) * expDecay(t, 0.28); }
    mix(x, n, at, 0.5);
  });
  return norm(reverb(x, { decay: 1.0, mixWet: 0.35 }), 0.4);
};
// roulette ball: a rolling rumble with a slow wobble (loops), and the drop: bounces that tick faster and quieter
function ballRoll() {
  const sec = 2.0, x = filt(noiseBuf(sec), biquad("bp", 900, 0.8), biquad("lp", 2500));
  for (let i = 0; i < x.length; i++) x[i] *= 0.6 + 0.4 * Math.sin(2 * Math.PI * 4 * i / SR);
  return norm(x, 0.35);
}
function ballDrop() {
  const x = buf(1.3);
  let t = 0, gap = 0.16, g = 1;
  for (let k = 0; k < 9; k++) { mix(x, hit({ freqs: [2600, 4100, 5900], q: 10, decay: 0.006, len: 0.08 }), t, g); t += gap; gap *= 0.72; g *= 0.78; }
  return norm(x, 0.55);
}
// modern dispenser: a smooth electric pump with liquid flow (loops)
function fuelFlow() {
  const sec = 2.0, x = buf(sec);
  for (let i = 0; i < x.length; i++) { const t = i / SR; x[i] = Math.sin(2 * Math.PI * 233 * t) * 0.12 + Math.sin(2 * Math.PI * 466 * t) * 0.04; }
  const flow = filt(noiseBuf(sec), biquad("bp", 650, 0.7));
  for (let i = 0; i < x.length; i++) x[i] += flow[i] * (0.5 + 0.08 * Math.sin(2 * Math.PI * 5 * i / SR));
  return norm(filt(x, biquad("lp", 2600)), 0.45);
}
// hose snap: a sharp rubber pop + spray hiss
function hoseSnap() {
  const x = buf(0.9);
  mix(x, filt(env(noiseBuf(0.08), (t) => atk(t, 0.0005) * expDecay(t, 0.01)), biquad("bp", 1200, 1.5)), 0, 1);
  mix(x, filt(env(noiseBuf(0.8), (t) => atk(t, 0.01) * expDecay(t, 0.25)), biquad("hp", 2500)), 0.02, 0.3);
  return norm(x, 0.7);
}


// ---------------------------------------------------------------- vehicle damage / explosions
// bullet into sheet steel: a hard tick, a short ringing panel and a dull thud
function bulletMetal(v) {
  reseed(700 + v);
  const x = buf(0.45);
  mix(x, filt(env(noiseBuf(0.02), (t) => expDecay(t, 0.0015)), biquad("hp", 2500)), 0, 0.9);
  const f0 = [1150, 1380, 980][v % 3];
  mix(x, metalHit(f0, { decay: 0.045, ratios: [1, 2.32, 3.91, 6.1], gains: [1, 0.6, 0.35, 0.2], click: 0.3, bright: 5500 }), 0.001, 0.55);
  const thud = buf(0.12);
  for (let i = 0; i < thud.length; i++) { const t = i / SR; thud[i] = Math.sin(2 * Math.PI * (160 - 300 * t) * t) * expDecay(t, 0.025); }
  mix(x, thud, 0, 0.6);
  return norm(reverb(x, { decay: 0.35, mixWet: 0.18 }), 0.8);
}
// bullet through safety glass: crack + a few crumbs
function bulletGlass() {
  reseed(733);
  const x = buf(0.6);
  mix(x, filt(env(noiseBuf(0.03), (t) => expDecay(t, 0.002)), biquad("hp", 3000)), 0, 1);
  for (let k = 0; k < 9; k++) {
    const f = 4500 + rnd() * 5000;
    mix(x, filt(env(noiseBuf(0.02), (t) => expDecay(t, 0.004)), biquad("bp", f, 12)), 0.03 + rnd() * 0.35, 0.25 + rnd() * 0.25);
  }
  return norm(x, 0.7);
}
function glassShatter() {
  reseed(744);
  const x = buf(1.6);
  mix(x, filt(env(noiseBuf(0.08), (t) => expDecay(t, 0.02)), biquad("hp", 1800)), 0, 1);
  for (let k = 0; k < 60; k++) {
    const f = 3000 + rnd() * 7000;
    mix(x, filt(env(noiseBuf(0.03), (t) => expDecay(t, 0.003 + rnd() * 0.004)), biquad("bp", f, 14)), 0.02 + Math.pow(rnd(), 1.6) * 1.3, 0.2 + rnd() * 0.3);
  }
  return norm(x, 0.75);
}
// tyre blow-out: a deep bang, then the air rushing out
function tyrePop() {
  reseed(755);
  const x = buf(1.8);
  const bang = buf(0.25);
  for (let i = 0; i < bang.length; i++) { const t = i / SR; bang[i] = Math.sin(2 * Math.PI * (95 - 120 * t) * t) * expDecay(t, 0.06); }
  mix(x, bang, 0, 1);
  mix(x, filt(env(noiseBuf(0.06), (t) => expDecay(t, 0.008)), biquad("bp", 900, 0.8)), 0, 0.9);
  mix(x, filt(env(noiseBuf(1.6), (t) => atk(t, 0.01) * expDecay(t, 0.35)), biquad("hp", 1500), biquad("lp", 7000)), 0.01, 0.45);
  return norm(reverb(sat(x, 1.6), { decay: 0.8, mixWet: 0.3 }), 0.9);
}
// a rim grinding on tarmac (loop)
function rimScrape() {
  reseed(766);
  const sec = 1.5, x = filt(noiseBuf(sec), biquad("bp", 2400, 1.2));
  for (let i = 0; i < x.length; i++) x[i] *= 0.55 + 0.45 * Math.abs(Math.sin(2 * Math.PI * 37 * i / SR + Math.sin(i / SR * 7)));
  mix(x, filt(noiseBuf(sec), biquad("bp", 5200, 4)), 0, 0.25);
  return norm(x, 0.55);
}
// car explosion: fuel whoomp, sharp crack, low rumble, debris rattle and a long outdoor tail
function explosion() {
  reseed(777);
  const x = buf(4.5);
  const boom = buf(2.5);
  for (let i = 0; i < boom.length; i++) { const t = i / SR; boom[i] = Math.sin(2 * Math.PI * (55 - 30 * Math.min(t, 1)) * t) * atk(t, 0.004) * expDecay(t, 0.55); }
  mix(x, boom, 0, 1.2);
  mix(x, filt(env(noiseBuf(2.5), (t) => atk(t, 0.003) * expDecay(t, 0.45)), biquad("lp", 420)), 0, 1.1);
  mix(x, filt(env(noiseBuf(0.15), (t) => expDecay(t, 0.02)), biquad("hp", 1200)), 0, 0.8);
  mix(x, filt(env(noiseBuf(1.2), (t) => atk(t, 0.05) * expDecay(t, 0.3)), biquad("bp", 800, 0.6)), 0.02, 0.6);    // fireball whoosh
  for (let k = 0; k < 40; k++) {                       // debris and glass raining down
    const at = 0.25 + Math.pow(rnd(), 0.7) * 2.2;
    const f = 1500 + rnd() * 6000;
    mix(x, filt(env(noiseBuf(0.03), (t) => expDecay(t, 0.004)), biquad("bp", f, 8)), at, 0.12 + rnd() * 0.15);
  }
  return norm(reverb(sat(x, 2.2), { decay: 2.4, mixWet: 0.45, slap: 0.18, damp: 2200 }), 0.95);
}
// burning car (loop): roar + crackle
function fireLoop() {
  reseed(788);
  const sec = 3.0, x = filt(noiseBuf(sec), biquad("lp", 380));
  for (let i = 0; i < x.length; i++) x[i] *= 0.7 + 0.3 * Math.sin(2 * Math.PI * 0.7 * i / SR) * Math.sin(2 * Math.PI * 1.9 * i / SR);
  for (let k = 0; k < 90; k++) {
    const f = 1200 + rnd() * 4000;
    mix(x, filt(env(noiseBuf(0.015), (t) => expDecay(t, 0.002)), biquad("bp", f, 6)), rnd() * (sec - 0.05), 0.4 + rnd() * 0.6);
  }
  return norm(x, 0.6);
}

// ---------------------------------------------------------------- sprite sheets
function sheet(name, items) {
  const gap = 0.25;
  let len = 0;
  for (const it of items) len += it.data.length / SR + gap;
  const out = buf(len + 0.1);
  const regions = {};
  let t = 0.05;
  for (const it of items) {
    mix(out, it.data, t);
    regions[it.id] = { start: +t.toFixed(4), stop: +(t + it.data.length / SR).toFixed(4), loop: !!it.loop, rpm: it.rpm, load: it.load };
    t += it.data.length / SR + gap;
  }
  writeWav(join(OUT, name + ".wav"), out);
  return { file: name + ".wav", length: +len.toFixed(3), regions };
}
function writeWav(path, x) {
  const n = x.length, b = Buffer.alloc(44 + n * 2);
  b.write("RIFF", 0); b.writeUInt32LE(36 + n * 2, 4); b.write("WAVE", 8); b.write("fmt ", 12); b.writeUInt32LE(16, 16);
  b.writeUInt16LE(1, 20); b.writeUInt16LE(1, 22); b.writeUInt32LE(SR, 24); b.writeUInt32LE(SR * 2, 28); b.writeUInt16LE(2, 32); b.writeUInt16LE(16, 34);
  b.write("data", 36); b.writeUInt32LE(n * 2, 40);
  for (let i = 0; i < n; i++) b.writeInt16LE(Math.max(-32767, Math.min(32767, Math.round(x[i] * 32767))), 44 + i * 2);
  writeFileSync(path, b);
}

const manifest = {};
manifest.guns = sheet("guns", [
  { id: "glock17", data: gunshot({ crack: 0.9, body: 140, bodyDecay: 0.035, mech: 0.8, tail: 0.8, brightness: 7000, power: 0.75, seedN: 1 }) },
  { id: "mp5", data: gunshot({ crack: 0.8, body: 120, bodyDecay: 0.04, mech: 1.2, tail: 0.7, brightness: 5500, power: 0.7, seedN: 2 }) },
  { id: "akm", data: gunshot({ crack: 1.2, body: 85, bodyDecay: 0.07, mech: 1.0, tail: 1.3, brightness: 5200, power: 1.1, seedN: 3 }) },
  { id: "m4a1", data: gunshot({ crack: 1.3, body: 95, bodyDecay: 0.06, mech: 0.9, tail: 1.2, brightness: 7200, power: 1.0, seedN: 4 }) },
  { id: "m60", data: gunshot({ crack: 1.4, body: 70, bodyDecay: 0.09, mech: 1.3, tail: 1.6, brightness: 4800, power: 1.3, seedN: 5 }) },
  { id: "reload_rifle", data: reloadRifle() },
  { id: "reload_pistol", data: reloadPistol() },
  { id: "dry", data: dryFire() },
  { id: "equip", data: equip() },
  { id: "bandage", data: bandageRip() },
  { id: "medkit", data: zipper() },
  { id: "equip_rifle", data: equipRifleV3() },
  { id: "equip_pistol", data: equipPistolV3() },
  { id: "equip_item", data: equipItem() },
]);
const engineItems = [];
for (const rpm of [1000, 2000, 3000, 4500, 6000, 7500, 8500]) {
  engineItems.push({ id: `on_${rpm}`, data: engineLoop(rpm, 1), loop: true, rpm, load: 1 });
  engineItems.push({ id: `off_${rpm}`, data: engineLoop(rpm, 0.2), loop: true, rpm, load: 0 });
}
manifest.car = sheet("car", [...engineItems,
  { id: "starter", data: starter() }, { id: "horn", data: horn() }, { id: "shift", data: shift() }, { id: "skid", data: skid(), loop: true }]);
manifest.world = sheet("world", [
  { id: "pump_motor", data: pumpMotor(), loop: true }, { id: "pump_bell", data: bell() },
  { id: "nozzle_take", data: clunk(800) }, { id: "nozzle_hang", data: clunk(650) }, { id: "nozzle_insert", data: clunk(1100) }, { id: "shutoff", data: shutoff() }]);
manifest.casino = sheet("casino", [
  { id: "card_slide", data: cardSlide() }, { id: "card_flip", data: cardFlip() }, { id: "chip", data: chipClack() }, { id: "chip_stack", data: chipStack() },
  { id: "reel_spin", data: reelSpin(), loop: true }, { id: "reel_stop", data: reelStop() }, { id: "win", data: winChime() }, { id: "glint", data: glintChime() },
  { id: "ball_roll", data: ballRoll(), loop: true }, { id: "ball_drop", data: ballDrop() }, { id: "fuel_flow", data: fuelFlow(), loop: true }, { id: "hose_snap", data: hoseSnap() }]);
manifest.damage = sheet("damage", [
  { id: "bullet_metal1", data: bulletMetal(0) }, { id: "bullet_metal2", data: bulletMetal(1) }, { id: "bullet_metal3", data: bulletMetal(2) },
  { id: "bullet_glass", data: bulletGlass() }, { id: "glass_shatter", data: glassShatter() }, { id: "tyre_pop", data: tyrePop() },
  { id: "rim_scrape", data: rimScrape(), loop: true }, { id: "explosion", data: explosion() }, { id: "fire_loop", data: fireLoop(), loop: true }]);
writeFileSync(join(OUT, "sprites.json"), JSON.stringify(manifest, null, 2));
console.log(JSON.stringify(Object.fromEntries(Object.entries(manifest).map(([k, v]) => [k, v.length + " s, " + Object.keys(v.regions).length + " sounds"]))));
