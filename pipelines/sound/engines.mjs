// RBXfun engine sound synthesis v2: one sheet per engine type (inline-4, turbo inline-6, V12) + a car-fx sheet.
// Model: per-cylinder combustion pulses (cycle-to-cycle variation, so no machine-gun repetition) -> exhaust
// manifold + tailpipe waveguides (feedback combs tuned to pipe lengths) -> muffler; plus intake roar and valvetrain.
// Loops are rendered long, then crossfaded end-into-start so they repeat without a seam.
// usage: node engines.mjs  -> out/car_i4.wav, out/car_i6t.wav, out/car_v12.wav, out/carfx.wav, out/engines.json
import { writeFileSync, mkdirSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const SR = 44100;
const OUT = join(dirname(fileURLToPath(import.meta.url)), "out");
mkdirSync(OUT, { recursive: true });

let seed = 99;
const rnd = () => ((seed = (seed * 1664525 + 1013904223) >>> 0) / 4294967296);
const gauss = () => { let s = 0; for (let i = 0; i < 6; i++) s += rnd(); return (s - 3) / 1.0; };
const noise = () => rnd() * 2 - 1;

function biquad(type, f, q = 0.707, gainDb = 0) {
  const w = 2 * Math.PI * Math.min(f, SR * 0.45) / SR, c = Math.cos(w), s = Math.sin(w), a = s / (2 * q), A = Math.pow(10, gainDb / 40);
  let b0, b1, b2, a0, a1, a2;
  if (type === "lp") { b0 = (1 - c) / 2; b1 = 1 - c; b2 = (1 - c) / 2; a0 = 1 + a; a1 = -2 * c; a2 = 1 - a; }
  else if (type === "hp") { b0 = (1 + c) / 2; b1 = -(1 + c); b2 = (1 + c) / 2; a0 = 1 + a; a1 = -2 * c; a2 = 1 - a; }
  else if (type === "bp") { b0 = a; b1 = 0; b2 = -a; a0 = 1 + a; a1 = -2 * c; a2 = 1 - a; }
  else { b0 = 1 + a * A; b1 = -2 * c; b2 = 1 - a * A; a0 = 1 + a / A; a1 = -2 * c; a2 = 1 - a / A; }
  const k = { b0: b0 / a0, b1: b1 / a0, b2: b2 / a0, a1: a1 / a0, a2: a2 / a0, x1: 0, x2: 0, y1: 0, y2: 0 };
  return (x) => { const y = k.b0 * x + k.b1 * k.x1 + k.b2 * k.x2 - k.a1 * k.y1 - k.a2 * k.y2; k.x2 = k.x1; k.x1 = x; k.y2 = k.y1; k.y1 = y; return y; };
}
// feedback comb with a damping lowpass in the loop = a resonant pipe
function pipe(lengthM, feedback, damp) {
  const D = Math.max(2, Math.round((2 * lengthM / 343) * SR));
  const buf = new Float32Array(D); let i = 0, lp = 0;
  const k = Math.exp(-2 * Math.PI * damp / SR);
  return (x) => { const y = buf[i]; lp = y * (1 - k) + lp * k; buf[i] = x + lp * feedback; i = (i + 1) % D; return x + y * 0.8; };
}
const norm = (x, to) => { let m = 1e-9; for (const v of x) m = Math.max(m, Math.abs(v)); for (let i = 0; i < x.length; i++) x[i] *= to / m; return x; };
const rms = (x) => { let s = 0; for (const v of x) s += v * v; return Math.sqrt(s / x.length); };

const ENGINES = {
  i4: { cyl: 4, firing: [0, 0.5, 0.25, 0.75].map((f) => f), header: 0.55, tail: 2.6, mufflerHz: 2600, rasp: 0.55, body: 1.0, steps: [800, 1500, 2500, 3500, 4500, 5500, 6500, 7300] },
  i6t: { cyl: 6, header: 0.7, tail: 3.0, mufflerHz: 2200, rasp: 0.35, body: 1.1, turbo: true, steps: [800, 1500, 2500, 3500, 4500, 5500, 6500, 7200] },
  v12: { cyl: 12, header: 0.45, tail: 2.2, mufflerHz: 4200, rasp: 0.8, body: 0.85, steps: [900, 1800, 2800, 3800, 4800, 5800, 7000, 8400] },
};

function engineLoop(kind, rpm, load) {
  const E = ENGINES[kind];
  seed = Math.round(rpm * 13 + load * 7 + E.cyl * 101);
  const cycle = 120 / rpm;                       // seconds per 720 degrees
  const loopLen = Math.max(2.4, Math.round(3.0 / cycle) * cycle);
  const xf = 0.25;                               // crossfade seconds
  const total = loopLen + xf + 0.6;              // 0.6 s of pre-roll for the filters
  const n = Math.round(total * SR);
  const exc = new Float32Array(n);
  // even-firing order positions with tiny fixed per-cylinder offsets (each cylinder is slightly different)
  const cylOff = Array.from({ length: E.cyl }, () => (rnd() - 0.5) * 0.012);
  const cylGain = Array.from({ length: E.cyl }, () => 0.9 + rnd() * 0.2);
  // pulse shape: fast rise, slower decay; shorter at high rpm
  const tau1 = Math.max(0.0007, 0.0035 * 1000 / rpm), tau2 = tau1 * 0.25;
  const plen = Math.round(tau1 * 7 * SR);
  const pulse = new Float32Array(plen);
  for (let i = 0; i < plen; i++) { const t = i / SR; pulse[i] = Math.exp(-t / tau1) - Math.exp(-t / tau2); }
  let slow = 0;
  for (let t0 = 0, c = 0; t0 < total; t0 += cycle, c++) {
    slow = slow * 0.85 + gauss() * 0.15;          // slow combustion drift
    for (let j = 0; j < E.cyl; j++) {
      let amp = cylGain[j] * (1 + 0.09 * gauss() + 0.05 * slow);
      if (load < 0.5) amp *= 0.35 + 0.15 * rnd();   // closed throttle: weak, uneven
      if (load < 0.5 && rnd() < 0.04) amp *= 0.2;    // occasional near-misfire burble
      const t = t0 + (j / E.cyl + cylOff[j] + 0.0015 * gauss()) * cycle;
      const i0 = Math.round(t * SR);
      for (let k = 0; k < plen && i0 + k < n; k++) if (i0 + k >= 0) exc[i0 + k] += amp * pulse[k];
    }
  }
  // exhaust: manifold pipe, tailpipe, muffler body; rpm opens the sound up
  const h = rpm / 7500;
  const header = pipe(E.header, 0.55, 2500), tail = pipe(E.tail, 0.62, 900);
  const muff = [biquad("lp", E.mufflerHz * (0.6 + 0.8 * h) * (load > 0.5 ? 1 : 0.7)), biquad("peak", 110 + 60 * h, 1.0, 5), biquad("hp", 28)];
  const x = new Float32Array(n);
  for (let i = 0; i < n; i++) {
    let v = tail(header(exc[i]));
    for (const f of muff) v = f(v);
    x[i] = v;
  }
  // rasp: the hard edge you hear under load (band-limited noise gated by the pulses)
  const gate = biquad("lp", 80);
  const raspBP = [biquad("bp", 1400 + 1800 * h, 0.8), biquad("hp", 600)];
  // intake roar
  const intake = [biquad("bp", 420 + 500 * h, 0.7)];
  // valvetrain / mechanical: high ticking at cam rate, very quiet
  const camHz = rpm / 120;
  const mech = [biquad("bp", 5200, 2)];
  for (let i = 0; i < n; i++) {
    const g = gate(Math.abs(exc[i]));
    let r = noise() * g * 6; for (const f of raspBP) r = f(r);
    let a = noise() * (0.3 + g * 3); for (const f of intake) a = f(a);
    let m = noise() * (0.5 + 0.5 * Math.sin(2 * Math.PI * camHz * i / SR)); for (const f of mech) m = f(m);
    x[i] = x[i] * 3.2 * E.body + r * E.rasp * (0.15 + 0.6 * load * h) + a * (0.08 + 0.35 * load * h) + m * 0.015;
  }
  // turbo whistle under boost (turbo engines)
  if (E.turbo && load > 0.5) {
    const boost = Math.max(0, Math.min(1, (rpm - 2200) / 3500));
    const fw = 2400 + 5200 * boost;
    let ph = 0;
    for (let i = 0; i < n; i++) { ph += 2 * Math.PI * fw * (1 + 0.002 * Math.sin(i / SR * 9)) / SR; x[i] += Math.sin(ph) * 0.05 * boost + noise() * 0.01 * boost; }
  }
  // soft saturation like a real recording at volume
  const drive = 1.6 + 1.2 * load;
  for (let i = 0; i < n; i++) x[i] = Math.tanh(x[i] * drive);
  // seamless loop: take [pre, pre+loopLen], blend the tail [pre+loopLen, +xf] into the head
  const pre = Math.round(0.6 * SR), L = Math.round(loopLen * SR), X = Math.round(xf * SR);
  const out = x.slice(pre, pre + L);
  for (let i = 0; i < X; i++) {
    const w = i / X;
    out[i] = out[i] * w + x[pre + L + i] * (1 - w);
  }
  return out;
}

// ---------------------------------------------------------------- car fx one-shots
function pop(strength) {
  const n = Math.round(0.35 * SR), x = new Float32Array(n);
  const f = [biquad("bp", 700 + rnd() * 500, 0.9), biquad("lp", 3000)];
  for (let i = 0; i < n; i++) { const t = i / SR; let v = noise() * Math.exp(-t / (0.008 + 0.01 * strength)) * Math.min(1, t / 0.0004); for (const g of f) v = g(v); x[i] = v; }
  const tail = pipe(2.4, 0.5, 700);
  for (let i = 0; i < n; i++) x[i] = Math.tanh(tail(x[i]) * 3);
  return norm(x, 0.9);
}
function bov() {   // blow-off valve: "pssshh" with a flutter
  const n = Math.round(0.9 * SR), x = new Float32Array(n);
  const f = [biquad("hp", 900), biquad("bp", 3200, 0.6)];
  for (let i = 0; i < n; i++) { const t = i / SR; let v = noise() * Math.min(1, t / 0.01) * Math.exp(-t / 0.22) * (0.8 + 0.2 * Math.sin(2 * Math.PI * 34 * t)); for (const g of f) v = g(v); x[i] = v; }
  return norm(x, 0.7);
}
function spool() {  // turbo spool loop (pitch-shifted by the game with boost)
  const n = Math.round(2.0 * SR), x = new Float32Array(n);
  let ph = 0;
  for (let i = 0; i < n; i++) { ph += 2 * Math.PI * 3600 / SR; x[i] = Math.sin(ph) * 0.6 + Math.sin(ph * 2.01) * 0.15 + noise() * 0.12; }
  const f = biquad("bp", 3600, 1.2);
  for (let i = 0; i < n; i++) x[i] = f(x[i]) * 0.5 + x[i] * 0.3;
  const X = Math.round(0.2 * SR);
  for (let i = 0; i < X; i++) { const w = i / X; x[i] = x[i] * w + x[n - X + i] * (1 - w); }
  return norm(x.slice(0, n - X), 0.6);
}
function starter() {
  const n = Math.round(1.4 * SR), x = new Float32Array(n);
  for (let i = 0; i < n; i++) {
    const t = i / SR, cr = 9 + t * 4;
    const compress = Math.pow(Math.max(0, Math.sin(Math.PI * cr * t)), 6);
    x[i] = (Math.sin(2 * Math.PI * 95 * t) * 0.25 + noise() * 0.18) * (0.45 + 0.55 * compress) * Math.min(1, t / 0.04) * (t < 1.25 ? 1 : Math.exp(-(t - 1.25) / 0.04));
  }
  const f = [biquad("lp", 1800), biquad("peak", 160, 1, 6)];
  for (let i = 0; i < n; i++) { let v = x[i]; for (const g of f) v = g(v); x[i] = v; }
  return norm(x, 0.75);
}
function skid() {
  const n = Math.round(3.0 * SR), x = new Float32Array(n);
  const f = [biquad("bp", 1050, 3.5), biquad("peak", 2100, 3, 5)];
  for (let i = 0; i < n; i++) { const t = i / SR; let v = noise() * (0.75 + 0.25 * Math.sin(2 * Math.PI * (17 + 4 * Math.sin(t)) * t)); for (const g of f) v = g(v); x[i] = v; }
  const X = Math.round(0.3 * SR);
  for (let i = 0; i < X; i++) { const w = i / X; x[i] = x[i] * w + x[n - X + i] * (1 - w); }
  return norm(x.slice(0, n - X), 0.7);
}
function roadNoise() {  // tyre / wind rumble, loop
  const n = Math.round(3.0 * SR), x = new Float32Array(n);
  const f = [biquad("lp", 420), biquad("hp", 40)];
  const w = [biquad("bp", 900, 0.5)];
  for (let i = 0; i < n; i++) { let v = noise(); for (const g of f) v = g(v); let a = noise(); for (const g of w) a = g(a); x[i] = v * 2 + a * 0.4; }
  const X = Math.round(0.3 * SR);
  for (let i = 0; i < X; i++) { const k = i / X; x[i] = x[i] * k + x[n - X + i] * (1 - k); }
  return norm(x.slice(0, n - X), 0.6);
}
function shift() {
  const n = Math.round(0.35 * SR), x = new Float32Array(n);
  const f = [biquad("bp", 900, 2)];
  for (let i = 0; i < n; i++) { const t = i / SR; let v = noise() * Math.exp(-t / 0.02) + Math.sin(2 * Math.PI * 180 * t) * Math.exp(-t / 0.05) * 0.4; for (const g of f) v = g(v); x[i] = v; }
  return norm(x, 0.6);
}
function horn() {
  const n = Math.round(1.1 * SR), x = new Float32Array(n);
  for (let i = 0; i < n; i++) {
    const t = i / SR; let v = 0;
    for (const fq of [410, 510]) for (let k = 1; k < 9; k++) v += Math.sin(2 * Math.PI * fq * k * t) / Math.pow(k, 1.15);
    x[i] = Math.tanh(v * 0.9) * Math.min(1, t / 0.015) * (t < 1.0 ? 1 : Math.exp(-(t - 1.0) / 0.03));
  }
  const f = [biquad("peak", 1700, 1, 5), biquad("lp", 5200)];
  for (let i = 0; i < n; i++) { let v = x[i]; for (const g of f) v = g(v); x[i] = v; }
  return norm(x, 0.8);
}

// indicator relay (2026-10-19): the classic two-part click of a flasher relay, "tick" as it pulls in, "tock" as it drops
function relay(f0, decay, level) {
  const n = Math.round(0.09 * SR), x = new Float32Array(n);
  const f = [biquad("bp", f0, 6), biquad("bp", f0 * 2.7, 4), biquad("hp", 300)];
  for (let i = 0; i < n; i++) {
    const t = i / SR;
    const click = noise() * Math.exp(-t / 0.0025);                         // the contact snap
    const body = Math.sin(2 * Math.PI * f0 * t) * Math.exp(-t / decay) * 0.6;   // the little relay can ringing
    let v = click + body;
    v = f[0](v) * 0.7 + f[1](v) * 0.3; v = f[2](v);
    x[i] = v;
  }
  return norm(x, level);
}

// ---------------------------------------------------------------- sheets
function writeWav(path, x) {
  const n = x.length, b = Buffer.alloc(44 + n * 2);
  b.write("RIFF", 0); b.writeUInt32LE(36 + n * 2, 4); b.write("WAVE", 8); b.write("fmt ", 12); b.writeUInt32LE(16, 16);
  b.writeUInt16LE(1, 20); b.writeUInt16LE(1, 22); b.writeUInt32LE(SR, 24); b.writeUInt32LE(SR * 2, 28); b.writeUInt16LE(2, 32); b.writeUInt16LE(16, 34);
  b.write("data", 36); b.writeUInt32LE(n * 2, 40);
  for (let i = 0; i < n; i++) b.writeInt16LE(Math.max(-32767, Math.min(32767, Math.round(x[i] * 32767))), 44 + i * 2);
  writeFileSync(path, b);
}
function sheet(name, items) {
  const gap = 0.2;
  let len = 0.05;
  for (const it of items) len += it.data.length / SR + gap;
  const out = new Float32Array(Math.round((len + 0.1) * SR));
  const regions = {};
  let t = 0.05;
  for (const it of items) {
    const o = Math.round(t * SR);
    out.set(it.data, o);
    regions[it.id] = { start: +t.toFixed(4), stop: +(t + it.data.length / SR).toFixed(4), ...(it.loop ? { loop: true } : {}), ...(it.rpm ? { rpm: it.rpm } : {}) };
    t += it.data.length / SR + gap;
  }
  writeWav(join(OUT, name + ".wav"), out);
  return { file: name + ".wav", length: +len.toFixed(2), regions };
}
const manifest = {};
for (const kind of Object.keys(ENGINES)) {
  const items = [];
  const levels = [];
  for (const rpm of ENGINES[kind].steps) {
    const on = engineLoop(kind, rpm, 1), off = engineLoop(kind, rpm, 0.15);
    levels.push(rms(on));
    items.push({ id: `on_${rpm}`, data: on, loop: true, rpm }, { id: `off_${rpm}`, data: off, loop: true, rpm });
  }
  // even loudness across rpm (louder at the top, like a real car), off-throttle a bit quieter
  items.forEach((it, i) => {
    const step = Math.floor(i / 2), target = 0.20 + 0.06 * step / (ENGINES[kind].steps.length - 1);
    const r = rms(it.data); const g = (it.id.startsWith("on") ? target : target * 0.62) / Math.max(r, 1e-6);
    for (let k = 0; k < it.data.length; k++) it.data[k] = Math.max(-0.98, Math.min(0.98, it.data[k] * g));
  });
  manifest[`car_${kind}`] = sheet(`car_${kind}`, items);
}
seed = 4242;
manifest.carfx = sheet("carfx", [
  { id: "pop1", data: pop(0.4) }, { id: "pop2", data: pop(0.8) }, { id: "pop3", data: pop(1.2) },
  { id: "bov", data: bov() }, { id: "spool", data: spool(), loop: true }, { id: "starter", data: starter() },
  { id: "skid", data: skid(), loop: true }, { id: "road", data: roadNoise(), loop: true }, { id: "shift", data: shift() }, { id: "horn", data: horn() },
  { id: "tick", data: relay(2300, 0.012, 0.55) }, { id: "tock", data: relay(1650, 0.016, 0.45) },   // appended: earlier regions keep their times
]);
writeFileSync(join(OUT, "engines.json"), JSON.stringify(manifest));
console.log(Object.entries(manifest).map(([k, v]) => `${k}: ${v.length}s, ${Object.keys(v.regions).length} sounds`).join("\n"));
